from rest_framework import serializers

from .models import DriverProfile, User


class UserSerializer(serializers.ModelSerializer):
    name = serializers.CharField(source="display_name", read_only=True)
    is_driver = serializers.SerializerMethodField()

    class Meta:
        model = User
        fields = ["id", "phone", "name", "first_name", "last_name", "email", "role", "photo_url", "is_driver"]
        read_only_fields = ["id", "phone", "role", "is_driver"]

    def get_is_driver(self, obj):
        return hasattr(obj, "driver")


class DriverSerializer(serializers.ModelSerializer):
    name = serializers.CharField(source="user.display_name", read_only=True)
    phone = serializers.CharField(source="user.phone", read_only=True)
    photo_url = serializers.CharField(source="user.photo_url", read_only=True)
    vehicle_type = serializers.CharField(source="vehicle_type.code", read_only=True)
    vehicle_name = serializers.CharField(source="vehicle_type.name", read_only=True)

    class Meta:
        model = DriverProfile
        fields = [
            "id", "name", "phone", "photo_url", "vehicle_type", "vehicle_name", "car_model", "car_color",
            "plate_number", "rating", "total_trips", "is_online", "is_demo", "lat", "lng",
        ]


class OTPRequestSerializer(serializers.Serializer):
    phone = serializers.CharField(max_length=20)


class OTPVerifySerializer(serializers.Serializer):
    phone = serializers.CharField(max_length=20)
    code = serializers.CharField(max_length=6)
    name = serializers.CharField(max_length=120, required=False, allow_blank=True)
    email = serializers.EmailField(required=False, allow_blank=True)


class FirebaseLoginSerializer(serializers.Serializer):
    id_token = serializers.CharField()
    name = serializers.CharField(max_length=120, required=False, allow_blank=True)
    email = serializers.EmailField(required=False, allow_blank=True)
