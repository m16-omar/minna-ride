from django.contrib import admin
from django.shortcuts import redirect
from django.utils.html import format_html

from .admin_ui import money, pill
from .pricing import fare_for

from .models import Place, PricingSettings, Ride, VehicleType


@admin.register(PricingSettings)
class PricingSettingsAdmin(admin.ModelAdmin):
    """One row of fares for the whole city. The list page jumps straight to the editor."""
    change_form_template = "admin/rides/pricingsettings/change_form.html"
    fieldsets = (
        ("Fares", {"fields": ("base_fare", "keke_per_km", "car_per_km", "minimum_fare"),
                   "description": "In Naira. A trip costs (base fare + per-km rate × km) × the vehicle's class multiplier, "
                                  "rounded up to the nearest ₦50, and never less than the minimum fare."}),
        ("Surge pricing", {"fields": ("surge_enabled", "surge_multiplier"),
                           "description": "Use surge at busy times or in bad weather. It multiplies every new fare."}),
        ("Commission", {"fields": ("driver_commission_percent",)}),
    )

    def has_add_permission(self, request):
        return not PricingSettings.objects.exists()

    def has_delete_permission(self, request, obj=None):
        return False

    def changelist_view(self, request, extra_context=None):
        return redirect("admin:rides_pricingsettings_change", PricingSettings.current().pk)

    def change_view(self, request, object_id, form_url="", extra_context=None):
        vehicles = [{"name": v.name, "keke": v.category == "keke", "mult": float(v.class_multiplier)}
                    for v in VehicleType.objects.filter(is_active=True)]
        return super().change_view(request, object_id, form_url, {**(extra_context or {}), "mr_vehicles": vehicles})


@admin.register(VehicleType)
class VehicleTypeAdmin(admin.ModelAdmin):
    list_display = ("name", "code", "kind", "seats", "class_multiplier", "avg_speed_kmh", "sample_fare", "sort_order", "is_active")
    list_editable = ("class_multiplier", "sort_order", "is_active")
    list_display_links = ("name",)

    @admin.display(description="Category", ordering="category")
    def kind(self, obj):
        return pill("keke" if obj.category == "keke" else "car", obj.get_category_display())

    @admin.display(description="5 km trip today")
    def sample_fare(self, obj):
        return money(fare_for(PricingSettings.current(), obj, 5))


@admin.register(Place)
class PlaceAdmin(admin.ModelAdmin):
    list_display = ("name", "area", "where", "is_popular")
    list_editable = ("is_popular",)
    list_filter = ("is_popular",)
    search_fields = ("name", "area")

    @admin.display(description="Location")
    def where(self, obj):
        return format_html('<a href="https://www.openstreetmap.org/?mlat={}&mlon={}#map=16/{}/{}" target="_blank" rel="noopener">'
                           '{}, {} ↗</a>', obj.lat, obj.lng, obj.lat, obj.lng, f"{obj.lat:.4f}", f"{obj.lng:.4f}")


