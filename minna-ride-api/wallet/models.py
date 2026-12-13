from decimal import Decimal

from django.conf import settings
from django.db import models, transaction


class Wallet(models.Model):
    user = models.OneToOneField(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="wallet")
    balance = models.DecimalField(max_digits=12, decimal_places=2, default=Decimal("0"))

    def __str__(self):
        return f"{self.user} – ₦{self.balance}"

    @classmethod
    def for_user(cls, user):
        wallet, _ = cls.objects.get_or_create(user=user)
        return wallet

    def credit(self, amount, kind, description, ride=None):
        return self._apply(Decimal(amount), kind, description, ride)

    def debit(self, amount, kind, description, ride=None, allow_negative=False):
        """allow_negative is for money owed to Minna Ride (a driver's commission on a cash trip)."""
        return self._apply(-Decimal(amount), kind, description, ride, allow_negative)

    def _apply(self, signed_amount, kind, description, ride, allow_negative=False):
        with transaction.atomic():
            locked = Wallet.objects.select_for_update().get(pk=self.pk)
            if locked.balance + signed_amount < 0 and not allow_negative:
                raise ValueError("Insufficient wallet balance")
            locked.balance += signed_amount
            locked.save(update_fields=["balance"])
            self.balance = locked.balance
            return Transaction.objects.create(
                wallet=locked, amount=signed_amount, kind=kind, description=description, ride=ride,
                balance_after=locked.balance,
            )


class Transaction(models.Model):
    KIND_TOPUP = "topup"
    KIND_RIDE = "ride"
    KIND_TIP = "tip"
    KIND_EARNING = "earning"
    KIND_REFUND = "refund"
    KIND_COMMISSION = "commission"
    KIND_CHOICES = [
        (KIND_TOPUP, "Top up"), (KIND_RIDE, "Ride payment"), (KIND_TIP, "Tip"),
        (KIND_EARNING, "Driver earning"), (KIND_REFUND, "Refund"), (KIND_COMMISSION, "Commission owed"),
    ]

    wallet = models.ForeignKey(Wallet, on_delete=models.CASCADE, related_name="transactions")
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    balance_after = models.DecimalField(max_digits=12, decimal_places=2)
    kind = models.CharField(max_length=10, choices=KIND_CHOICES)
    description = models.CharField(max_length=160)
    ride = models.ForeignKey("rides.Ride", on_delete=models.SET_NULL, null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-created_at"]
