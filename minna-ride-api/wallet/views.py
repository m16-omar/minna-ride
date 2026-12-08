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
    s = TopUpSerializer(data=request.data)
    s.is_valid(raise_exception=True)
    wallet = Wallet.for_user(request.user)
    label = "Card" if s.validated_data["method"] == "card" else "Bank transfer"
    wallet.credit(s.validated_data["amount"], Transaction.KIND_TOPUP, f"Wallet top up ({label})")
    return Response(WalletSerializer(wallet).data)
