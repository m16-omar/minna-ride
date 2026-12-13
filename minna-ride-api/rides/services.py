from datetime import timedelta
from decimal import Decimal

from django.conf import settings
from django.db import transaction
from django.db.models import Avg
from django.utils import timezone

from accounts.models import DriverProfile
from wallet.models import Transaction, Wallet

from .models import PricingSettings, Ride, VehicleType
from .pricing import fare_for, haversine_km, road_distance_km, trip_minutes


def available_drivers(vehicle_type=None):
    busy = Ride.objects.filter(status__in=Ride.ACTIVE_STATUSES, driver__isnull=False).values("driver_id")
    qs = DriverProfile.objects.filter(is_online=True).exclude(pk__in=busy).select_related("user", "vehicle_type")
    if vehicle_type is not None:
        qs = qs.filter(vehicle_type=vehicle_type)
    return qs


def nearest(drivers, lat, lng):
    return sorted(drivers, key=lambda d: haversine_km(lat, lng, d.lat, d.lng))


def estimate(pickup_lat, pickup_lng, dropoff_lat, dropoff_lng):
    pricing = PricingSettings.current()
    distance = road_distance_km(pickup_lat, pickup_lng, dropoff_lat, dropoff_lng)
    drivers = list(available_drivers())
    options = []
    for vt in VehicleType.objects.filter(is_active=True):
        of_type = nearest([d for d in drivers if d.vehicle_type_id == vt.pk], pickup_lat, pickup_lng)
        if of_type:
            d = of_type[0]
            pickup_km = road_distance_km(d.lat, d.lng, pickup_lat, pickup_lng)
            eta = max(2, int(round(pickup_km / vt.avg_speed_kmh * 60)) + 1)
        else:
            eta = None
        options.append({
            "code": vt.code,
            "name": vt.name,
            "description": vt.description,
            "seats": vt.seats,
            "fare": fare_for(pricing, vt, distance),
            "eta_min": eta,
            "trip_min": trip_minutes(distance, vt.avg_speed_kmh),
            "drivers_nearby": len(of_type),
        })
    return {
        "distance_km": distance,
        "surge_multiplier": pricing.active_surge,
        "surge_enabled": pricing.surge_enabled,
        "options": options,
    }


def create_ride(rider, vehicle_type, pickup, dropoff, payment_method):
    pricing = PricingSettings.current()
    distance = road_distance_km(pickup["lat"], pickup["lng"], dropoff["lat"], dropoff["lng"])
    return Ride.objects.create(
        rider=rider,
        vehicle_type=vehicle_type,
        pickup_name=pickup["name"], pickup_lat=pickup["lat"], pickup_lng=pickup["lng"],
        dropoff_name=dropoff["name"], dropoff_lat=dropoff["lat"], dropoff_lng=dropoff["lng"],
        distance_km=distance,
        duration_min=trip_minutes(distance, vehicle_type.avg_speed_kmh),
        surge_multiplier=pricing.active_surge,
        estimated_fare=fare_for(pricing, vehicle_type, distance),
        payment_method=payment_method,
    )


def try_auto_match(ride):
    """
    Give a waiting ride to the nearest online demo driver once it has been
    searching for AUTO_MATCH_DELAY_SECONDS. Real drivers get the full window to
    accept it from the driver app first.
    """
    if ride.status != Ride.STATUS_SEARCHING:
        return ride
    if timezone.now() - ride.created_at < timedelta(seconds=settings.AUTO_MATCH_DELAY_SECONDS):
        return ride
    candidates = available_drivers(ride.vehicle_type).filter(is_demo=True).exclude(
        pk__in=ride.rejected_by.values("pk")
    )
    ordered = nearest(candidates, ride.pickup_lat, ride.pickup_lng)
    if ordered:
        assign_driver(ride, ordered[0])
    return ride


@transaction.atomic
def assign_driver(ride, driver):
    locked = Ride.objects.select_for_update().get(pk=ride.pk)
    if locked.status != Ride.STATUS_SEARCHING:
        raise ValueError("This ride is no longer available")
    locked.driver = driver
    locked.status = Ride.STATUS_ACCEPTED
    locked.accepted_at = timezone.now()
    locked.save(update_fields=["driver", "status", "accepted_at"])
    ride.refresh_from_db()
    return ride


def refresh_driver_rating(driver):
    avg = driver.rides.filter(rating__isnull=False).aggregate(avg=Avg("rating"))["avg"]
    if avg is not None:
        driver.rating = round(avg, 2)
        driver.save(update_fields=["rating"])


def settle_payment(ride):
    """
    Move the money for a finished ride. Call inside a transaction with the ride locked.

    - wallet: the rider's wallet pays fare + tip; the driver is credited their share + tip.
    - card / transfer: Minna Ride receives the money; the driver is credited their share + tip.
    - cash: the driver already holds fare + tip, so their wallet is charged the commission
      they owe Minna Ride (it may go negative until they settle up).

    Raises ValueError with a message for the rider when payment can't go ahead.
    """
    fare = ride.final_fare or ride.estimated_fare
    commission = (fare * PricingSettings.current().driver_commission_percent / Decimal(100)).quantize(Decimal("0.01"))
    trip = f"Trip #{ride.pk}: {ride.pickup_name} → {ride.dropoff_name}"

    if ride.payment_method in (Ride.PAY_CARD, Ride.PAY_TRANSFER) and not settings.DEMO_PAYMENTS_ENABLED:
        raise ValueError("Card and transfer payments aren't available yet. Please pay with cash or your wallet.")
    if ride.payment_method == Ride.PAY_WALLET:
        Wallet.for_user(ride.rider).debit(fare + ride.tip, Transaction.KIND_RIDE, f"Ride to {ride.dropoff_name}", ride=ride)

    if ride.driver is None:
        return
    driver_wallet = Wallet.for_user(ride.driver.user)
    if ride.payment_method == Ride.PAY_CASH:
        if commission > 0:
            driver_wallet.debit(commission, Transaction.KIND_COMMISSION, f"Commission on cash {trip}",
                                ride=ride, allow_negative=True)
    else:
        driver_wallet.credit(fare - commission + ride.tip, Transaction.KIND_EARNING, trip, ride=ride)
