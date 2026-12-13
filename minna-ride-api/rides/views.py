import random
from datetime import timedelta
from decimal import Decimal

from django.db.models import Count, Sum
from django.shortcuts import get_object_or_404, render
from django.utils import timezone
from rest_framework import status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response

from accounts.models import DriverProfile, User
from wallet.models import Transaction, Wallet

from . import services
from .models import Place, PricingSettings, Ride, VehicleType
from .serializers import (
    DriverStatusSerializer, EstimateSerializer, PaySerializer, PlaceSerializer, PricingSerializer,
    RateSerializer, RideRequestSerializer, RideSerializer, StatusUpdateSerializer, VehicleTypeSerializer,
)


def _bad(msg, code=400):
    return Response({"detail": msg}, status=code)


# --- Landing page -------------------------------------------------------------

ENDPOINTS = [
    ("POST", "/api/auth/otp/request/", "Send a login code to a phone number"),
    ("POST", "/api/auth/otp/verify/", "Verify the code, get an API token"),
    ("GET", "/api/config/", "Pricing, vehicle types and Minna places"),
    ("GET", "/api/drivers/nearby/", "Positions of online drivers"),
    ("POST", "/api/rides/estimate/", "Fares and ETAs for every ride type"),
    ("POST", "/api/rides/", "Request a ride"),
    ("GET", "/api/rides/<id>/", "Ride status and assigned driver"),
    ("POST", "/api/rides/<id>/pay/", "Pay for a completed ride (with tip)"),
    ("POST", "/api/rides/<id>/rate/", "Rate the driver"),
    ("POST", "/api/rides/<id>/rate-rider/", "Driver rates the rider"),
    ("GET/POST", "/api/safety/contacts/", "Emergency contacts"),
    ("POST", "/api/safety/sos/", "Raise an SOS alert"),
    ("GET/POST", "/api/support/tickets/", "Report a problem, see replies"),
    ("POST", "/api/driver/status/", "Driver goes online / offline"),
    ("GET", "/api/driver/requests/", "Open ride requests for a driver"),
    ("GET", "/api/driver/earnings/", "Driver earnings summary"),
    ("GET", "/api/wallet/", "Wallet balance and transactions"),
]


def home(request):
    """Status page at the server root, so opening the server in a browser shows something useful."""
    return render(request, "rides/home.html", {
        "drivers_online": DriverProfile.objects.filter(is_online=True).count(),
        "active_rides": Ride.objects.filter(status__in=Ride.ACTIVE_STATUSES).count(),
        "completed_rides": Ride.objects.filter(status=Ride.STATUS_COMPLETED).count(),
        "riders": User.objects.filter(role=User.ROLE_RIDER, is_staff=False).count(),
        "pricing": PricingSettings.current(),
        "endpoints": ENDPOINTS,
    })


# --- Public config -----------------------------------------------------------

@api_view(["GET"])
@permission_classes([AllowAny])
def config(request):
    return Response({
        "pricing": PricingSerializer(PricingSettings.current()).data,
        "vehicle_types": VehicleTypeSerializer(VehicleType.objects.filter(is_active=True), many=True).data,
        "places": PlaceSerializer(Place.objects.all(), many=True).data,
    })


@api_view(["GET"])
@permission_classes([AllowAny])
def nearby_drivers(request):
    drivers = services.available_drivers()
    return Response([
        {"id": d.pk, "vehicle_type": d.vehicle_type.code, "lat": d.lat, "lng": d.lng} for d in drivers
    ])


@api_view(["POST"])
@permission_classes([AllowAny])
def estimate(request):
    s = EstimateSerializer(data=request.data)
    s.is_valid(raise_exception=True)
    p, d = s.validated_data["pickup"], s.validated_data["dropoff"]
    return Response(services.estimate(p["lat"], p["lng"], d["lat"], d["lng"]))


# --- Rider ---------------------------------------------------------------------

