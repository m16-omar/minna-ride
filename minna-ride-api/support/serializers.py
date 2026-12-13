from rest_framework import serializers

from accounts.views import normalize_phone

from .models import EmergencyContact, SafetyAlert, SupportTicket


class EmergencyContactSerializer(serializers.ModelSerializer):
    class Meta:
        model = EmergencyContact
        fields = ["id", "name", "phone"]

    def validate_name(self, value):
        value = value.strip()
        if len(value) < 2:
            raise serializers.ValidationError("Enter the contact's name.")
        return value

    def validate_phone(self, value):
        phone = normalize_phone(value)
        if not phone:
            raise serializers.ValidationError("Enter a valid Nigerian phone number.")
        return phone


class SosSerializer(serializers.Serializer):
    ride_id = serializers.IntegerField(required=False, allow_null=True)
    lat = serializers.FloatField(required=False, allow_null=True)
    lng = serializers.FloatField(required=False, allow_null=True)


class SafetyAlertSerializer(serializers.ModelSerializer):
    class Meta:
        model = SafetyAlert
        fields = ["id", "ride", "lat", "lng", "created_at", "resolved"]


class SupportTicketSerializer(serializers.ModelSerializer):
    category_label = serializers.CharField(source="get_category_display", read_only=True)
    ride_summary = serializers.SerializerMethodField()

    class Meta:
        model = SupportTicket
        fields = ["id", "ride", "ride_summary", "category", "category_label", "message", "status", "reply",
                  "created_at", "updated_at"]
        read_only_fields = ["status", "reply", "created_at", "updated_at"]

    def get_ride_summary(self, obj):
        r = obj.ride
        return f"#{r.pk} {r.pickup_name} → {r.dropoff_name}" if r else ""

    def validate_message(self, value):
        value = value.strip()
        if len(value) < 10:
            raise serializers.ValidationError("Please describe the problem in a sentence or two.")
        return value

    def validate_ride(self, ride):
        user = self.context["request"].user
        driver = getattr(user, "driver", None)
        if ride and ride.rider_id != user.pk and not (driver and ride.driver_id == driver.pk):
            raise serializers.ValidationError("That ride isn't one of yours.")
        return ride
