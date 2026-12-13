"""Context for the admin app shell (sidebar navigation, live counts, surge state).

Registered as a template context processor; it only does work on /admin/ pages
for signed-in staff, so the API and status page are unaffected.
"""
from django.urls import NoReverseMatch, reverse

from accounts.models import DriverProfile
from support.models import SafetyAlert, SupportTicket

from .models import PricingSettings, Ride

# (section, [(label, icon, url name, url args, query, permission, badge key)])
NAV = [
    ("Overview", [
        ("Dashboard", "grid", "admin:index", None, "", None, None),
    ]),
    ("Operations", [
        ("All rides", "route", "admin:rides_ride_changelist", None, "", "rides.view_ride", None),
        ("Live now", "pulse", "admin:rides_ride_changelist", None,
         "status__in=searching,accepted,arrived,in_progress", "rides.view_ride", "active"),
        ("Waiting for driver", "clock", "admin:rides_ride_changelist", None,
         "status__exact=searching", "rides.view_ride", "searching"),
    ]),
    ("People", [
        ("Drivers", "car", "admin:accounts_driverprofile_changelist", None, "", "accounts.view_driverprofile", "online"),
        ("Riders", "users", "admin:accounts_user_changelist", None, "role__exact=rider&is_staff__exact=0", "accounts.view_user", None),
        ("Team", "shield", "admin:accounts_user_changelist", None, "is_staff__exact=1", "accounts.view_user", None),
    ]),
    ("Safety & help", [
        ("SOS alerts", "siren", "admin:support_safetyalert_changelist", None, "", "support.view_safetyalert", "sos"),
        ("Help requests", "help", "admin:support_supportticket_changelist", None, "", "support.view_supportticket", "tickets"),
    ]),
    ("Money", [
        ("Wallets", "wallet", "admin:wallet_wallet_changelist", None, "", "wallet.view_wallet", None),
        ("Transactions", "receipt", "admin:wallet_transaction_changelist", None, "", "wallet.view_transaction", None),
    ]),
    ("Settings", [
        ("Fares & surge", "naira", "admin:rides_pricingsettings_change", [1], "", "rides.view_pricingsettings", None),
        ("Vehicle types", "layers", "admin:rides_vehicletype_changelist", None, "", "rides.view_vehicletype", None),
        ("Places", "pin", "admin:rides_place_changelist", None, "", "rides.view_place", None),
        ("OTP codes", "key", "admin:accounts_phoneotp_changelist", None, "", "accounts.view_phoneotp", None),
    ]),
]


def _match(request, path, query):
    """Active when the path matches and, for filtered links, the filter matches too."""
    if path == reverse("admin:index"):
        return request.path == path
    if not request.path.startswith(path):
        return False
    current = request.GET.urlencode().replace("%2C", ",")
    if query:
        return all(part in current for part in query.split("&"))
    # Unfiltered link: active unless a sibling filtered link claims this page.
    return not any(k in request.GET for k in ("status__in", "status__exact", "role__exact", "is_staff__exact"))


def admin_shell(request):
    if not request.path.startswith("/admin/") or not getattr(request, "user", None) or not request.user.is_staff:
        return {}

    active = Ride.objects.filter(status__in=Ride.ACTIVE_STATUSES)
    counts = {
        "active": active.count(),
        "searching": active.filter(status=Ride.STATUS_SEARCHING).count(),
        "online": DriverProfile.objects.filter(is_online=True).count(),
        "sos": SafetyAlert.objects.filter(resolved=False).count(),
        "tickets": SupportTicket.objects.filter(status=SupportTicket.STATUS_OPEN).count(),
    }

    sections = []
    for title, items in NAV:
        links = []
        for label, icon, name, args, query, perm, badge in items:
            if perm and not request.user.has_perm(perm):
                continue
            try:
                path = reverse(name, args=args)
            except NoReverseMatch:
                continue
            links.append({
                "label": label,
                "icon": icon,
                "url": path + (f"?{query}" if query else ""),
                "active": _match(request, path, query),
                "badge": counts.get(badge) if badge else None,
                "badge_kind": badge,
            })
        if links:
            sections.append({"title": title, "links": links})

    latest_sos = SafetyAlert.objects.filter(resolved=False).select_related("user").order_by("-created_at").first()
    return {"mr_nav": sections, "mr_counts": counts, "mr_pricing": PricingSettings.current(), "mr_sos": latest_sos}
