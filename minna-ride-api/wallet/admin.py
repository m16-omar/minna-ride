from django.contrib import admin
from django.db.models import Count, Max
from django.urls import reverse
from django.utils import timezone
from django.utils.html import format_html

from rides.admin_ui import money, person, pill, signed_money

from .models import Transaction, Wallet

KIND_STYLE = {
    Transaction.KIND_TOPUP: "credit", Transaction.KIND_EARNING: "credit", Transaction.KIND_REFUND: "credit",
    Transaction.KIND_RIDE: "debit", Transaction.KIND_TIP: "debit",
}


def _kind(obj):
    return pill(KIND_STYLE.get(obj.kind, "offline"), obj.get_kind_display())


def _ride_link(obj):
    if not obj.ride_id:
        return "–"
    return format_html('<a href="{}">#{}</a>', reverse("admin:rides_ride_change", args=[obj.ride_id]), obj.ride_id)


class TransactionInline(admin.TabularInline):
    """The wallet's ledger, newest first. Read-only: balances change only through the app's flows."""
    model = Transaction
    extra = 0
    fields = ("when", "kind_pill", "description", "ride_link", "amount_fmt", "balance_fmt")
    readonly_fields = fields
    can_delete = False
    ordering = ("-created_at",)
    verbose_name_plural = "Ledger"

    def has_add_permission(self, request, obj=None):
        return False

    @admin.display(description="When")
    def when(self, obj):
        return timezone.localtime(obj.created_at).strftime("%-d %b %Y, %-I:%M %p")

    @admin.display(description="Type")
    def kind_pill(self, obj):
        return _kind(obj)

    @admin.display(description="Ride")
    def ride_link(self, obj):
        return _ride_link(obj)

    @admin.display(description="Amount")
    def amount_fmt(self, obj):
        return signed_money(obj.amount)

    @admin.display(description="Balance after")
    def balance_fmt(self, obj):
        return money(obj.balance_after)


@admin.register(Wallet)
class WalletAdmin(admin.ModelAdmin):
    list_display = ("owner", "role", "balance_fmt", "n_txns", "last_activity")
    ordering = ("-balance", "user__first_name")
    list_display_links = ("owner",)
    list_filter = ("user__role",)
    search_fields = ("user__phone", "user__first_name", "user__last_name")
    list_select_related = ("user",)
    fields = ("owner", "balance_fmt")
    readonly_fields = ("owner", "balance_fmt")
    inlines = [TransactionInline]

    def get_queryset(self, request):
        return super().get_queryset(request).annotate(txn_count=Count("transactions"), last_txn=Max("transactions__created_at"))

    def has_add_permission(self, request):
        return False

    @admin.display(description="Owner", ordering="user__first_name")
    def owner(self, obj):
        return person(obj.user)

    @admin.display(description="Role", ordering="user__role")
    def role(self, obj):
        return pill(obj.user.role, obj.user.get_role_display())

    @admin.display(description="Balance", ordering="balance")
    def balance_fmt(self, obj):
        return money(obj.balance)

    @admin.display(description="Transactions", ordering="txn_count")
    def n_txns(self, obj):
        return obj.txn_count

    @admin.display(description="Last activity", ordering="last_txn")
    def last_activity(self, obj):
        return timezone.localtime(obj.last_txn).strftime("%-d %b %Y, %-I:%M %p") if obj.last_txn else "–"


@admin.register(Transaction)
class TransactionAdmin(admin.ModelAdmin):
    """The full money ledger across all wallets. View-only so history can't be rewritten."""
    list_display = ("created_at", "owner", "kind_pill", "description", "ride_link", "amount_fmt", "balance_fmt")
    list_filter = ("kind", "wallet__user__role")
    search_fields = ("description", "wallet__user__phone", "wallet__user__first_name", "wallet__user__last_name")
    list_select_related = ("wallet__user",)
    date_hierarchy = "created_at"
    list_per_page = 50

    def has_add_permission(self, request):
        return False

    def has_change_permission(self, request, obj=None):
        return False

    def has_delete_permission(self, request, obj=None):
        return False

    @admin.display(description="Owner", ordering="wallet__user__first_name")
    def owner(self, obj):
        return person(obj.wallet.user)

    @admin.display(description="Type", ordering="kind")
    def kind_pill(self, obj):
        return _kind(obj)

    @admin.display(description="Ride")
    def ride_link(self, obj):
        return _ride_link(obj)

    @admin.display(description="Amount", ordering="amount")
    def amount_fmt(self, obj):
        return signed_money(obj.amount)

    @admin.display(description="Balance after")
    def balance_fmt(self, obj):
        return money(obj.balance_after)
