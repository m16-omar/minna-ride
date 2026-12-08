from django.contrib import admin
from django.utils.html import format_html

from .models import Place, PricingSettings, Ride, VehicleType


@admin.register(PricingSettings)
class PricingSettingsAdmin(admin.ModelAdmin):
    list_display = ("__str__", "base_fare", "keke_per_km", "car_per_km", "surge_enabled", "surge_multiplier", "updated_at")
    fieldsets = (
        ("Fares (₦)", {"fields": ("base_fare", "keke_per_km", "car_per_km", "minimum_fare")}),
        ("Surge pricing", {"fields": ("surge_enabled", "surge_multiplier")}),
        ("Commission", {"fields": ("driver_commission_percent",)}),
    )

    def has_add_permission(self, request):
        return not PricingSettings.objects.exists()

    def has_delete_permission(self, request, obj=None):
        return False


@admin.register(VehicleType)
class VehicleTypeAdmin(admin.ModelAdmin):
    list_display = ("name", "code", "category", "seats", "class_multiplier", "avg_speed_kmh", "sort_order", "is_active")
    list_editable = ("class_multiplier", "sort_order", "is_active")


@admin.register(Place)
class PlaceAdmin(admin.ModelAdmin):
    list_display = ("name", "area", "lat", "lng", "is_popular")
    list_editable = ("is_popular",)
    search_fields = ("name", "area")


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
