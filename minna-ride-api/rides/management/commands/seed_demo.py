"""
python manage.py seed_demo

Loads Minna places, vehicle types, pricing, dummy drivers (online, scattered
around town), a demo rider with ride history and wallet money, and an admin
login. Safe to run more than once.
"""
import random
from datetime import timedelta
from decimal import Decimal

from django.core.management.base import BaseCommand
from django.utils import timezone

from accounts.models import DriverProfile, User
from rides.models import Place, PricingSettings, Ride, VehicleType
from rides.pricing import fare_for, road_distance_km, trip_minutes
from support.models import SafetyAlert, SupportTicket
from wallet.models import Transaction, Wallet

# Approximate coordinates for well-known Minna areas.
PLACES = [
    ("Minna City Centre", "Central Minna", 9.6139, 6.5569),
    ("Tunga", "Tunga", 9.6010, 6.5390),
    ("Bosso", "Bosso", 9.6530, 6.5190),
    ("Maitumbi", "Maitumbi", 9.6400, 6.5680),
    ("Kpakungu", "Kpakungu", 9.5890, 6.5330),
    ("Chanchaga", "Chanchaga", 9.5660, 6.5560),
    ("Dutsen Kura", "Dutsen Kura", 9.6420, 6.5460),
    ("F-Layout", "F-Layout", 9.6060, 6.5480),
    ("Mobil Roundabout", "Central Minna", 9.6160, 6.5520),
    ("Minna Central Market", "Central Minna", 9.6175, 6.5600),
    ("FUT Minna (Bosso Campus)", "Bosso", 9.6540, 6.5235),
    ("FUT Minna (Gidan Kwano)", "Gidan Kwano", 9.5330, 6.4570),
    ("IBB University Hospital", "Minna", 9.6250, 6.5380),
    ("Shiroro Hotel", "Central Minna", 9.6120, 6.5440),
    ("Minna Railway Station", "Central Minna", 9.6205, 6.5545),
    ("Barkin Sale", "Barkin Sale", 9.6290, 6.5180),
    ("Sauka Kahuta", "Sauka Kahuta", 9.6080, 6.5680),
    ("Minna Airport", "Maikunkele", 9.6520, 6.4620),
]

VEHICLES = [
    # code, name, description, category, seats, class multiplier, avg speed, order
    ("keke", "Keke", "Affordable tricycle rides", "keke", 3, "1.00", 25, 1),
    ("mini", "Mini Car", "Compact car for quick trips", "car", 4, "1.00", 32, 2),
    ("sedan", "Sedan", "Comfortable everyday rides", "car", 4, "1.20", 35, 3),
    ("suv", "SUV", "Spacious rides for groups", "car", 6, "1.60", 35, 4),
]

DRIVERS = [
    ("Musa", "Abubakar", "keke", "Bajaj RE Keke", "Yellow", "MNA-201-KK", "4.92", 1240, "men/30"),
    ("Ibrahim", "Sani", "keke", "TVS King Deluxe", "Green", "MNA-318-KK", "4.85", 860, "men/16"),
    ("Aisha", "Mohammed", "keke", "Bajaj RE Keke", "Yellow", "MNA-442-KK", "4.97", 1530, "women/36"),
    ("Yusuf", "Danladi", "keke", "Piaggio Ape", "Blue", "MNA-509-KK", "4.78", 410, "men/53"),
    ("Emeka", "Okafor", "mini", "Toyota Yaris", "Silver", "MKW-123-NG", "4.88", 720, "men/54"),
    ("Fatima", "Bello", "mini", "Kia Picanto", "Red", "MKW-456-NG", "4.95", 980, "women/62"),
    ("Usman", "Garba", "sedan", "Toyota Corolla 2016", "Black", "LKJ-782-NG", "4.90", 2100, "men/80"),
    ("Grace", "Adeyemi", "sedan", "Honda Accord 2015", "Grey", "ABC-901-NG", "4.83", 650, "women/92"),
    ("Abdullahi", "Kolo", "sedan", "Toyota Camry 2017", "White", "MNA-777-AA", "4.96", 1890, "men/91"),
    ("Hassan", "Idris", "suv", "Toyota Highlander", "Black", "MNA-650-SV", "4.91", 540, "men/83"),
    ("Zainab", "Yakubu", "suv", "Lexus RX 350", "White", "MNA-888-SV", "4.99", 330, "women/16"),
    ("Bala", "Ndagi", "keke", "Bajaj RE Keke", "Yellow", "MNA-233-KK", "4.80", 1010, "men/59"),
]

DEMO_RIDER_PHONE = "+2348012345678"