@api_view(["GET", "POST"])
def rides(request):
    if request.method == "GET":
        qs = Ride.objects.filter(rider=request.user).select_related("driver__user", "driver__vehicle_type", "vehicle_type")
        return Response(RideSerializer(qs[:50], many=True).data)

    if Ride.objects.filter(rider=request.user, status__in=Ride.ACTIVE_STATUSES).exists():
        return _bad("You already have an active ride.", status.HTTP_409_CONFLICT)
    s = RideRequestSerializer(data=request.data)
    s.is_valid(raise_exception=True)
    v = s.validated_data
    if v["payment_method"] == Ride.PAY_WALLET:
        fare_quote = services.estimate(v["pickup"]["lat"], v["pickup"]["lng"], v["dropoff"]["lat"], v["dropoff"]["lng"])
        fare = next(o["fare"] for o in fare_quote["options"] if o["code"] == v["vehicle_type"].code)
        if Wallet.for_user(request.user).balance < fare:
            return _bad("Wallet balance is too low for this ride.")
    ride = services.create_ride(request.user, v["vehicle_type"], v["pickup"], v["dropoff"], v["payment_method"])
    return Response(RideSerializer(ride).data, status=status.HTTP_201_CREATED)


@api_view(["GET"])
def active_ride(request):
    ride = Ride.objects.filter(rider=request.user, status__in=Ride.ACTIVE_STATUSES).first()
    if ride is None:
        return Response(None)
    return Response(RideSerializer(services.try_auto_match(ride)).data)


def _ride_for(user, pk):
    """A ride the user may see: their own as rider, or one they drive."""
    ride = get_object_or_404(Ride.objects.select_related("driver__user", "vehicle_type", "rider"), pk=pk)
    driver = getattr(user, "driver", None)
    if ride.rider_id != user.pk and (driver is None or ride.driver_id != driver.pk):
        # Drivers may peek at open requests so they can decide to accept.
        if not (driver and ride.status == Ride.STATUS_SEARCHING):
            raise Ride.DoesNotExist
    return ride


@api_view(["GET"])
def ride_detail(request, pk):
    try:
        ride = _ride_for(request.user, pk)
    except Ride.DoesNotExist:
        return _bad("Not found.", 404)
    if ride.rider_id == request.user.pk:
        ride = services.try_auto_match(ride)
    return Response(RideSerializer(ride).data)


@api_view(["POST"])
def cancel_ride(request, pk):
    ride = get_object_or_404(Ride, pk=pk, rider=request.user)
    if ride.status not in (Ride.STATUS_SEARCHING, Ride.STATUS_ACCEPTED, Ride.STATUS_ARRIVED):
        return _bad("This ride can no longer be cancelled.")
    ride.status = Ride.STATUS_CANCELLED
    ride.save(update_fields=["status"])
    return Response(RideSerializer(ride).data)


ALLOWED_TRANSITIONS = {
    Ride.STATUS_ARRIVED: [Ride.STATUS_ACCEPTED],
    Ride.STATUS_IN_PROGRESS: [Ride.STATUS_ACCEPTED, Ride.STATUS_ARRIVED],
    Ride.STATUS_COMPLETED: [Ride.STATUS_IN_PROGRESS],
}


