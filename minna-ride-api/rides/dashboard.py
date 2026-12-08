"""Numbers for the admin dashboard (admin/index.html)."""
from datetime import timedelta
from decimal import Decimal

from django.db.models import Avg, Count, Q, Sum
from django.utils import timezone

from accounts.models import DriverProfile, User

from .models import PricingSettings, Ride, VehicleType

ZERO = Decimal(0)


def _money(qs):
    agg = qs.aggregate(f=Sum("final_fare"), t=Sum("tip"))
    return (agg["f"] or ZERO) + (agg["t"] or ZERO)


def _delta(now, before):
    """Signed % change vs the previous period, or None when there is no base."""
    if not before:
        return None
    return round((float(now) - float(before)) / float(before) * 100)


def _nice_max(v):
    """Round an axis maximum up to a clean number (1, 2, 2.5, 5 x 10^n)."""
    if v <= 0:
        return 1000
    mag = 10 ** (len(str(int(v))) - 1)
    for step in (1, 2, 2.5, 5, 10):
        if v <= step * mag:
            return int(step * mag)
    return int(10 * mag)


def _compact(n):
    n = float(n)
    if n >= 1_000_000:
        return f"{n / 1_000_000:.1f}".rstrip("0").rstrip(".") + "M"
    if n >= 10_000:
        return f"{n / 1000:.1f}".rstrip("0").rstrip(".") + "K"
    return f"{n:,.0f}"


def _column_path(x, base, w, h):
    """Column with a 4px rounded top and a square baseline."""
    if h <= 0:
        return ""
    r = min(4, h, w / 2)
    top = base - h
    return (f"M{x:.1f},{base:.1f} V{top + r:.1f} Q{x:.1f},{top:.1f} {x + r:.1f},{top:.1f} "
            f"H{x + w - r:.1f} Q{x + w:.1f},{top:.1f} {x + w:.1f},{top + r:.1f} V{base:.1f} Z")


def build():
    now = timezone.localtime()
    today = now.replace(hour=0, minute=0, second=0, microsecond=0)
    yesterday = today - timedelta(days=1)
    pricing = PricingSettings.current()
    commission = pricing.driver_commission_percent / Decimal(100)

    done = Ride.objects.filter(status=Ride.STATUS_COMPLETED)
    done_today = done.filter(completed_at__gte=today)
    done_yday = done.filter(completed_at__gte=yesterday, completed_at__lt=today)
    revenue_today = _money(done_today)
    revenue_yday = _money(done_yday)

    # Revenue per day, last 14 days (completed rides, fare + tip).
    days = []
    for i in range(13, -1, -1):
        start = today - timedelta(days=i)
        qs = done.filter(completed_at__gte=start, completed_at__lt=start + timedelta(days=1))
        days.append({"date": start, "revenue": _money(qs), "rides": qs.count(), "is_today": i == 0})
    axis_max = _nice_max(max(float(d["revenue"]) for d in days))
    plot_h, col_w, band = 180, 22, 44
    for idx, d in enumerate(days):
        h = 0 if axis_max == 0 else float(d["revenue"]) / axis_max * plot_h
        d["h"] = round(h, 1)
        d["x"] = idx * band + (band - col_w) / 2
        d["y"] = round(plot_h - h, 1)
        d["label"] = _compact(d["revenue"])
        d["path"] = _column_path(d["x"] + 48, plot_h, col_w, h)
    peak = max(days, key=lambda d: d["revenue"])
    for d in days:
        d["show_label"] = d["h"] > 0 and (d["is_today"] or d is peak)
        d["cx"] = d["x"] + 48 + col_w / 2
        d["band_x"] = d["x"] + 48 - (band - col_w) / 2
    ticks = [{"value": _compact(axis_max * f), "y": round(plot_h - plot_h * f, 1)} for f in (0, 0.25, 0.5, 0.75, 1)]

    last30 = done.filter(completed_at__gte=today - timedelta(days=29))
    by_vehicle = []
    counts = dict(last30.values_list("vehicle_type__code").annotate(c=Count("id")))
    top = max(counts.values(), default=0) or 1
    for vt in VehicleType.objects.filter(is_active=True):
        c = counts.get(vt.code, 0)
        by_vehicle.append({"name": vt.name, "count": c, "pct": round(c / top * 100, 1)})

    pay_counts = dict(last30.values_list("payment_method").annotate(c=Count("id")))
    pay_top = max(pay_counts.values(), default=0) or 1
    by_payment = [
        {"name": label, "count": pay_counts.get(code, 0), "pct": round(pay_counts.get(code, 0) / pay_top * 100, 1)}
        for code, label in Ride.PAYMENT_CHOICES
    ]

    active = Ride.objects.filter(status__in=Ride.ACTIVE_STATUSES)
    top_drivers = (
        DriverProfile.objects.select_related("user", "vehicle_type")
        .annotate(done=Count("rides", filter=Q(rides__status=Ride.STATUS_COMPLETED)))
        .order_by("-done", "-rating")[:5]
    )
    avg_rating = done.filter(rating__isnull=False).aggregate(a=Avg("rating"))["a"]

    return {
        "dash": {
            "generated": now,
            "revenue_today": revenue_today,
            "revenue_delta": _delta(revenue_today, revenue_yday),
            "commission_today": (done_today.aggregate(f=Sum("final_fare"))["f"] or ZERO) * commission,
            "rides_today": done_today.count(),
            "rides_delta": _delta(done_today.count(), done_yday.count()),
            "requests_today": Ride.objects.filter(created_at__gte=today).count(),
            "cancelled_today": Ride.objects.filter(created_at__gte=today, status=Ride.STATUS_CANCELLED).count(),
            "active_now": active.count(),
            "searching_now": active.filter(status=Ride.STATUS_SEARCHING).count(),
            "drivers_online": DriverProfile.objects.filter(is_online=True).count(),
            "drivers_total": DriverProfile.objects.count(),
            "riders_total": User.objects.filter(role=User.ROLE_RIDER, is_staff=False).count(),
            "avg_rating": round(avg_rating, 2) if avg_rating else None,
            "revenue_14d": sum((d["revenue"] for d in days), ZERO),
            "rides_14d": sum(d["rides"] for d in days),
            "days": days,
            "ticks": ticks,
            "plot_h": plot_h,
            "plot_w": band * len(days) + 48,
            "band": band,
            "axis_w": band * len(days),
            "by_vehicle": by_vehicle,
            "by_payment": by_payment,
            "recent": Ride.objects.select_related("rider", "driver__user", "vehicle_type")[:8],
            "top_drivers": top_drivers,
            "pricing": pricing,
        }
    }
