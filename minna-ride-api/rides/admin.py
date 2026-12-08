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
