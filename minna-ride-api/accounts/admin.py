from django.contrib import admin, messages
from django.contrib.auth.admin import UserAdmin as BaseUserAdmin
from django.db.models import Avg, Count, Max, Q, Sum
from django.urls import reverse
from django.utils import timezone
from django.utils.html import format_html
from django.utils.timesince import timesince

from rides.admin_ui import mini_table, money, naira, person, pill, stack
from rides.models import PricingSettings, Ride
from support.admin import EmergencyContactInline

from .models import DriverProfile, PhoneOTP, User

BUSY = [Ride.STATUS_ACCEPTED, Ride.STATUS_ARRIVED, Ride.STATUS_IN_PROGRESS]


def _ride_rows(rides):
    rows = []
    for r in rides:
        url = reverse("admin:rides_ride_change", args=[r.pk])
        rows.append([
            format_html('<a href="{}">#{}</a>', url, r.pk),
            stack(f"{r.pickup_name} → {r.dropoff_name}", f"{r.vehicle_type.name} · {r.distance_km} km"),
            pill(r.status, r.get_status_display()),
            money(r.total_paid),
            timezone.localtime(r.created_at).strftime("%-d %b, %-I:%M %p"),
        ])
    return rows


@admin.register(User)
class UserAdmin(BaseUserAdmin):
    list_display = ("who", "role_pill", "trips", "rider_stars", "wallet_balance", "last_ride", "date_joined")
    list_display_links = ("who",)
    list_filter = ("role", "is_staff", "is_active")
    search_fields = ("username", "phone", "first_name", "last_name", "email")
    ordering = ("-date_joined",)
    list_per_page = 50
    fieldsets = (
        ("Profile", {"fields": ("first_name", "last_name", "phone", "email", "photo_url", "role")}),
        ("Activity", {"fields": ("ride_history", "wallet_summary")}),
        ("Sign-in", {"fields": ("username", "password", "last_login", "date_joined"), "classes": ("collapse",)}),
        ("Admin access", {"fields": ("is_active", "is_staff", "is_superuser", "groups", "user_permissions"),
                          "classes": ("collapse",)}),
    )
    readonly_fields = ("ride_history", "wallet_summary", "last_login", "date_joined")
    inlines = [EmergencyContactInline]

    def get_inlines(self, request, obj):
        return self.inlines if obj else []

    def get_queryset(self, request):
        return super().get_queryset(request).select_related("wallet").annotate(
            n_rides=Count("rides", distinct=True), last_ride_at=Max("rides__created_at"),
            rider_avg=Avg("rides__rider_rating"))

    @admin.display(description="Person", ordering="first_name")
    def who(self, obj):
        return person(obj)

    @admin.display(description="Role", ordering="role")
    def role_pill(self, obj):
        if obj.is_superuser:
            return pill("staff", "Super admin")
        if obj.is_staff:
            return pill("staff", "Staff")
        return pill(obj.role, obj.get_role_display())

    @admin.display(description="Rides", ordering="n_rides")
    def trips(self, obj):
        return obj.n_rides

    @admin.display(description="Rating", ordering="rider_avg")
    def rider_stars(self, obj):
        if obj.rider_avg is None:
            return "–"
        return format_html('<span class="mr-star">★</span> {}', f"{obj.rider_avg:.2f}")

    @admin.display(description="Wallet", ordering="wallet__balance")
    def wallet_balance(self, obj):
        wallet = getattr(obj, "wallet", None)
        return money(wallet.balance) if wallet else "–"

    @admin.display(description="Last ride", ordering="last_ride_at")
    def last_ride(self, obj):
        if not obj.last_ride_at:
            return "–"
        return format_html('<span title="{}">{} ago</span>', obj.last_ride_at,
                           timesince(obj.last_ride_at).split(",")[0])

    @admin.display(description="Recent rides")
    def ride_history(self, obj):
        rides = obj.rides.select_related("vehicle_type").order_by("-created_at")[:8] if obj.pk else []
        if not rides:
            return "No rides yet."
        return mini_table(["Ride", "Route", "Status", "Fare", "When"], _ride_rows(rides))

    @admin.display(description="Wallet")
    def wallet_summary(self, obj):
        wallet = getattr(obj, "wallet", None) if obj.pk else None
        if not wallet:
            return "No wallet."
        url = reverse("admin:wallet_wallet_change", args=[wallet.pk])
        return format_html('{} <a class="mr-inline-link" href="{}">Open wallet →</a>', money(wallet.balance), url)


