from django.conf import settings
from rest_framework.decorators import api_view
from rest_framework.response import Response

from .models import Transaction, Wallet
from .serializers import TopUpSerializer, WalletSerializer


@api_view(["GET"])
def wallet_detail(request):
    return Response(WalletSerializer(Wallet.for_user(request.user)).data)


@api_view(["POST"])
def top_up(request):
    # Demo: credits immediately. In production, credit only from a verified
    # Paystack / Flutterwave webhook, never from the client's word.
    if not settings.DEMO_PAYMENTS_ENABLED:
        return Response({"detail": "Wallet top-ups aren't available yet."}, status=503)
    s = TopUpSerializer(data=request.data)
    s.is_valid(raise_exception=True)
    wallet = Wallet.for_user(request.user)
    label = "Card" if s.validated_data["method"] == "card" else "Bank transfer"
    wallet.credit(s.validated_data["amount"], Transaction.KIND_TOPUP, f"Wallet top up ({label})")
    return Response(WalletSerializer(wallet).data)
