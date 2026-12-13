import logging
import re
import secrets
from datetime import timedelta

from django.conf import settings
from django.utils import timezone
from rest_framework import status
from rest_framework.authtoken.models import Token
from rest_framework.decorators import api_view, permission_classes, throttle_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.throttling import AnonRateThrottle

from wallet.models import Wallet

from .models import PhoneOTP, User
from .serializers import FirebaseLoginSerializer, OTPRequestSerializer, OTPVerifySerializer, UserSerializer

log = logging.getLogger(__name__)
OTP_TTL = timedelta(minutes=10)
OTP_MAX_ATTEMPTS = 5          # wrong guesses before a code stops working
OTP_MAX_SENDS = 5             # codes one number can request...
OTP_SEND_WINDOW = timedelta(minutes=15)  # ...in this window (stops SMS flooding)


class OTPThrottle(AnonRateThrottle):
    rate = "30/hour"


def normalize_phone(raw):
    """Accept 0803..., 803..., 234803... or +234803... and return +234803..."""
    digits = re.sub(r"\D", "", raw or "")
    if digits.startswith("234"):
        digits = digits[3:]
    digits = digits.lstrip("0")
    if len(digits) != 10:
        return None
    return "+234" + digits


def _login_response(user, created):
    token, _ = Token.objects.get_or_create(user=user)
    Wallet.for_user(user)
    return Response(
        {"token": token.key, "user": UserSerializer(user).data, "is_new": created},
        status=status.HTTP_201_CREATED if created else status.HTTP_200_OK,
    )


def _get_or_create_user(phone, name="", email=""):
    user, created = User.objects.get_or_create(phone=phone, defaults={"username": phone})
    changed = False
    if name:
        first, _, last = name.strip().partition(" ")
        user.first_name, user.last_name = first, last
        changed = True
    if email:
        user.email = email
        changed = True
    if changed:
        user.save()
    return user, created


@api_view(["POST"])
@permission_classes([AllowAny])
@throttle_classes([OTPThrottle])
def request_otp(request):
    s = OTPRequestSerializer(data=request.data)
    s.is_valid(raise_exception=True)
    phone = normalize_phone(s.validated_data["phone"])
    if not phone:
        return Response({"detail": "Enter a valid Nigerian phone number."}, status=400)

    recent = PhoneOTP.objects.filter(phone=phone, created_at__gte=timezone.now() - OTP_SEND_WINDOW).count()
    if recent >= OTP_MAX_SENDS:
        return Response({"detail": "Too many codes requested. Please wait a few minutes and try again."}, status=429)

    code = settings.DEMO_OTP_CODE if settings.DEMO_OTP_ENABLED else f"{secrets.randbelow(10**6):06d}"
    # Only the newest code works: retire any earlier ones for this number.
    PhoneOTP.objects.filter(phone=phone, used=False).update(used=True)
    PhoneOTP.objects.create(phone=phone, code=code)
    # No SMS provider is configured: the code goes to the server log. Swap
    # this for Termii / Twilio / Firebase when going live.
    if settings.DEMO_OTP_ENABLED:
        log.warning("Demo OTP for %s is %s", phone, code)
    else:
        log.info("OTP issued for %s", phone)
    body = {"phone": phone, "detail": "OTP sent"}
    if settings.DEMO_OTP_ENABLED:
        body["demo_code"] = code
    return Response(body)


@api_view(["POST"])
@permission_classes([AllowAny])
@throttle_classes([OTPThrottle])
def verify_otp(request):
    s = OTPVerifySerializer(data=request.data)
    s.is_valid(raise_exception=True)
    phone = normalize_phone(s.validated_data["phone"])
    if not phone:
        return Response({"detail": "Enter a valid Nigerian phone number."}, status=400)

    otp = PhoneOTP.objects.filter(phone=phone, used=False, created_at__gte=timezone.now() - OTP_TTL).first()
    if otp is None:
        return Response({"detail": "Wrong or expired code."}, status=400)
    if not secrets.compare_digest(otp.code, s.validated_data["code"].strip()):
        otp.attempts += 1
        otp.used = otp.attempts >= OTP_MAX_ATTEMPTS
        otp.save(update_fields=["attempts", "used"])
        if otp.used:
            return Response({"detail": "Too many wrong tries. Request a new code."}, status=400)
        left = OTP_MAX_ATTEMPTS - otp.attempts
        return Response({"detail": f"Wrong code. {left} {'try' if left == 1 else 'tries'} left."}, status=400)
    otp.used = True
    otp.save(update_fields=["used"])

    user, created = _get_or_create_user(phone, s.validated_data.get("name", ""), s.validated_data.get("email", ""))
    return _login_response(user, created)


@api_view(["POST"])
@permission_classes([AllowAny])
def firebase_login(request):
    """Exchange a Firebase phone-auth ID token for a Minna Ride API token."""
    s = FirebaseLoginSerializer(data=request.data)
    s.is_valid(raise_exception=True)
    if not settings.FIREBASE_CREDENTIALS:
        return Response({"detail": "Firebase login is not configured on this server."}, status=501)
    try:
        import firebase_admin
        from firebase_admin import auth, credentials
    except ImportError:
        return Response({"detail": "Install firebase-admin to enable Firebase login."}, status=501)

    if not firebase_admin._apps:
        firebase_admin.initialize_app(credentials.Certificate(settings.FIREBASE_CREDENTIALS))
    try:
        decoded = auth.verify_id_token(s.validated_data["id_token"])
    except Exception:  # firebase raises several error types; all mean "not valid"
        return Response({"detail": "Invalid Firebase token."}, status=401)

    phone = normalize_phone(decoded.get("phone_number", ""))
    if not phone:
        return Response({"detail": "Firebase account has no phone number."}, status=400)
    user, created = _get_or_create_user(phone, s.validated_data.get("name", ""), s.validated_data.get("email", ""))
    return _login_response(user, created)


@api_view(["GET", "PATCH"])
def me(request):
    if request.method == "PATCH":
        s = UserSerializer(request.user, data=request.data, partial=True)
        s.is_valid(raise_exception=True)
        s.save()
    return Response(UserSerializer(request.user).data)