OTHER_RIDERS = [
    ("Sadiq", "Lawal"), ("Halima", "Jibrin"), ("Tunde", "Bakare"), ("Maryam", "Salihu"),
    ("Chidi", "Eze"), ("Hauwa", "Musa"), ("Kabiru", "Ahmed"), ("Blessing", "Okon"),
]


class Command(BaseCommand):
    help = "Load demo data for Minna Ride"

    def handle(self, *args, **opts):
        random.seed(7)
        pricing = PricingSettings.current()
        pricing.base_fare, pricing.keke_per_km, pricing.car_per_km = Decimal(500), Decimal(250), Decimal(350)
        pricing.save()

        for name, area, lat, lng in PLACES:
            Place.objects.update_or_create(name=name, defaults={"area": area, "lat": lat, "lng": lng})

        vtypes = {}
        for code, name, desc, cat, seats, mult, speed, order in VEHICLES:
            vtypes[code], _ = VehicleType.objects.update_or_create(code=code, defaults={
                "name": name, "description": desc, "category": cat, "seats": seats,
                "class_multiplier": Decimal(mult), "avg_speed_kmh": speed, "sort_order": order,
            })

        centre_lat, centre_lng = 9.6139, 6.5569
        drivers = []
        for i, (first, last, code, model, color, plate, rating, trips, photo) in enumerate(DRIVERS, start=1):
            phone = f"+23480900000{i:02d}"
            user, _ = User.objects.update_or_create(phone=phone, defaults={
                "username": phone, "first_name": first, "last_name": last, "role": User.ROLE_DRIVER,
                "photo_url": f"https://randomuser.me/api/portraits/{photo}.jpg",
            })
            driver, _ = DriverProfile.objects.update_or_create(user=user, defaults={
                "vehicle_type": vtypes[code], "car_model": model, "car_color": color, "plate_number": plate,
                "rating": Decimal(rating), "total_trips": trips, "is_online": True, "is_demo": True,
                "lat": centre_lat + random.uniform(-0.025, 0.025),
                "lng": centre_lng + random.uniform(-0.025, 0.025),
            })
            Wallet.for_user(user)
            drivers.append(driver)

        rider, _ = User.objects.update_or_create(phone=DEMO_RIDER_PHONE, defaults={
            "username": DEMO_RIDER_PHONE, "first_name": "Amina", "last_name": "Usman",
            "email": "amina@example.com", "role": User.ROLE_RIDER,
        })
        wallet = Wallet.for_user(rider)
        if not wallet.transactions.exists():
            wallet.credit(10000, Transaction.KIND_TOPUP, "Wallet top up (Card)")

        if not rider.rides.exists():
            places = list(Place.objects.all())
            now = timezone.now()
            for n in range(8):
                a, b = random.sample(places, 2)
                vt = random.choice(list(vtypes.values()))
                driver = random.choice([d for d in drivers if d.vehicle_type_id == vt.pk])
                km = road_distance_km(a.lat, a.lng, b.lat, b.lng)
                fare = fare_for(pricing, vt, km)
                when = now - timedelta(days=n * 2 + 1, hours=random.randint(1, 9))
                Ride.objects.create(
                    rider=rider, driver=driver, vehicle_type=vt, status=Ride.STATUS_COMPLETED,
                    pickup_name=a.name, pickup_lat=a.lat, pickup_lng=a.lng,
                    dropoff_name=b.name, dropoff_lat=b.lat, dropoff_lng=b.lng,
                    distance_km=km, duration_min=trip_minutes(km, vt.avg_speed_kmh),
                    estimated_fare=fare, final_fare=fare, tip=random.choice([0, 0, 100, 200]),
                    payment_method=random.choice(["cash", "transfer", "card"]), is_paid=True,
                    rating=random.choice([4, 5, 5]), rider_rating=random.choice([4, 5, 5, 5]),
                    accepted_at=when, started_at=when, completed_at=when,
                )
            # auto_now_add ignores the value passed in, so backdate afterwards.
            for ride in rider.rides.all():
                Ride.objects.filter(pk=ride.pk).update(created_at=ride.completed_at)

        self._seed_city_activity(drivers, vtypes, pricing)
        self._seed_support()

        if not User.objects.filter(username="admin").exists():
            User.objects.create_superuser("admin", "admin@minnaride.local", "admin12345")
            self.stdout.write(self.style.WARNING("Created admin login admin / admin12345 – change it."))

        if opts["verbosity"] > 0:
            self.stdout.write(self.style.SUCCESS(
                f"Seeded {Place.objects.count()} places, {len(drivers)} online demo drivers, "
                f"demo rider {DEMO_RIDER_PHONE} (OTP 123456)."
            ))

    def _seed_city_activity(self, drivers, vtypes, pricing):
        """Two weeks of completed rides from several riders, so the admin dashboard has data."""
        if Ride.objects.filter(rider__phone__startswith="+23481100000").exists():
            return
        riders = []
        for i, (first, last) in enumerate(OTHER_RIDERS, start=1):
            phone = f"+23481100000{i:02d}"
            u, _ = User.objects.update_or_create(phone=phone, defaults={
                "username": phone, "first_name": first, "last_name": last, "role": User.ROLE_RIDER,
            })
            Wallet.for_user(u)
            riders.append(u)
        places = list(Place.objects.all())
        weights = {"keke": 5, "mini": 3, "sedan": 2, "suv": 1}
        codes = [c for c, w in weights.items() for _ in range(w)]
        now = timezone.now()
        for day in range(13, -1, -1):
            # Busier towards the weekend and growing over the fortnight.
            per_day = 4 + (13 - day) // 3 + random.randint(0, 3)
            for _ in range(per_day):
                a, b = random.sample(places, 2)
                vt = vtypes[random.choice(codes)]
                driver = random.choice([d for d in drivers if d.vehicle_type_id == vt.pk])
                km = road_distance_km(a.lat, a.lng, b.lat, b.lng)
                fare = fare_for(pricing, vt, km)
                when = now - timedelta(days=day, hours=random.randint(0, 10), minutes=random.randint(0, 59))
                if when > now:
                    when = now - timedelta(minutes=random.randint(5, 120))
                cancelled = random.random() < 0.08
                ride = Ride.objects.create(
                    rider=random.choice(riders), driver=None if cancelled else driver, vehicle_type=vt,
                    status=Ride.STATUS_CANCELLED if cancelled else Ride.STATUS_COMPLETED,
                    pickup_name=a.name, pickup_lat=a.lat, pickup_lng=a.lng,
                    dropoff_name=b.name, dropoff_lat=b.lat, dropoff_lng=b.lng,
                    distance_km=km, duration_min=trip_minutes(km, vt.avg_speed_kmh),
                    estimated_fare=fare, final_fare=None if cancelled else fare,
                    tip=0 if cancelled else random.choice([0, 0, 0, 100, 200, 500]),
                    payment_method=random.choice(["cash", "cash", "transfer", "card", "wallet"]),
                    is_paid=not cancelled, rating=None if cancelled else random.choice([4, 5, 5, 5]),
                    rider_rating=None if cancelled else random.choice([4, 5, 5, 5, 3]),
                    accepted_at=None if cancelled else when, started_at=None if cancelled else when,
                    completed_at=None if cancelled else when,
                )
                Ride.objects.filter(pk=ride.pk).update(created_at=when)

    def _seed_support(self):
        """A few help requests and a past SOS, so the admin's Safety & help pages have something to show."""
        # Older demo databases predate rider ratings: give their finished rides one.
        for ride in Ride.objects.filter(status=Ride.STATUS_COMPLETED, rider_rating__isnull=True, driver__is_demo=True):
            Ride.objects.filter(pk=ride.pk).update(rider_rating=random.choice([4, 5, 5, 5]))
        if SupportTicket.objects.exists():
            return
        rider = User.objects.filter(phone=DEMO_RIDER_PHONE).first()
        others = list(User.objects.filter(phone__startswith="+2348110000"))
        if not rider or not others:
            return
        ride = rider.rides.filter(status=Ride.STATUS_COMPLETED).first()
        SupportTicket.objects.create(
            user=rider, ride=ride, category="lost_item",
            message="I left a black umbrella in the back seat after my trip. Can the driver keep it for me?",
            status=SupportTicket.STATUS_RESOLVED,
            reply="We reached your driver and they have the umbrella. They'll call you to arrange a drop-off.",
        )
        SupportTicket.objects.create(
            user=others[0], ride=others[0].rides.filter(status=Ride.STATUS_COMPLETED).first(), category="payment",
            message="I paid by transfer but the app still showed the ride as unpaid for a while.",
        )
        SupportTicket.objects.create(
            user=others[1 % len(others)], category="account",
            message="How do I change the phone number on my account? I have a new SIM.",
        )
        alert = SafetyAlert.objects.create(user=others[2 % len(others)], lat=9.6139, lng=6.5569, resolved=True,
                                           resolved_at=timezone.now(), notes="Rider pressed SOS by mistake; confirmed safe by phone.")
        SafetyAlert.objects.filter(pk=alert.pk).update(created_at=timezone.now() - timedelta(days=2))
