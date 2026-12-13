from django.shortcuts import get_object_or_404
from rest_framework import status
from rest_framework.decorators import api_view
from rest_framework.response import Response

from rides.models import Ride

from .models import MAX_CONTACTS, EmergencyContact, SafetyAlert, SupportTicket
from .serializers import EmergencyContactSerializer, SafetyAlertSerializer, SosSerializer, SupportTicketSerializer


@api_view(["GET", "POST"])
def contacts(request):
    qs = request.user.emergency_contacts.all()
    if request.method == "POST":
        if qs.count() >= MAX_CONTACTS:
            return Response({"detail": f"You can save up to {MAX_CONTACTS} emergency contacts."}, status=400)
        s = EmergencyContactSerializer(data=request.data)
        s.is_valid(raise_exception=True)
        if qs.filter(phone=s.validated_data["phone"]).exists():
            return Response({"detail": "That number is already one of your contacts."}, status=400)
        s.save(user=request.user)
        return Response(s.data, status=status.HTTP_201_CREATED)
    return Response(EmergencyContactSerializer(qs, many=True).data)


@api_view(["DELETE"])
def contact_detail(request, pk):
    get_object_or_404(EmergencyContact, pk=pk, user=request.user).delete()
    return Response(status=status.HTTP_204_NO_CONTENT)


@api_view(["POST"])
def sos(request):
    """Record an SOS so staff see it at once in the admin. Returns the contacts to text."""
    s = SosSerializer(data=request.data)
    s.is_valid(raise_exception=True)
    ride = None
    ride_id = s.validated_data.get("ride_id")
    if ride_id:
        driver = getattr(request.user, "driver", None)
        ride = Ride.objects.filter(pk=ride_id).first()
        if ride and ride.rider_id != request.user.pk and not (driver and ride.driver_id == driver.pk):
            ride = None
    alert = SafetyAlert.objects.create(
        user=request.user, ride=ride, lat=s.validated_data.get("lat"), lng=s.validated_data.get("lng"))
    return Response({
        "alert": SafetyAlertSerializer(alert).data,
        "contacts": EmergencyContactSerializer(request.user.emergency_contacts.all(), many=True).data,
    }, status=status.HTTP_201_CREATED)


@api_view(["GET", "POST"])
def tickets(request):
    if request.method == "POST":
        s = SupportTicketSerializer(data=request.data, context={"request": request})
        s.is_valid(raise_exception=True)
        s.save(user=request.user)
        return Response(s.data, status=status.HTTP_201_CREATED)
    qs = SupportTicket.objects.filter(user=request.user).select_related("ride")[:50]
    return Response(SupportTicketSerializer(qs, many=True).data)