@api_view(["POST"])
def update_status(request, pk):
    """
    Move a ride along: arrived -> in_progress -> completed. The driver does this
    from the driver app. For rides with a simulated demo driver, the rider's
    app is allowed to drive the trip forward instead.
    """
    ride = get_object_or_404(Ride.objects.select_related("driver__user"), pk=pk)
    driver = getattr(request.user, "driver", None)
    is_driver = driver is not None and ride.driver_id == driver.pk
    is_demo_rider = ride.rider_id == request.user.pk and ride.driver is not None and ride.driver.is_demo
    if not (is_driver or is_demo_rider):
        return _bad("Only the assigned driver can update this ride.", 403)

    s = StatusUpdateSerializer(data=request.data)
    s.is_valid(raise_exception=True)
    new = s.validated_data["status"]
    if ride.status not in ALLOWED_TRANSITIONS[new]:
        return _bad(f"Cannot move a ride from '{ride.status}' to '{new}'.")

    ride.status = new
    now = timezone.now()
    if new == Ride.STATUS_IN_PROGRESS:
        ride.started_at = now
    elif new == Ride.STATUS_COMPLETED:
        ride.completed_at = now
        ride.final_fare = ride.estimated_fare  # upfront pricing: the quote is the fare
        ride.driver.total_trips += 1
        ride.driver.save(update_fields=["total_trips"])
        if ride.driver.is_demo and ride.rider_rating is None:
            # Simulated drivers rate the rider too, so demo riders build up a real rating.
            ride.rider_rating = random.choice([5, 5, 5, 4])
    ride.save()
    return Response(RideSerializer(ride).data)


@api_view(["POST"])
def pay_ride(request, pk):
    ride = get_object_or_404(Ride.objects.select_related("driver__user"), pk=pk, rider=request.user)
    if ride.status != Ride.STATUS_COMPLETED:
        return _bad("You can pay once the trip is complete.")
    if ride.is_paid:
        return _bad("This ride is already paid.")
    s = PaySerializer(data=request.data)
    s.is_valid(raise_exception=True)
    ride.payment_method = s.validated_data.get("payment_method", ride.payment_method)
    ride.tip = s.validated_data["tip"]
    fare = ride.final_fare or ride.estimated_fare

    if ride.payment_method == Ride.PAY_WALLET:
        try:
            Wallet.for_user(request.user).debit(
                fare + ride.tip, Transaction.KIND_RIDE, f"Ride to {ride.dropoff_name}", ride=ride
            )
        except ValueError as e:
            return _bad(str(e))

    if ride.driver is not None:
        commission = PricingSettings.current().driver_commission_percent / Decimal(100)
        earning = (fare * (1 - commission)).quantize(Decimal("0.01")) + ride.tip
        Wallet.for_user(ride.driver.user).credit(
            earning, Transaction.KIND_EARNING, f"Trip #{ride.pk}: {ride.pickup_name} → {ride.dropoff_name}", ride=ride
        )

    ride.is_paid = True
    ride.save(update_fields=["payment_method", "tip", "is_paid"])
    return Response(RideSerializer(ride).data)


@api_view(["POST"])
def rate_ride(request, pk):
    ride = get_object_or_404(Ride.objects.select_related("driver"), pk=pk, rider=request.user)
    if ride.status != Ride.STATUS_COMPLETED:
        return _bad("You can rate once the trip is complete.")
    s = RateSerializer(data=request.data)
    s.is_valid(raise_exception=True)
    ride.rating = s.validated_data["stars"]
    ride.rating_comment = s.validated_data.get("comment", "")
    ride.save(update_fields=["rating", "rating_comment"])
    if ride.driver:
        services.refresh_driver_rating(ride.driver)
    return Response(RideSerializer(ride).data)


@api_view(["POST"])
def rate_rider(request, pk):
    """The driver rates the rider after the trip."""
    driver = getattr(request.user, "driver", None)
    ride = get_object_or_404(Ride, pk=pk)
    if driver is None or ride.driver_id != driver.pk:
        return _bad("Only the driver of this ride can rate the rider.", 403)
    if ride.status != Ride.STATUS_COMPLETED:
        return _bad("You can rate once the trip is complete.")
    s = RateSerializer(data=request.data)
    s.is_valid(raise_exception=True)
    ride.rider_rating = s.validated_data["stars"]
    ride.save(update_fields=["rider_rating"])
    return Response(RideSerializer(ride).data)


# --- Driver --------------------------------------------------------------------

