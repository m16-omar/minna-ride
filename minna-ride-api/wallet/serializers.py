from rest_framework import serializers

from .models import Transaction, Wallet


class TransactionSerializer(serializers.ModelSerializer):
    kind_label = serializers.CharField(source="get_kind_display", read_only=True)

    class Meta:
        model = Transaction
        fields = ["id", "amount", "balance_after", "kind", "kind_label", "description", "ride", "created_at"]


class WalletSerializer(serializers.ModelSerializer):
    transactions = serializers.SerializerMethodField()

    class Meta:
        model = Wallet
        fields = ["balance", "transactions"]

    def get_transactions(self, obj):
        return TransactionSerializer(obj.transactions.all()[:50], many=True).data


class TopUpSerializer(serializers.Serializer):
    amount = serializers.DecimalField(max_digits=10, decimal_places=2, min_value=100, max_value=500000)
    method = serializers.ChoiceField(choices=["card", "transfer"], default="card")
