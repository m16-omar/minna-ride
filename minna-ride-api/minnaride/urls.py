from django.contrib import admin
from django.urls import path

from accounts import views as accounts
from rides import admin as rides_admin
from rides import views as rides
from support import views as support
from wallet import views as wallet

admin.site.site_header = "Minna Ride Admin"
admin.site.site_title = "Minna Ride Admin"
admin.site.index_title = "Dashboard"

urlpatterns = [
    path("", rides.home, name="home"),
    path("admin/surge/toggle/", admin.site.admin_view(rides_admin.toggle_surge), name="toggle-surge"),
    path("admin/dashboard/live/", admin.site.admin_view(rides_admin.live_data), name="dashboard-live"),
    path("admin/", admin.site.urls),

    path("api/auth/otp/request/", accounts.request_otp),
    path("api/auth/otp/verify/", accounts.verify_otp),
    path("api/auth/firebase/", accounts.firebase_login),
    path("api/me/", accounts.me),

    path("api/config/", rides.config),
    path("api/drivers/nearby/", rides.nearby_drivers),
    path("api/rides/estimate/", rides.estimate),
    path("api/rides/", rides.rides),
    path("api/rides/active/", rides.active_ride),
    path("api/rides/<int:pk>/", rides.ride_detail),
    path("api/rides/<int:pk>/cancel/", rides.cancel_ride),
    path("api/rides/<int:pk>/status/", rides.update_status),
    path("api/rides/<int:pk>/pay/", rides.pay_ride),
    path("api/rides/<int:pk>/rate/", rides.rate_ride),
    path("api/rides/<int:pk>/rate-rider/", rides.rate_rider),
    path("api/rides/<int:pk>/accept/", rides.accept_ride),
    path("api/rides/<int:pk>/reject/", rides.reject_ride),

    path("api/driver/status/", rides.driver_status),
    path("api/driver/requests/", rides.driver_requests),
    path("api/driver/earnings/", rides.driver_earnings),

    path("api/wallet/", wallet.wallet_detail),
    path("api/wallet/topup/", wallet.top_up),

    path("api/safety/contacts/", support.contacts),
    path("api/safety/contacts/<int:pk>/", support.contact_detail),
    path("api/safety/sos/", support.sos),
    path("api/support/tickets/", support.tickets),
]