@admin.register(Ride)
class RideAdmin(admin.ModelAdmin):
    list_display = ("ride", "route", "rider_name", "driver_name", "status_pill", "fare", "payment", "created_at")
    list_display_links = ("ride", "route")
    list_filter = ("status", "vehicle_type", "payment_method", "is_paid")
    search_fields = ("pickup_name", "dropoff_name", "rider__phone", "rider__first_name", "rider__last_name",
                     "driver__plate_number", "driver__user__first_name", "driver__user__last_name")
    date_hierarchy = "created_at"
    raw_id_fields = ("rider", "driver")
    list_select_related = ("rider", "driver__user", "vehicle_type")
    list_per_page = 50
    change_form_template = "admin/rides/ride/change_form.html"
    fieldsets = (
        ("Trip", {"fields": ("status", ("rider", "driver"), "vehicle_type")}),
        ("Route", {"fields": ("pickup_name", "dropoff_name", ("distance_km", "duration_min"))}),
        ("Fare & payment", {"fields": (("estimated_fare", "final_fare"), ("surge_multiplier", "tip"),
                                       ("payment_method", "is_paid"))}),
        ("Rating", {"fields": ("rating", "rating_comment")}),
        ("Timeline", {"fields": ("created_at", "accepted_at", "started_at", "completed_at"), "classes": ("collapse",)}),
        ("Coordinates", {"fields": (("pickup_lat", "pickup_lng"), ("dropoff_lat", "dropoff_lng")), "classes": ("collapse",)}),
        ("Drivers who declined", {"fields": ("rejected_by",), "classes": ("collapse",)}),
    )
    readonly_fields = ("created_at",)
    filter_horizontal = ("rejected_by",)

    def change_view(self, request, object_id, form_url="", extra_context=None):
        ride = self.get_object(request, object_id)
        extra = dict(extra_context or {})
        if ride:
            pct = PricingSettings.current().driver_commission_percent
            fare = ride.final_fare or ride.estimated_fare
            commission = fare * pct / 100
            extra["mr_summary"] = {
                "fare": fare, "tip": ride.tip, "total": ride.total_paid, "commission": commission, "pct": pct,
                "payout": fare - commission + ride.tip,
                "steps": [
                    ("Requested", ride.created_at),
                    ("Driver accepted", ride.accepted_at),
                    ("Trip started", ride.started_at),
                    ("Cancelled" if ride.status == Ride.STATUS_CANCELLED else "Completed", ride.completed_at),
                ],
            }
        return super().change_view(request, object_id, form_url, extra)

    @admin.display(description="Ride", ordering="id")
    def ride(self, obj):
        return f"#{obj.pk}"

    @admin.display(description="Route", ordering="pickup_name")
    def route(self, obj):
        return format_html('<b>{} → {}</b><span class="mr-cell-sub">{} · {} km</span>',
                           obj.pickup_name, obj.dropoff_name, obj.vehicle_type.name, obj.distance_km)

    @admin.display(description="Rider", ordering="rider__first_name")
    def rider_name(self, obj):
        name = obj.rider.display_name
        phone = obj.rider.phone if obj.rider.phone and obj.rider.phone != name else ""
        return format_html('{}<span class="mr-cell-sub">{}</span>', name, phone)

    @admin.display(description="Driver", ordering="driver__user__first_name")
    def driver_name(self, obj):
        if not obj.driver_id:
            return "–"
        return format_html('{}<span class="mr-cell-sub">{}</span>', obj.driver.user.display_name, obj.driver.plate_number)

    @admin.display(description="Status", ordering="status")
    def status_pill(self, obj):
        return format_html('<span class="pill {}">{}</span>', obj.status, obj.get_status_display())

    @admin.display(description="Fare", ordering="estimated_fare")
    def fare(self, obj):
        return format_html("<b>₦{}</b>", f"{obj.total_paid:,.0f}")

    @admin.display(description="Payment", ordering="payment_method")
    def payment(self, obj):
        return format_html('{}<span class="mr-cell-sub">{}</span>', obj.get_payment_method_display(),
                           "Paid" if obj.is_paid else "Not paid")


# --- Dashboard on the admin home page ---------------------------------------------

from django.contrib import messages  # noqa: E402
from django.http import JsonResponse  # noqa: E402
from django.shortcuts import redirect  # noqa: E402
from django.utils.http import url_has_allowed_host_and_scheme  # noqa: E402
from django.views.decorators.http import require_POST  # noqa: E402

from . import dashboard  # noqa: E402

# The shell in templates/admin/base_site.html draws its own sidebar.
admin.site.enable_nav_sidebar = False
_default_index = admin.site.index


def _dashboard_index(request, extra_context=None):
    from django.utils import timezone
    hour = timezone.localtime().hour
    greeting = "Good morning" if hour < 12 else "Good afternoon" if hour < 17 else "Good evening"
    return _default_index(request, {**dashboard.build(), "greeting": greeting, **(extra_context or {})})


admin.site.index = _dashboard_index


def live_data(request):
    """Map and live-operations numbers, polled by the dashboard (staff only, via admin_view)."""
    return JsonResponse(dashboard.live())


@require_POST
def toggle_surge(request):
    """One-click surge on/off from the sidebar or dashboard (staff only, via admin_view)."""
    back = request.POST.get("next") or request.META.get("HTTP_REFERER") or ""
    if not url_has_allowed_host_and_scheme(back, {request.get_host()}, request.is_secure()):
        back = ""
    if not request.user.has_perm("rides.change_pricingsettings"):
        messages.error(request, "You don't have permission to change pricing.")
        return redirect(back or "admin:index")
    p = PricingSettings.current()
    p.surge_enabled = not p.surge_enabled
    p.save()
    messages.success(
        request,
        f"Surge pricing is now ON ({p.surge_multiplier}x)." if p.surge_enabled else "Surge pricing is now OFF.",
    )
    return redirect(back or "admin:index")
