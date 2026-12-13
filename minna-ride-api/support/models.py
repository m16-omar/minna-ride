"""Safety and help: emergency contacts, SOS alerts and problem reports."""
from django.conf import settings
from django.db import models

MAX_CONTACTS = 5


class EmergencyContact(models.Model):
    """Someone the rider trusts; SOS texts them the rider's location."""
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="emergency_contacts")
    name = models.CharField(max_length=80)
    phone = models.CharField(max_length=20)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["created_at"]

    def __str__(self):
        return f"{self.name} ({self.phone})"


class SafetyAlert(models.Model):
    """Raised when a rider or driver presses SOS. Staff follow up from the admin."""
    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="safety_alerts")
    ride = models.ForeignKey("rides.Ride", on_delete=models.SET_NULL, null=True, blank=True, related_name="safety_alerts")
    lat = models.FloatField(null=True, blank=True)
    lng = models.FloatField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    resolved = models.BooleanField(default=False)
    resolved_at = models.DateTimeField(null=True, blank=True)
    notes = models.TextField(blank=True, help_text="What staff did: who was called, outcome.")

    class Meta:
        ordering = ["resolved", "-created_at"]
        verbose_name = "SOS alert"

    def __str__(self):
        return f"SOS #{self.pk} from {self.user.display_name}"


class SupportTicket(models.Model):
    """A problem report from the app's Help screen."""
    CATEGORY_CHOICES = [
        ("ride", "Problem with a ride"),
        ("payment", "Payment or fare"),
        ("driver", "Driver behaviour"),
        ("lost_item", "Lost item"),
        ("safety", "Safety concern"),
        ("account", "Account or app"),
        ("other", "Something else"),
    ]
    STATUS_OPEN = "open"
    STATUS_RESOLVED = "resolved"
    STATUS_CHOICES = [(STATUS_OPEN, "Open"), (STATUS_RESOLVED, "Resolved")]

    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="support_tickets")
    ride = models.ForeignKey("rides.Ride", on_delete=models.SET_NULL, null=True, blank=True, related_name="support_tickets")
    category = models.CharField(max_length=20, choices=CATEGORY_CHOICES, default="other")
    message = models.TextField()
    status = models.CharField(max_length=10, choices=STATUS_CHOICES, default=STATUS_OPEN)
    reply = models.TextField(blank=True, help_text="Shown to the rider in the app.")
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-created_at"]
        verbose_name = "help request"

    def __str__(self):
        return f"#{self.pk} {self.get_category_display()}"
