from django.contrib import admin
from django.contrib.auth.admin import UserAdmin as BaseUserAdmin

from .models import DriverProfile, PhoneOTP, User


@admin.register(User)
class UserAdmin(BaseUserAdmin):
    list_display = ("username", "phone", "first_name", "last_name", "email", "role", "is_staff")
    list_filter = ("role", "is_staff", "is_active")
    search_fields = ("username", "phone", "first_name", "last_name", "email")
    fieldsets = BaseUserAdmin.fieldsets + (
        ("Minna Ride", {"fields": ("phone", "role", "photo_url")}),
    )


@admin.register(DriverProfile)
class DriverProfileAdmin(admin.ModelAdmin):
    list_display = ("user", "vehicle_type", "car_model", "plate_number", "rating", "total_trips", "is_online")
    list_filter = ("is_online", "vehicle_type")
    list_editable = ("is_online",)
    search_fields = ("user__first_name", "user__last_name", "plate_number")


@admin.register(PhoneOTP)
class PhoneOTPAdmin(admin.ModelAdmin):
    list_display = ("phone", "code", "created_at", "used")
