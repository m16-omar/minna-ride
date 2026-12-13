"""
Fare and distance maths. The Flutter app ships an identical copy
(lib/services/pricing.dart) so it can quote fares offline; keep them in step.
"""
import math
from decimal import ROUND_CEILING, Decimal

# Straight-line distance understates real road distance; 1.3 is a common
# city-street correction and keeps quotes close to what drivers actually drive.
ROAD_FACTOR = 1.3
MIN_DISTANCE_KM = 0.5

# Minna Ride operates in and around Minna; trips must start and end within this radius.
MINNA_CENTRE = (9.6139, 6.5569)
SERVICE_RADIUS_KM = 40


def haversine_km(lat1, lng1, lat2, lng2):
    r = 6371.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = math.radians(lat2 - lat1)
    dl = math.radians(lng2 - lng1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(a))


def road_distance_km(lat1, lng1, lat2, lng2):
    km = haversine_km(lat1, lng1, lat2, lng2) * ROAD_FACTOR
    return round(max(km, MIN_DISTANCE_KM), 1)


def trip_minutes(distance_km, avg_speed_kmh):
    return max(3, int(round(float(distance_km) / avg_speed_kmh * 60)) + 2)


def round_up_to_50(amount):
    return (Decimal(amount) / 50).to_integral_value(rounding=ROUND_CEILING) * 50


def fare_for(pricing, vehicle_type, distance_km):
    """(base fare + per-km rate x km) x comfort class x surge, rounded up to ₦50."""
    per_km = pricing.keke_per_km if vehicle_type.category == "keke" else pricing.car_per_km
    surge = pricing.active_surge
    raw = (pricing.base_fare + per_km * Decimal(str(distance_km))) * vehicle_type.class_multiplier * surge
    floor = pricing.minimum_fare * surge
    return round_up_to_50(max(raw, floor))


def in_service_area(lat, lng):
    return haversine_km(lat, lng, *MINNA_CENTRE) <= SERVICE_RADIUS_KM
