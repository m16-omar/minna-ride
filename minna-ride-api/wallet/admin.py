from django.contrib import admin

from .models import Transaction, Wallet


class TransactionInline(admin.TabularInline):
    model = Transaction
    extra = 0
    readonly_fields = ("amount", "balance_after", "kind", "description", "ride", "created_at")
    can_delete = False


@admin.register(Wallet)
class WalletAdmin(admin.ModelAdmin):
    list_display = ("user", "balance")
    search_fields = ("user__phone", "user__first_name")
    readonly_fields = ("balance",)
    inlines = [TransactionInline]


@admin.register(Transaction)
class TransactionAdmin(admin.ModelAdmin):
    list_display = ("wallet", "kind", "amount", "balance_after", "description", "created_at")
    list_filter = ("kind",)
