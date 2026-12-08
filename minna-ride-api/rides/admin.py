from django.contrib import admin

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
    list_display = ("id", "rider", "driver", "vehicle_type", "pickup_name", "dropoff_name", "status",
                    "estimated_fare", "payment_method", "is_paid", "created_at")
    list_filter = ("status", "vehicle_type", "payment_method", "is_paid")
    search_fields = ("pickup_name", "dropoff_name", "rider__phone", "driver__plate_number")
    date_hierarchy = "created_at"
    raw_id_fields = ("rider", "driver")


# --- Dashboard on the admin home page ---------------------------------------------

from django.contrib import messages  # noqa: E402
from django.shortcuts import redirect  # noqa: E402
from django.views.decorators.http import require_POST  # noqa: E402

from . import dashboard  # noqa: E402

_default_index = admin.site.index


def _dashboard_index(request, extra_context=None):
    from django.utils import timezone
    hour = timezone.localtime().hour
    greeting = "Good morning" if hour < 12 else "Good afternoon" if hour < 17 else "Good evening"
    return _default_index(request, {**dashboard.build(), "greeting": greeting, **(extra_context or {})})


admin.site.index = _dashboard_index


@require_POST
def toggle_surge(request):
    """One-click surge on/off from the dashboard (staff only, via admin_view)."""
    if not request.user.has_perm("rides.change_pricingsettings"):
        messages.error(request, "You don't have permission to change pricing.")
        return redirect("admin:index")
    p = PricingSettings.current()
    p.surge_enabled = not p.surge_enabled
    p.save()
    messages.success(
        request,
        f"Surge pricing is now ON ({p.surge_multiplier}x)." if p.surge_enabled else "Surge pricing is now OFF.",
    )
    return redirect("admin:index")
