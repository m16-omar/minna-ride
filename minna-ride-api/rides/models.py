from decimal import Decimal

from django.conf import settings
from django.db import models


class Place(models.Model):
    """A named spot in Minna offered as a quick pickup or drop-off choice."""

    name = models.CharField(max_length=80, unique=True)
    area = models.CharField(max_length=80, blank=True)
    lat = models.FloatField()
    lng = models.FloatField()
    is_popular = models.BooleanField(default=True)

    class Meta:
        ordering = ["name"]

    def __str__(self):
        return self.name


class PricingSettings(models.Model):
    """Single-row table holding the fares an admin can change in Django admin."""

    base_fare = models.DecimalField(max_digits=10, decimal_places=2, default=Decimal("500"))
    keke_per_km = models.DecimalField(max_digits=10, decimal_places=2, default=Decimal("250"))
    car_per_km = models.DecimalField(max_digits=10, decimal_places=2, default=Decimal("350"))
    minimum_fare = models.DecimalField(max_digits=10, decimal_places=2, default=Decimal("700"))
    surge_enabled = models.BooleanField(default=False)
    surge_multiplier = models.DecimalField(
        max_digits=4, decimal_places=2, default=Decimal("1.50"),
        help_text="Applied to every fare while surge is enabled, e.g. 1.5 = 50% more.",
    )
    driver_commission_percent = models.DecimalField(
        max_digits=5, decimal_places=2, default=Decimal("15"),
        help_text="Share of each fare Minna Ride keeps.",
    )
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        verbose_name = "pricing settings"
        verbose_name_plural = "pricing settings"

    def __str__(self):
        return "Minna pricing"

    def save(self, *args, **kwargs):
        self.pk = 1
        super().save(*args, **kwargs)

    @classmethod
    def current(cls):
        obj, _ = cls.objects.get_or_create(pk=1)
        return obj

    @property
    def active_surge(self):
        return self.surge_multiplier if self.surge_enabled else Decimal("1")


class VehicleType(models.Model):
    CATEGORY_KEKE = "keke"
    CATEGORY_CAR = "car"
    CATEGORY_CHOICES = [(CATEGORY_KEKE, "Keke (per-km keke rate)"), (CATEGORY_CAR, "Car (per-km car rate)")]

    code = models.SlugField(unique=True)
    name = models.CharField(max_length=40)
    description = models.CharField(max_length=80, blank=True)
    category = models.CharField(max_length=10, choices=CATEGORY_CHOICES)
    seats = models.PositiveSmallIntegerField(default=4)
    class_multiplier = models.DecimalField(
        max_digits=4, decimal_places=2, default=Decimal("1.00"),
        help_text="Comfort premium on top of the per-km rate (Sedan 1.2, SUV 1.6, ...).",
    )
    avg_speed_kmh = models.PositiveSmallIntegerField(default=30)
    sort_order = models.PositiveSmallIntegerField(default=0)
    is_active = models.BooleanField(default=True)

    class Meta:
        ordering = ["sort_order"]

    def __str__(self):
        return self.name


class Ride(models.Model):
    STATUS_SEARCHING = "searching"
    STATUS_ACCEPTED = "accepted"
    STATUS_ARRIVED = "arrived"
    STATUS_IN_PROGRESS = "in_progress"
    STATUS_COMPLETED = "completed"
    STATUS_CANCELLED = "cancelled"
    STATUS_CHOICES = [
        (STATUS_SEARCHING, "Searching for driver"),
        (STATUS_ACCEPTED, "Driver on the way"),
        (STATUS_ARRIVED, "Driver arrived"),
        (STATUS_IN_PROGRESS, "On trip"),
        (STATUS_COMPLETED, "Completed"),
        (STATUS_CANCELLED, "Cancelled"),
    ]
    ACTIVE_STATUSES = [STATUS_SEARCHING, STATUS_ACCEPTED, STATUS_ARRIVED, STATUS_IN_PROGRESS]

    PAY_CASH = "cash"
    PAY_TRANSFER = "transfer"
    PAY_CARD = "card"
    PAY_WALLET = "wallet"
    PAYMENT_CHOICES = [
        (PAY_CASH, "Cash"), (PAY_TRANSFER, "Transfer"), (PAY_CARD, "Card"), (PAY_WALLET, "Wallet"),
    ]

    rider = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="rides")
    driver = models.ForeignKey(
        "accounts.DriverProfile", on_delete=models.SET_NULL, null=True, blank=True, related_name="rides"
    )
    vehicle_type = models.ForeignKey(VehicleType, on_delete=models.PROTECT)
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default=STATUS_SEARCHING)

    pickup_name = models.CharField(max_length=120)
    pickup_lat = models.FloatField()
    pickup_lng = models.FloatField()
    dropoff_name = models.CharField(max_length=120)
    dropoff_lat = models.FloatField()
    dropoff_lng = models.FloatField()

    distance_km = models.DecimalField(max_digits=6, decimal_places=2)
    duration_min = models.PositiveIntegerField()
    surge_multiplier = models.DecimalField(max_digits=4, decimal_places=2, default=Decimal("1"))
    estimated_fare = models.DecimalField(max_digits=10, decimal_places=2)
    final_fare = models.DecimalField(max_digits=10, decimal_places=2, null=True, blank=True)
    tip = models.DecimalField(max_digits=10, decimal_places=2, default=Decimal("0"))

    payment_method = models.CharField(max_length=10, choices=PAYMENT_CHOICES, default=PAY_CASH)
    is_paid = models.BooleanField(default=False)

    rating = models.PositiveSmallIntegerField(null=True, blank=True)
    rating_comment = models.CharField(max_length=255, blank=True)
    rider_rating = models.PositiveSmallIntegerField(
        null=True, blank=True, help_text="How the driver rated the rider (1-5)."
    )

    rejected_by = models.ManyToManyField("accounts.DriverProfile", blank=True, related_name="+")

    created_at = models.DateTimeField(auto_now_add=True)
    accepted_at = models.DateTimeField(null=True, blank=True)
    started_at = models.DateTimeField(null=True, blank=True)
    completed_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ["-created_at"]

    def __str__(self):
        return f"#{self.pk} {self.pickup_name} → {self.dropoff_name} ({self.status})"

    @property
    def total_paid(self):
        return (self.final_fare or self.estimated_fare) + self.tip
