from decimal import Decimal

from django.core.cache import cache
from django.core.management import call_command
from django.test import TestCase, override_settings
from rest_framework.test import APIClient

from accounts.models import User
from rides.models import PricingSettings, Ride, VehicleType
from rides.pricing import fare_for

TUNGA = {"name": "Tunga", "lat": 9.6010, "lng": 6.5390}
BOSSO = {"name": "Bosso", "lat": 9.6530, "lng": 6.5190}


@override_settings(AUTO_MATCH_DELAY_SECONDS=0)
class RideFlowTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        call_command("seed_demo", verbosity=0)

    def setUp(self):
        cache.clear()  # OTP throttle counters live in the cache

    def login(self, phone="08031112222", name="Test Rider"):
        c = APIClient()
        r = c.post("/api/auth/otp/request/", {"phone": phone}, format="json")
        self.assertEqual(r.status_code, 200, r.data)
        r = c.post("/api/auth/otp/verify/", {"phone": phone, "code": r.data["demo_code"], "name": name}, format="json")
        self.assertIn(r.status_code, (200, 201), r.data)
        c.credentials(HTTP_AUTHORIZATION=f"Token {r.data['token']}")
        return c, r.data

    def test_pricing_formula(self):
        p = PricingSettings.current()
        keke = VehicleType.objects.get(code="keke")
        sedan = VehicleType.objects.get(code="sedan")
        # 500 + 250 x 4 = 1500
        self.assertEqual(fare_for(p, keke, 4), Decimal(1500))
        # (500 + 350 x 4) x 1.2 = 2280 -> rounded up to 2300
        self.assertEqual(fare_for(p, sedan, 4), Decimal(2300))
        p.surge_enabled, p.surge_multiplier = True, Decimal("1.5")
        p.save()
        self.assertEqual(fare_for(p, keke, 4), Decimal(2250))

    def test_phone_is_normalized(self):
        _, a = self.login("0803 111 2222")
        _, b = self.login("+2348031112222")
        self.assertEqual(a["user"]["id"], b["user"]["id"])
        self.assertEqual(a["user"]["phone"], "+2348031112222")

    def test_full_rider_flow_with_demo_driver(self):
        c, _ = self.login()
        est = c.post("/api/rides/estimate/", {"pickup": TUNGA, "dropoff": BOSSO}, format="json").data
        self.assertEqual([o["code"] for o in est["options"]], ["keke", "mini", "sedan", "suv"])

        ride = c.post("/api/rides/", {"pickup": TUNGA, "dropoff": BOSSO, "vehicle_type": "sedan",
                                      "payment_method": "wallet"}, format="json")
        self.assertEqual(ride.status_code, 400)  # new user has an empty wallet
        c.post("/api/wallet/topup/", {"amount": 20000}, format="json")

        ride = c.post("/api/rides/", {"pickup": TUNGA, "dropoff": BOSSO, "vehicle_type": "sedan",
                                      "payment_method": "wallet"}, format="json").data
        self.assertEqual(ride["status"], "searching")
        ride = c.get(f"/api/rides/{ride['id']}/").data
        self.assertEqual(ride["status"], "accepted")
        self.assertEqual(ride["driver"]["vehicle_type"], "sedan")

        for s in ("arrived", "in_progress", "completed"):
            r = c.post(f"/api/rides/{ride['id']}/status/", {"status": s}, format="json")
            self.assertEqual(r.status_code, 200, r.data)

        fare = Decimal(ride["estimated_fare"])
        r = c.post(f"/api/rides/{ride['id']}/pay/", {"tip": 200}, format="json")
        self.assertTrue(r.data["is_paid"])
        self.assertEqual(Decimal(c.get("/api/wallet/").data["balance"]), Decimal(20000) - fare - 200)
        r = c.post(f"/api/rides/{ride['id']}/rate/", {"stars": 5}, format="json")
        self.assertEqual(r.data["rating"], 5)
        self.assertEqual(len(c.get("/api/rides/").data), 1)

    def test_real_driver_accepts_and_earns(self):
        rider, _ = self.login()
        driver, _ = self.login("08099998888", "Real Driver")
        driver.post("/api/driver/status/", {"online": True, "lat": 9.60, "lng": 6.54}, format="json")

        ride = rider.post("/api/rides/", {"pickup": TUNGA, "dropoff": BOSSO, "vehicle_type": "keke"},
                          format="json").data
        requests = driver.get("/api/driver/requests/").data
        self.assertIn(ride["id"], [r["id"] for r in requests])
        self.assertEqual(driver.post(f"/api/rides/{ride['id']}/accept/").status_code, 200)

        # The rider cannot drive a trip forward when a real driver has it.
        self.assertEqual(rider.post(f"/api/rides/{ride['id']}/status/", {"status": "arrived"},
                                    format="json").status_code, 403)
        for s in ("arrived", "in_progress", "completed"):
            driver.post(f"/api/rides/{ride['id']}/status/", {"status": s}, format="json")
        rider.post(f"/api/rides/{ride['id']}/pay/", {"tip": 0}, format="json")

        earnings = driver.get("/api/driver/earnings/").data
        self.assertEqual(earnings["today"]["trips"], 1)
        expected = (Decimal(ride["estimated_fare"]) * Decimal("0.85")).quantize(Decimal("0.01"))
        self.assertEqual(Decimal(earnings["wallet_balance"]), expected)

    def test_rider_cannot_see_other_riders_ride(self):
        a, _ = self.login()
        b, _ = self.login("08055554444")
        ride = a.post("/api/rides/", {"pickup": TUNGA, "dropoff": BOSSO, "vehicle_type": "keke"}, format="json").data
        self.assertEqual(b.get(f"/api/rides/{ride['id']}/").status_code, 404)
        self.assertEqual(b.post(f"/api/rides/{ride['id']}/cancel/").status_code, 404)

    def test_home_page(self):
        r = self.client.get("/")
        self.assertEqual(r.status_code, 200)
        self.assertContains(r, "Server is running")
        self.assertContains(r, "Drivers online")

    def test_admin_dashboard_and_surge_toggle(self):
        admin_user = User.objects.get(username="admin")
        self.client.force_login(admin_user)
        r = self.client.get("/admin/")
        self.assertEqual(r.status_code, 200)
        for text in ("Revenue today", "Performance", "Live operations", "Minna live map", "Top drivers",
                     "Surge pricing", "Operations console", "Fares &amp; surge"):
            self.assertContains(r, text)
        self.assertFalse(PricingSettings.current().surge_enabled)
        r = self.client.post("/admin/surge/toggle/")
        self.assertRedirects(r, "/admin/")
        self.assertTrue(PricingSettings.current().surge_enabled)
        # From the sidebar on another page it returns there; off-site "next" is ignored.
        r = self.client.post("/admin/surge/toggle/", {"next": "/admin/rides/ride/"})
        self.assertRedirects(r, "/admin/rides/ride/")
        r = self.client.post("/admin/surge/toggle/", {"next": "https://evil.example/"})
        self.assertRedirects(r, "/admin/")

    def test_admin_live_data_and_shell(self):
        self.assertEqual(self.client.get("/admin/dashboard/live/").status_code, 302)  # staff only
        self.client.force_login(User.objects.get(username="admin"))
        data = self.client.get("/admin/dashboard/live/").json()
        self.assertEqual(set(data), {"drivers", "rides", "by_status", "online", "busy", "updated"})
        self.assertEqual(len(data["by_status"]), 4)
        r = self.client.get("/admin/rides/ride/?status__in=searching,accepted,arrived,in_progress")
        self.assertEqual(r.status_code, 200)
        self.assertContains(r, 'aria-current="page"')
        ride = Ride.objects.first()
        driver = User.objects.filter(role="driver").first().driver
        rider = User.objects.filter(role="rider", is_staff=False).first()
        for page in ("/admin/accounts/driverprofile/", "/admin/accounts/user/?role__exact=rider&is_staff__exact=0",
                     "/admin/wallet/wallet/", "/admin/wallet/transaction/", "/admin/rides/pricingsettings/1/change/",
                     "/admin/rides/vehicletype/", "/admin/rides/place/", "/admin/accounts/phoneotp/",
                     f"/admin/accounts/driverprofile/{driver.pk}/change/", f"/admin/accounts/user/{rider.pk}/change/",
                     "/admin/accounts/user/add/", "/admin/accounts/driverprofile/add/", "/admin/rides/ride/add/"):
            self.assertEqual(self.client.get(page).status_code, 200, page)
        if ride:
            r = self.client.get(f"/admin/rides/ride/{ride.pk}/change/")
            self.assertContains(r, "Driver receives")
        r = self.client.get("/admin/rides/pricingsettings/1/change/")
        self.assertContains(r, "Fare preview")
        # The ledger is view-only, and the fares list jumps to the single fares page.
        self.assertEqual(self.client.get("/admin/wallet/transaction/add/").status_code, 403)
        self.assertRedirects(self.client.get("/admin/rides/pricingsettings/"), "/admin/rides/pricingsettings/1/change/")

    def test_surge_toggle_needs_staff_and_post(self):
        self.assertEqual(self.client.post("/admin/surge/toggle/").status_code, 302)  # to login
        self.assertFalse(PricingSettings.current().surge_enabled)
        self.client.force_login(User.objects.get(username="admin"))
        self.assertEqual(self.client.get("/admin/surge/toggle/").status_code, 405)

    def test_admin_login_page(self):
        r = self.client.get("/admin/login/")
        self.assertContains(r, "Welcome back")
        self.assertContains(r, 'name="csrfmiddlewaretoken"')

    def test_seed_is_idempotent(self):
        call_command("seed_demo", verbosity=0)
        self.assertEqual(User.objects.filter(role="driver", driver__is_demo=True).count(), 12)
