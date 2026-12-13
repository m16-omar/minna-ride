from django.core.cache import cache
from django.core.management import call_command
from django.test import TestCase, override_settings
from rest_framework.test import APIClient

from accounts.models import User
from rides.models import Ride

from .models import SafetyAlert, SupportTicket

TUNGA = {"name": "Tunga", "lat": 9.6010, "lng": 6.5390}
BOSSO = {"name": "Bosso", "lat": 9.6530, "lng": 6.5190}


@override_settings(AUTO_MATCH_DELAY_SECONDS=0)
class SafetyAndSupportTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        call_command("seed_demo", verbosity=0)

    def setUp(self):
        cache.clear()

    def login(self, phone="08035556666", name="Safety Tester"):
        c = APIClient()
        r = c.post("/api/auth/otp/request/", {"phone": phone}, format="json")
        r = c.post("/api/auth/otp/verify/", {"phone": phone, "code": r.data["demo_code"], "name": name}, format="json")
        c.credentials(HTTP_AUTHORIZATION=f"Token {r.data['token']}")
        return c

    def test_emergency_contacts(self):
        c = self.login()
        r = c.post("/api/safety/contacts/", {"name": "Mum", "phone": "0803 222 3333"}, format="json")
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(r.data["phone"], "+2348032223333")
        self.assertEqual(c.post("/api/safety/contacts/", {"name": "Mum again", "phone": "+2348032223333"},
                                format="json").status_code, 400)  # duplicate
        self.assertEqual(c.post("/api/safety/contacts/", {"name": "Bad", "phone": "12"}, format="json").status_code, 400)
        for i in range(4):
            c.post("/api/safety/contacts/", {"name": f"Friend {i}", "phone": f"0803000000{i}"}, format="json")
        self.assertEqual(c.post("/api/safety/contacts/", {"name": "Sixth", "phone": "08030000009"},
                                format="json").status_code, 400)  # at most 5
        contacts = c.get("/api/safety/contacts/").data
        self.assertEqual(len(contacts), 5)
        self.assertEqual(c.delete(f"/api/safety/contacts/{contacts[0]['id']}/").status_code, 204)
        # Someone else can't delete my contact.
        other = self.login("08037778888", "Other")
        self.assertEqual(other.delete(f"/api/safety/contacts/{contacts[1]['id']}/").status_code, 404)

    def test_sos_records_alert_and_returns_contacts(self):
        c = self.login()
        c.post("/api/safety/contacts/", {"name": "Sister", "phone": "08034445555"}, format="json")
        c.post("/api/wallet/topup/", {"amount": 5000}, format="json")
        ride = c.post("/api/rides/", {"pickup": TUNGA, "dropoff": BOSSO, "vehicle_type": "keke"}, format="json").data
        r = c.post("/api/safety/sos/", {"ride_id": ride["id"], "lat": 9.61, "lng": 6.55}, format="json")
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual([x["name"] for x in r.data["contacts"]], ["Sister"])
        alert = SafetyAlert.objects.get(pk=r.data["alert"]["id"])
        self.assertEqual(alert.ride_id, ride["id"])
        self.assertFalse(alert.resolved)
        # A ride that isn't yours isn't attached.
        other = self.login("08037778888", "Other")
        r = other.post("/api/safety/sos/", {"ride_id": ride["id"]}, format="json")
        self.assertIsNone(SafetyAlert.objects.get(pk=r.data["alert"]["id"]).ride_id)

    def test_report_a_problem_and_see_reply(self):
        c = self.login()
        self.assertEqual(c.post("/api/support/tickets/", {"category": "payment", "message": "short"},
                                format="json").status_code, 400)
        r = c.post("/api/support/tickets/", {"category": "payment", "message": "I was charged twice for one ride."},
                   format="json")
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(r.data["status"], "open")
        ticket = SupportTicket.objects.get(pk=r.data["id"])
        ticket.reply, ticket.status = "Refunded to your wallet.", SupportTicket.STATUS_RESOLVED
        ticket.save()
        mine = c.get("/api/support/tickets/").data
        self.assertEqual(mine[0]["reply"], "Refunded to your wallet.")
        # Can't attach someone else's ride.
        someone_elses = Ride.objects.exclude(rider__phone="+2348035556666").first()
        r = c.post("/api/support/tickets/", {"category": "ride", "ride": someone_elses.pk,
                                             "message": "This is not my ride but let me try."}, format="json")
        self.assertEqual(r.status_code, 400)

    def test_rider_rating_from_drivers(self):
        rider = self.login()
        me = rider.get("/api/me/").data
        self.assertIsNone(me["rating"])
        self.assertEqual(me["rating_count"], 0)
        # A real driver takes the ride, completes it and rates the rider 4.
        driver = self.login("08039990000", "Driver Dan")
        driver.post("/api/driver/status/", {"online": True, "lat": 9.61, "lng": 6.55}, format="json")
        with override_settings(AUTO_MATCH_DELAY_SECONDS=999):
            ride = rider.post("/api/rides/", {"pickup": TUNGA, "dropoff": BOSSO, "vehicle_type": "keke"},
                              format="json").data
        self.assertEqual(driver.post(f"/api/rides/{ride['id']}/accept/").status_code, 200)
        self.assertEqual(driver.post(f"/api/rides/{ride['id']}/rate-rider/", {"stars": 4},
                                     format="json").status_code, 400)  # not finished yet
        for st in ("arrived", "in_progress", "completed"):
            driver.post(f"/api/rides/{ride['id']}/status/", {"status": st}, format="json")
        self.assertEqual(rider.post(f"/api/rides/{ride['id']}/rate-rider/", {"stars": 1},
                                    format="json").status_code, 403)  # riders can't rate themselves
        r = driver.post(f"/api/rides/{ride['id']}/rate-rider/", {"stars": 4}, format="json")
        self.assertEqual(r.status_code, 200, r.data)
        me = rider.get("/api/me/").data
        self.assertEqual((me["rating"], me["rating_count"]), (4.0, 1))

    def test_demo_driver_rates_rider_on_completion(self):
        c = self.login()
        ride = c.post("/api/rides/", {"pickup": TUNGA, "dropoff": BOSSO, "vehicle_type": "keke"}, format="json").data
        ride = c.get(f"/api/rides/{ride['id']}/").data  # auto-matched to a demo driver
        self.assertIsNotNone(ride["driver"])
        for st in ("arrived", "in_progress", "completed"):
            c.post(f"/api/rides/{ride['id']}/status/", {"status": st}, format="json")
        self.assertIn(Ride.objects.get(pk=ride["id"]).rider_rating, (4, 5))
        self.assertIsNotNone(c.get("/api/me/").data["rating"])

    def test_admin_safety_pages(self):
        self.client.force_login(User.objects.get(username="admin"))
        rider = User.objects.get(phone="+2348012345678")
        alert = SafetyAlert.objects.create(user=rider, lat=9.6, lng=6.5)
        r = self.client.get("/admin/")
        self.assertContains(r, "SOS from")  # banner on every page while an alert is open
        self.assertContains(r, "Respond now")
        for page in ("/admin/support/safetyalert/", f"/admin/support/safetyalert/{alert.pk}/change/",
                     "/admin/support/supportticket/", f"/admin/accounts/user/{rider.pk}/change/"):
            self.assertEqual(self.client.get(page).status_code, 200, page)
        ticket = SupportTicket.objects.filter(status="open").first()
        r = self.client.get(f"/admin/support/supportticket/{ticket.pk}/change/")
        self.assertEqual(r.status_code, 200)
        # Replying resolves the ticket.
        self.client.post(f"/admin/support/supportticket/{ticket.pk}/change/",
                         {"category": ticket.category, "reply": "Sorted, thanks for telling us.", "status": "open"})
        ticket.refresh_from_db()
        self.assertEqual(ticket.reply, "Sorted, thanks for telling us.")
        # Resolving the alert removes the banner.
        self.client.post("/admin/support/safetyalert/", {"action": "mark_resolved", "_selected_action": [alert.pk]})
        alert.refresh_from_db()
        self.assertTrue(alert.resolved)
        self.assertNotContains(self.client.get("/admin/"), "Respond now")
