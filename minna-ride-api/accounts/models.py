from django.contrib.auth.models import AbstractUser
from django.db import models


class User(AbstractUser):
    """A rider, driver or staff member. Riders and drivers sign in by phone."""

    ROLE_RIDER = "rider"
    ROLE_DRIVER = "driver"
    ROLE_CHOICES = [(ROLE_RIDER, "Rider"), (ROLE_DRIVER, "Driver")]

    phone = models.CharField(max_length=20, unique=True, null=True, blank=True)
    role = models.CharField(max_length=10, choices=ROLE_CHOICES, default=ROLE_RIDER)
    photo_url = models.CharField(max_length=500, blank=True, help_text="Full URL, or a path such as /static/avatars/m1.png")

    @property
    def display_name(self):
        return self.get_full_name() or self.first_name or self.phone or self.username


class PhoneOTP(models.Model):
    phone = models.CharField(max_length=20, db_index=True)
    code = models.CharField(max_length=6)
    created_at = models.DateTimeField(auto_now_add=True)
    used = models.BooleanField(default=False)
    attempts = models.PositiveSmallIntegerField(default=0, help_text="Wrong guesses so far.")

    class Meta:
        ordering = ["-created_at"]
        verbose_name = "phone OTP"


class DriverProfile(models.Model):
    user = models.OneToOneField(User, on_delete=models.CASCADE, related_name="driver")
    vehicle_type = models.ForeignKey(
        "rides.VehicleType", on_delete=models.PROTECT, related_name="drivers"
    )
    car_model = models.CharField(max_length=60)
    car_color = models.CharField(max_length=30, blank=True)
    plate_number = models.CharField(max_length=20)
    rating = models.DecimalField(max_digits=3, decimal_places=2, default=5.00)
    total_trips = models.PositiveIntegerField(default=0)
    is_online = models.BooleanField(default=False)
    is_demo = models.BooleanField(
        default=False, help_text="Simulated driver that the API auto-assigns to rides for demos."
    )
    lat = models.FloatField(default=9.6139)
    lng = models.FloatField(default=6.5569)
    location_updated_at = models.DateTimeField(auto_now=True)

    def __str__(self):
        return f"{self.user.display_name} ({self.plate_number})"
