"""Numbers for the admin dashboard (templates/admin/index.html).

build() feeds the page; live() feeds the map and live-operations panel, which the
page refreshes every 15 seconds from /admin/dashboard/live/.
"""
from datetime import timedelta
from decimal import Decimal

from django.db.models import Avg, Count, Q, Sum
from django.db.models.functions import ExtractHour
from django.utils import timezone
from django.utils.timesince import timesince

from accounts.models import DriverProfile, User

from .models import PricingSettings, Ride, VehicleType

ZERO = Decimal(0)
BUSY = [Ride.STATUS_ACCEPTED, Ride.STATUS_ARRIVED, Ride.STATUS_IN_PROGRESS]


def _money(qs):
    agg = qs.aggregate(f=Sum("final_fare"), t=Sum("tip"))
    return (agg["f"] or ZERO) + (agg["t"] or ZERO)


def _delta(now, before):
    """Signed % change vs the previous period, or None when there is no base."""
    if not before:
        return None
    return round((float(now) - float(before)) / float(before) * 100)


def _today():
    return timezone.localtime().replace(hour=0, minute=0, second=0, microsecond=0)


def _initials(name):
    parts = [p for p in str(name).replace("+", "").split() if p]
    return "".join(p[0] for p in parts[:2]).upper() or "?"


def build():
    now = timezone.localtime()
    today = _today()
    yesterday = today - timedelta(days=1)
    pricing = PricingSettings.current()
    commission = pricing.driver_commission_percent / Decimal(100)

    done = Ride.objects.filter(status=Ride.STATUS_COMPLETED)
    done_today = done.filter(completed_at__gte=today)
    done_yday = done.filter(completed_at__gte=yesterday, completed_at__lt=today)
    revenue_today, revenue_yday = _money(done_today), _money(done_yday)
    rides_today, rides_yday = done_today.count(), done_yday.count()

    # One point per day for the last 30 days (completed rides; fare + tip).
    daily = []
    for i in range(29, -1, -1):
        start = today - timedelta(days=i)
        qs = done.filter(completed_at__gte=start, completed_at__lt=start + timedelta(days=1))
        daily.append({
            "date": start.strftime("%Y-%m-%d"),
            "label": "Today" if i == 0 else start.strftime("%-d %b"),
            "long": start.strftime("%a %-d %b"),
            "revenue": float(_money(qs)),
            "rides": qs.count(),
        })
    last14 = daily[-14:]

    requested_today = Ride.objects.filter(created_at__gte=today)
    cancelled_today = requested_today.filter(status=Ride.STATUS_CANCELLED).count()
    requested_count = requested_today.count()

    # Demand by hour of day: ride requests over the last 14 days.
    by_hour = dict(
        Ride.objects.filter(created_at__gte=today - timedelta(days=13))
        .annotate(h=ExtractHour("created_at")).values_list("h").annotate(c=Count("id"))
    )
    hours = [{"hour": h, "count": by_hour.get(h, 0),
              "label": f"{(h % 12) or 12}{'am' if h < 12 else 'pm'}"} for h in range(24)]

    last30 = done.filter(completed_at__gte=today - timedelta(days=29))
    counts = dict(last30.values_list("vehicle_type__code").annotate(c=Count("id")))
    top = max(counts.values(), default=0) or 1
    vehicle_types = list(VehicleType.objects.filter(is_active=True))
    by_vehicle = [{"name": vt.name, "count": counts.get(vt.code, 0),
                   "pct": round(counts.get(vt.code, 0) / top * 100, 1)} for vt in vehicle_types]

    pay_counts = dict(last30.values_list("payment_method").annotate(c=Count("id")))
    pay_total = sum(pay_counts.values()) or 1
    by_payment = [{"name": label, "count": pay_counts.get(code, 0),
                   "share": round(pay_counts.get(code, 0) / pay_total * 100)}
                  for code, label in Ride.PAYMENT_CHOICES]

    # Fleet: online vs registered drivers per vehicle type.
    fleet = []
    for vt in vehicle_types:
        qs = DriverProfile.objects.filter(vehicle_type=vt)
        total, online = qs.count(), qs.filter(is_online=True).count()
        fleet.append({"name": vt.name, "online": online, "total": total,
                      "pct": round(online / total * 100) if total else 0})

    top_drivers = (
        DriverProfile.objects.select_related("user", "vehicle_type")
        .annotate(done=Count("rides", filter=Q(rides__status=Ride.STATUS_COMPLETED)),
                  earned=Sum("rides__final_fare", filter=Q(rides__status=Ride.STATUS_COMPLETED)))
        .order_by("-done", "-rating")[:6]
    )
    for d in top_drivers:
        d.initials = _initials(d.user.display_name)
        d.payout = (d.earned or ZERO) * (1 - commission)

    recent = list(Ride.objects.select_related("rider", "driver__user", "vehicle_type")[:10])
    avg_rating = done.filter(rating__isnull=False).aggregate(a=Avg("rating"))["a"]
    avg_fare = done_today.aggregate(a=Avg("final_fare"))["a"]

    def spark(key):
        return [d[key] for d in last14]

    return {
        "dash": {
            "now": now,
            "revenue_today": revenue_today,
            "revenue_delta": _delta(revenue_today, revenue_yday),
            "revenue_spark": spark("revenue"),
            "commission_today": (done_today.aggregate(f=Sum("final_fare"))["f"] or ZERO) * commission,
            "rides_today": rides_today,
            "rides_delta": _delta(rides_today, rides_yday),
            "rides_spark": spark("rides"),
            "avg_fare_today": avg_fare,
            "requested_today": requested_count,
            "cancelled_today": cancelled_today,
            "cancel_rate": round(cancelled_today / requested_count * 100) if requested_count else 0,
            "drivers_online": DriverProfile.objects.filter(is_online=True).count(),
            "drivers_total": DriverProfile.objects.count(),
            "riders_total": User.objects.filter(role=User.ROLE_RIDER, is_staff=False).count(),
            "new_riders_7d": User.objects.filter(role=User.ROLE_RIDER, is_staff=False,
                                                 date_joined__gte=today - timedelta(days=6)).count(),
            "avg_rating": round(avg_rating, 2) if avg_rating else None,
            "rated_count": done.filter(rating__isnull=False).count(),
            "daily": daily,
            "hours": hours,
            "busiest_hour": max(hours, key=lambda h: h["count"]),
            "by_vehicle": by_vehicle,
            "by_payment": by_payment,
            "fleet": fleet,
            "recent": recent,
            "top_drivers": top_drivers,
            "pricing": pricing,
            "live": live(),
        }
    }


