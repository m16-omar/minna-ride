from django.contrib import admin, messages
from django.urls import reverse
from django.utils import timezone
from django.utils.html import format_html

from rides.admin_ui import person, pill, stack

from .models import EmergencyContact, SafetyAlert, SupportTicket


def _ride_link(ride):
    if not ride:
        return "–"
    return format_html('<a href="{}">#{}</a><span class="mr-cell-sub">{} → {}</span>',
                       reverse("admin:rides_ride_change", args=[ride.pk]), ride.pk, ride.pickup_name, ride.dropoff_name)


def _when(dt):
    return timezone.localtime(dt).strftime("%-d %b %Y, %-I:%M %p")


@admin.register(SafetyAlert)
class SafetyAlertAdmin(admin.ModelAdmin):
    """SOS presses from the app. Open alerts are listed first."""
    list_display = ("alert", "who", "ride_info", "where", "contacts", "state")
    list_display_links = ("alert",)
    list_filter = ("resolved",)
    search_fields = ("user__phone", "user__first_name", "user__last_name")
    list_select_related = ("user", "ride")
    actions = ("mark_resolved",)
    fieldsets = (
        ("Alert", {"fields": ("who", "raised", "ride_info", "where", "contacts")}),
        ("Follow-up", {"fields": ("resolved", "notes")}),
    )
    readonly_fields = ("who", "raised", "ride_info", "where", "contacts")

    def has_add_permission(self, request):
        return False

    def save_model(self, request, obj, form, change):
        if obj.resolved and not obj.resolved_at:
            obj.resolved_at = timezone.now()
        if not obj.resolved:
            obj.resolved_at = None
        super().save_model(request, obj, form, change)

    @admin.display(description="Alert", ordering="created_at")
    def alert(self, obj):
        return stack(f"SOS #{obj.pk}", _when(obj.created_at))

    @admin.display(description="Raised")
    def raised(self, obj):
        return _when(obj.created_at)

    @admin.display(description="Person", ordering="user__first_name")
    def who(self, obj):
        return person(obj.user)

    @admin.display(description="Ride")
    def ride_info(self, obj):
        return _ride_link(obj.ride)

    @admin.display(description="Location")
    def where(self, obj):
        if obj.lat is None or obj.lng is None:
            return "Not shared"
        return format_html('<a href="https://www.openstreetmap.org/?mlat={}&mlon={}#map=17/{}/{}" target="_blank" '
                           'rel="noopener">Open map ↗</a>', obj.lat, obj.lng, obj.lat, obj.lng)

    @admin.display(description="Emergency contacts")
    def contacts(self, obj):
        people = list(obj.user.emergency_contacts.all())
        if not people:
            return "None saved"
        return format_html("<br>".join(["{}"] * len(people)), *[f"{c.name} · {c.phone}" for c in people])

    @admin.display(description="Status", ordering="resolved")
    def state(self, obj):
        return pill("completed", "Resolved") if obj.resolved else pill("cancelled", "Needs action")

    @admin.action(description="Mark selected alerts as resolved")
    def mark_resolved(self, request, queryset):
        n = queryset.filter(resolved=False).update(resolved=True, resolved_at=timezone.now())
        messages.success(request, f"{n} alert{'s' if n != 1 else ''} marked resolved.")


@admin.register(SupportTicket)
class SupportTicketAdmin(admin.ModelAdmin):
    """Problems reported from the app. Writing a reply and saving shows it to the rider."""
    list_display = ("ticket", "who", "category_pill", "summary", "ride_info", "state")
    list_display_links = ("ticket",)
    list_filter = ("status", "category")
    search_fields = ("message", "user__phone", "user__first_name", "user__last_name")
    list_select_related = ("user", "ride")
    actions = ("mark_resolved",)
    fieldsets = (
        ("Report", {"fields": ("who", "raised", "category", "ride_info", "message")}),
        ("Your reply", {"fields": ("reply", "status"),
                        "description": "The rider sees this reply in the app under Help → Your reports."}),
    )
    readonly_fields = ("who", "raised", "ride_info", "message")

    def has_add_permission(self, request):
        return False

    def save_model(self, request, obj, form, change):
        # Replying closes the ticket unless staff deliberately keep it open.
        if "reply" in form.changed_data and obj.reply.strip() and "status" not in form.changed_data:
            obj.status = SupportTicket.STATUS_RESOLVED
        super().save_model(request, obj, form, change)

    @admin.display(description="Report", ordering="created_at")
    def ticket(self, obj):
        return stack(f"#{obj.pk}", _when(obj.created_at))

    @admin.display(description="Raised")
    def raised(self, obj):
        return _when(obj.created_at)

    @admin.display(description="Person", ordering="user__first_name")
    def who(self, obj):
        return person(obj.user)

    @admin.display(description="Category", ordering="category")
    def category_pill(self, obj):
        return pill("searching" if obj.category == "safety" else "offline", obj.get_category_display())

    @admin.display(description="Message")
    def summary(self, obj):
        text = obj.message if len(obj.message) <= 90 else obj.message[:88].rstrip() + "…"
        return text

    @admin.display(description="Ride")
    def ride_info(self, obj):
        return _ride_link(obj.ride)

    @admin.display(description="Status", ordering="status")
    def state(self, obj):
        if obj.status == SupportTicket.STATUS_RESOLVED:
            return pill("completed", "Replied" if obj.reply else "Resolved")
        return pill("searching", "Open")

    @admin.action(description="Mark selected reports as resolved")
    def mark_resolved(self, request, queryset):
        n = queryset.update(status=SupportTicket.STATUS_RESOLVED)
        messages.success(request, f"{n} report{'s' if n != 1 else ''} marked resolved.")


class EmergencyContactInline(admin.TabularInline):
    model = EmergencyContact
    extra = 0
    fields = ("name", "phone")
    verbose_name_plural = "Emergency contacts"