@admin.register(DriverProfile)
class DriverProfileAdmin(admin.ModelAdmin):
    list_display = ("driver", "vehicle", "plate", "stars", "trips_done", "payout", "state")
    list_display_links = ("driver",)
    list_filter = ("is_online", "vehicle_type", "is_demo")
    search_fields = ("user__first_name", "user__last_name", "user__phone", "plate_number", "car_model")
    list_select_related = ("user", "vehicle_type")
    actions = ("go_online", "go_offline")
    list_per_page = 50
    fieldsets = (
        ("Driver", {"fields": ("user", "is_online", "is_demo")}),
        ("Vehicle", {"fields": ("vehicle_type", "car_model", "car_color", "plate_number")}),
        ("Performance", {"fields": ("rating", "total_trips", "earnings_summary", "ride_history")}),
        ("Last known location", {"fields": ("lat", "lng", "location_updated_at"), "classes": ("collapse",)}),
    )
    readonly_fields = ("earnings_summary", "ride_history", "location_updated_at")
    raw_id_fields = ("user",)

    def get_queryset(self, request):
        done = Q(rides__status=Ride.STATUS_COMPLETED)
        return super().get_queryset(request).annotate(
            n_done=Count("rides", filter=done),
            earned=Sum("rides__final_fare", filter=done),
            n_busy=Count("rides", filter=Q(rides__status__in=BUSY)),
        )

    def _keep(self):
        return 1 - PricingSettings.current().driver_commission_percent / 100

    @admin.display(description="Driver", ordering="user__first_name")
    def driver(self, obj):
        return person(obj.user)

    @admin.display(description="Vehicle", ordering="vehicle_type__sort_order")
    def vehicle(self, obj):
        car = " · ".join(x for x in (obj.car_color, obj.car_model) if x)
        return stack(obj.vehicle_type.name if obj.vehicle_type_id else "–", car)

    @admin.display(description="Plate", ordering="plate_number")
    def plate(self, obj):
        return format_html('<span class="mr-plate">{}</span>', obj.plate_number)

    @admin.display(description="Rating", ordering="rating")
    def stars(self, obj):
        return format_html('<span class="mr-star">★</span> {}', f"{obj.rating:.2f}")

    @admin.display(description="Completed", ordering="n_done")
    def trips_done(self, obj):
        return stack(obj.n_done, f"{obj.total_trips:,} lifetime")

    @admin.display(description="Payout", ordering="earned")
    def payout(self, obj):
        return money((obj.earned or 0) * self._keep())

    @admin.display(description="Status", ordering="is_online")
    def state(self, obj):
        if obj.n_busy:
            return pill("in_progress", "On a trip")
        return pill("online", "Online") if obj.is_online else pill("offline", "Offline")

    @admin.action(description="Set selected drivers online")
    def go_online(self, request, queryset):
        n = queryset.update(is_online=True)
        messages.success(request, f"{n} driver{'s' if n != 1 else ''} set online.")

    @admin.action(description="Set selected drivers offline")
    def go_offline(self, request, queryset):
        n = queryset.update(is_online=False)
        messages.success(request, f"{n} driver{'s' if n != 1 else ''} set offline.")

    @admin.display(description="Earnings")
    def earnings_summary(self, obj):
        if not obj.pk:
            return "–"
        done = obj.rides.filter(status=Ride.STATUS_COMPLETED)
        gross = done.aggregate(s=Sum("final_fare"))["s"] or 0
        tips = done.aggregate(s=Sum("tip"))["s"] or 0
        keep = gross * self._keep()
        return format_html(
            '<div class="mr-facts"><div><small>Completed trips</small><b>{}</b></div><div><small>Fares collected</small><b>{}</b></div>'
            '<div><small>Driver payout</small><b>{}</b></div><div><small>Tips</small><b>{}</b></div></div>',
            done.count(), naira(gross), naira(keep), naira(tips))

    @admin.display(description="Recent rides")
    def ride_history(self, obj):
        rides = obj.rides.select_related("vehicle_type").order_by("-created_at")[:8] if obj.pk else []
        if not rides:
            return "No rides yet."
        return mini_table(["Ride", "Route", "Status", "Fare", "When"], _ride_rows(rides))


@admin.register(PhoneOTP)
class PhoneOTPAdmin(admin.ModelAdmin):
    list_display = ("phone", "code", "created_at", "used_pill")
    list_filter = ("used",)
    search_fields = ("phone",)

    @admin.display(description="Status", ordering="used")
    def used_pill(self, obj):
        return pill("completed", "Used") if obj.used else pill("searching", "Unused")