def live():
    """Drivers on the map and rides in progress. JSON-safe."""
    now = timezone.now()
    active = list(
        Ride.objects.filter(status__in=Ride.ACTIVE_STATUSES)
        .select_related("rider", "driver__user", "vehicle_type").order_by("created_at")
    )
    busy_ids = {r.driver_id for r in active if r.driver_id and r.status in BUSY}
    drivers = [
        {
            "id": d.id,
            "name": d.user.display_name,
            "vehicle": d.vehicle_type.name if d.vehicle_type_id else "",
            "car": f"{d.car_color} {d.car_model}".strip(),
            "plate": d.plate_number,
            "rating": float(d.rating),
            "lat": d.lat,
            "lng": d.lng,
            "busy": d.id in busy_ids,
        }
        for d in DriverProfile.objects.filter(is_online=True).select_related("user", "vehicle_type")
    ]
    rides = [
        {
            "id": r.id,
            "status": r.status,
            "status_label": r.get_status_display(),
            "pickup": r.pickup_name,
            "dropoff": r.dropoff_name,
            "lat": r.pickup_lat,
            "lng": r.pickup_lng,
            "rider": r.rider.display_name,
            "driver": r.driver.user.display_name if r.driver_id else None,
            "vehicle": r.vehicle_type.name,
            "fare": float(r.estimated_fare),
            "age": timesince(r.created_at, now).split(",")[0],
        }
        for r in active
    ]
    by_status = {s: 0 for s in Ride.ACTIVE_STATUSES}
    for r in active:
        by_status[r.status] += 1
    return {
        "drivers": drivers,
        "rides": rides,
        "by_status": [{"status": s, "label": dict(Ride.STATUS_CHOICES)[s], "count": by_status[s]}
                      for s in Ride.ACTIVE_STATUSES],
        "online": len(drivers),
        "busy": len(busy_ids),
        "updated": timezone.localtime(now).strftime("%-I:%M:%S %p"),
    }