def _ensure_driver(user):
    """
    Demo convenience: any signed-in user can switch to driver mode, and gets a
    Keke profile the first time. Replace with a real driver onboarding and
    vetting flow before launch.
    """
    driver = getattr(user, "driver", None)
    if driver is None:
        driver = DriverProfile.objects.create(
            user=user,
            vehicle_type=VehicleType.objects.get(code="keke"),
            car_model="Bajaj RE Keke",
            car_color="Yellow",
            plate_number=f"NG-{user.pk:03d}-MN",
        )
        if user.role != User.ROLE_DRIVER:
            user.role = User.ROLE_DRIVER
            user.save(update_fields=["role"])
    return driver


@api_view(["GET", "POST"])
def driver_status(request):
    driver = _ensure_driver(request.user)
    if request.method == "POST":
        s = DriverStatusSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        driver.is_online = s.validated_data["online"]
        if "lat" in s.validated_data and "lng" in s.validated_data:
            driver.lat, driver.lng = s.validated_data["lat"], s.validated_data["lng"]
        driver.save()
    from accounts.serializers import DriverSerializer
    current = driver.rides.filter(status__in=Ride.ACTIVE_STATUSES).first()
    return Response({
        "driver": DriverSerializer(driver).data,
        "current_ride": RideSerializer(current).data if current else None,
    })


@api_view(["GET"])
def driver_requests(request):
    driver = _ensure_driver(request.user)
    if not driver.is_online:
        return Response([])
    qs = Ride.objects.filter(status=Ride.STATUS_SEARCHING, vehicle_type=driver.vehicle_type).exclude(
        rejected_by=driver
    ).select_related("rider", "vehicle_type")
    return Response(RideSerializer(qs[:10], many=True).data)


@api_view(["POST"])
def accept_ride(request, pk):
    driver = _ensure_driver(request.user)
    ride = get_object_or_404(Ride, pk=pk)
    if driver.rides.filter(status__in=Ride.ACTIVE_STATUSES).exists():
        return _bad("Finish your current trip first.", 409)
    try:
        services.assign_driver(ride, driver)
    except ValueError as e:
        return _bad(str(e), 409)
    return Response(RideSerializer(ride).data)


@api_view(["POST"])
def reject_ride(request, pk):
    driver = _ensure_driver(request.user)
    ride = get_object_or_404(Ride, pk=pk, status=Ride.STATUS_SEARCHING)
    ride.rejected_by.add(driver)
    return Response({"detail": "Rejected"})


@api_view(["GET"])
def driver_earnings(request):
    driver = _ensure_driver(request.user)
    commission = PricingSettings.current().driver_commission_percent / Decimal(100)
    done = driver.rides.filter(status=Ride.STATUS_COMPLETED)
    now = timezone.localtime()
    start_today = now.replace(hour=0, minute=0, second=0, microsecond=0)
    start_week = start_today - timedelta(days=start_today.weekday())

    def summary(qs):
        agg = qs.aggregate(fares=Sum("final_fare"), tips=Sum("tip"), trips=Count("id"))
        fares = agg["fares"] or Decimal(0)
        tips = agg["tips"] or Decimal(0)
        return {
            "trips": agg["trips"],
            "gross": fares,
            "tips": tips,
            "net": (fares * (1 - commission)).quantize(Decimal("0.01")) + tips,
        }

    days = []
    for i in range(6, -1, -1):
        day = start_today - timedelta(days=i)
        s = summary(done.filter(completed_at__gte=day, completed_at__lt=day + timedelta(days=1)))
        days.append({"date": day.date().isoformat(), "net": s["net"], "trips": s["trips"]})

    return Response({
        "today": summary(done.filter(completed_at__gte=start_today)),
        "week": summary(done.filter(completed_at__gte=start_week)),
        "all_time": summary(done),
        "last_7_days": days,
        "commission_percent": PricingSettings.current().driver_commission_percent,
        "wallet_balance": Wallet.for_user(request.user).balance,
        "recent": RideSerializer(done.select_related("rider", "vehicle_type")[:20], many=True).data,
    })
