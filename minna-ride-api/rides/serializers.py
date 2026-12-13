from rest_framework import serializers

from accounts.serializers import DriverSerializer

from .models import Place, PricingSettings, Ride, VehicleType


class PlaceSerializer(serializers.ModelSerializer):
    class Meta:
        model = Place
        fields = ["id", "name", "area", "lat", "lng", "is_popular"]


class VehicleTypeSerializer(serializers.ModelSerializer):
    class Meta:
        model = VehicleType
        fields = ["code", "name", "description", "category", "seats", "class_multiplier", "avg_speed_kmh"]


class PricingSerializer(serializers.ModelSerializer):
    active_surge = serializers.DecimalField(max_digits=4, decimal_places=2, read_only=True)

    class Meta:
        model = PricingSettings
        fields = [
            "base_fare", "keke_per_km", "car_per_km", "minimum_fare",
            "surge_enabled", "surge_multiplier", "active_surge", "driver_commission_percent",
        ]


class LocationSerializer(serializers.Serializer):
    name = serializers.CharField(max_length=120)
    lat = serializers.FloatField(min_value=-90, max_value=90)
    lng = serializers.FloatField(min_value=-180, max_value=180)


class EstimateSerializer(serializers.Serializer):
    pickup = LocationSerializer()
    dropoff = LocationSerializer()


class RideRequestSerializer(serializers.Serializer):
    pickup = LocationSerializer()
    dropoff = LocationSerializer()
    vehicle_type = serializers.SlugRelatedField(slug_field="code", queryset=VehicleType.objects.filter(is_active=True))
    payment_method = serializers.ChoiceField(choices=Ride.PAYMENT_CHOICES, default=Ride.PAY_CASH)


class RideSerializer(serializers.ModelSerializer):
    driver = DriverSerializer(read_only=True)
    vehicle_type = serializers.CharField(source="vehicle_type.code", read_only=True)
    vehicle_name = serializers.CharField(source="vehicle_type.name", read_only=True)
    rider_name = serializers.CharField(source="rider.display_name", read_only=True)
    rider_phone = serializers.CharField(source="rider.phone", read_only=True)
    status_label = serializers.CharField(source="get_status_display", read_only=True)
    total_paid = serializers.DecimalField(max_digits=10, decimal_places=2, read_only=True)

    class Meta:
        model = Ride
        fields = [
            "id", "status", "status_label", "vehicle_type", "vehicle_name", "driver", "rider_name", "rider_phone",
            "pickup_name", "pickup_lat", "pickup_lng", "dropoff_name", "dropoff_lat", "dropoff_lng",
            "distance_km", "duration_min", "surge_multiplier", "estimated_fare", "final_fare", "tip", "total_paid",
            "payment_method", "is_paid", "rating", "rating_comment", "rider_rating",
            "created_at", "accepted_at", "started_at", "completed_at",
        ]


class StatusUpdateSerializer(serializers.Serializer):
    status = serializers.ChoiceField(choices=[
        Ride.STATUS_ARRIVED, Ride.STATUS_IN_PROGRESS, Ride.STATUS_COMPLETED,
    ])


class PaySerializer(serializers.Serializer):
    payment_method = serializers.ChoiceField(choices=Ride.PAYMENT_CHOICES, required=False)
    tip = serializers.DecimalField(max_digits=10, decimal_places=2, min_value=0, default=0)


class RateSerializer(serializers.Serializer):
    stars = serializers.IntegerField(min_value=1, max_value=5)
    comment = serializers.CharField(max_length=255, required=False, allow_blank=True)


class DriverStatusSerializer(serializers.Serializer):
    online = serializers.BooleanField()
    lat = serializers.FloatField(required=False)
    lng = serializers.FloatField(required=False)
