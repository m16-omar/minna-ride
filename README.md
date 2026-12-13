# Minna Ride 🚖

**Your City, Your Ride.** A taxi booking app for Minna, Niger State, Nigeria: book a Keke, Mini Car, Sedan or SUV, see the fare in Naira before you ride, watch your driver arrive on a live map, and pay by cash, transfer, card or wallet.

| Folder | What it is |
| --- | --- |
| `minna-ride-app/` | Flutter app (Android first): rider app **and** driver mode |
| `minna-ride-api/` | Django REST API: auth, pricing, rides, matching, wallet, admin panel |
| `minna-ride-web/` | Reserved for a future web dashboard (Django admin covers admin today) |

The app **runs on its own with dummy data** (12 drivers around Minna, trip history, a wallet with ₦10,000). Start the API when you want real accounts, server-side pricing, surge and admin.

---

## Quick start in VS Code

### 1. Prerequisites
- Flutter 3.38+ (`flutter doctor` all green for Android)
- Android Studio (for the Android SDK and an emulator), or an Android phone with USB debugging on
- Python 3.9+
- VS Code extensions: **Flutter**, **Dart**, **Python** (VS Code suggests them when you open this folder)

Open the `Minna Ride` folder in VS Code: **File → Open Folder…**

### 2. Google Maps key (needed for the real map)
1. In [Google Cloud Console](https://console.cloud.google.com/), create a project and enable **Maps SDK for Android**. Optionally also enable **Directions API**, which makes routes follow real roads.
2. Create an API key.
3. Add it to `minna-ride-app/android/local.properties` (this file is git-ignored):
   ```properties
   MAPS_API_KEY=AIzaSy...your key...
   ```
Without a key the app still runs, but the map shows as a blank grey area.

### 3. Run the API (optional but recommended)
```bash
cd minna-ride-api
python3 -m venv venv
source venv/bin/activate          # Windows: venv\Scripts\activate
pip install -r requirements.txt
python manage.py migrate
python manage.py seed_demo        # places, pricing, 12 online demo drivers, demo rider, admin login
python manage.py runserver 0.0.0.0:8000
```
- Admin panel: http://127.0.0.1:8000/admin (login `admin` / `admin12345`; change it)
- Run the tests: `python manage.py test`

You can also start it from VS Code's **Run and Debug** panel with **"Minna Ride API (Django)"**.

### 4. Run the app
Start an emulator (Android Studio → Device Manager), or plug in a phone, then:
```bash
cd minna-ride-app
flutter pub get
flutter run
```
Or use **Run and Debug → "Minna Ride app (emulator → local API)"** in VS Code.

- **Emulator:** reaches your computer's API at `10.0.2.2:8000` (the default).
- **Real phone:** use your computer's Wi-Fi IP:
  `flutter run --dart-define=API_BASE_URL=http://192.168.x.x:8000`
- **Real road routes:** add `--dart-define=DIRECTIONS_API_KEY=AIza...`

If the API isn't reachable, the app says **DEMO** in the top bar and runs entirely on the phone.

### 5. Demo script
1. Splash → onboarding → enter any Nigerian number (e.g. `0803 123 4567`) → code **123456** → enter your name.
2. Tap **Where to?** and pick **Bosso**, or tap a "Popular in Minna" chip.
3. Compare Keke / Mini Car / Sedan / SUV prices, pick a payment method, then tap **Request**.
4. Watch the search animation, then the driver drives to you. Try **Call**, **Chat** and **Share**.
5. The trip starts on its own (or tap *I'm in the car*). Watch the fare count up, and try **SOS** and **Share Trip**.
6. Pay, tip and rate. Then check **Trip History** and **Wallet** (from the ☰ menu).
7. Open ☰ → **Drive with Minna Ride**. Go online, accept a request, then tap *I've arrived* → *Start Trip* → *Complete Trip*, and check your **Earnings**.

For a two-phone demo with the API running, book on one device as a rider and accept it on another device in driver mode. Riders' apps follow real drivers by polling the API.

---

## Pricing (set in Django admin → *Pricing settings*)
```
fare = (base fare + per-km rate × km) × vehicle class × surge, rounded up to ₦50
```
| Setting | Default |
| --- | --- |
| Base fare | ₦500 |
| Keke per km | ₦250 |
| Car per km (Mini, Sedan, SUV) | ₦350 |
| Class multiplier | Keke 1.0, Mini 1.0, Sedan 1.2, SUV 1.6 (Admin → *Vehicle types*) |
| Minimum fare | ₦700 |
| Surge | Toggle **Surge enabled**, set the multiplier (e.g. 1.5) |
| Commission | 15% of each fare |

Distance is the straight line × 1.3 (road factor). The app has an identical copy of the formula (`lib/services/pricing.dart`) for offline quotes. Turning on surge shows a "High demand" banner in the app at its next launch.

---

## Firebase phone auth (optional)
The app works without Firebase: the API prints OTPs to its console and accepts `123456` in demo mode. To send real SMS codes:
1. Create a Firebase project, add an Android app with package `ng.minnaride.minna_ride` and your debug SHA-1 (`cd android && ./gradlew signingReport`), and enable **Phone** sign-in.
2. Download `google-services.json` into `minna-ride-app/android/app/`. The build picks it up automatically.
3. On the API: `pip install firebase-admin`, download a service-account key, then start the server with
   `FIREBASE_CREDENTIALS=/path/to/key.json DEMO_OTP_ENABLED=0 python manage.py runserver 0.0.0.0:8000`

---

## Project structure
```
minna-ride-api/
  minnaride/settings.py        settings (env vars: DJANGO_SECRET_KEY, DJANGO_DEBUG, DEMO_OTP_ENABLED, FIREBASE_CREDENTIALS…)
  minnaride/urls.py            all API routes
  accounts/                    User (phone login), DriverProfile, OTP + Firebase login
  rides/models.py              Place, PricingSettings, VehicleType, Ride
  rides/pricing.py             fare and distance maths
  rides/services.py            estimates, ride creation, auto-matching to demo drivers
  rides/views.py               rider, driver and config endpoints
  rides/management/commands/seed_demo.py
  rides/tests.py               end-to-end API flow tests
  wallet/                      Wallet + Transaction, top-up

minna-ride-app/lib/
  main.dart, app.dart          entry + routes
  config/                      AppConfig (dart-defines), theme, ₦ formatting
  models/                      Place, VehicleType/RideOption/PricingConfig, Driver, Ride, AppUser/WalletTxn
  data/dummy_data.dart         Minna places, dummy drivers, history
  services/                    API client, auth (Firebase / API / offline), pricing, routes, location
  state/                       AppState (session, wallet, history), RideController (booking flow), DriverController
  widgets/                     map markers + style, cards, buttons, drawer
  screens/                     splash, onboarding, auth/, home/ (map + sheets), ride/, history/, profile/, driver/
```

### API endpoints
| Method | Path | |
| --- | --- | --- |
| POST | `/api/auth/otp/request/`, `/api/auth/otp/verify/` | phone + OTP login → token |
| POST | `/api/auth/firebase/` | exchange a Firebase ID token |
| GET/PATCH | `/api/me/` | profile |
| GET | `/api/config/` | pricing, vehicle types, places |
| GET | `/api/drivers/nearby/` | online drivers' positions |
| POST | `/api/rides/estimate/` | fares + ETAs for every vehicle type |
| GET/POST | `/api/rides/` | history / request a ride |
| GET | `/api/rides/active/`, `/api/rides/<id>/` | ride status (auto-matches demo drivers) |
| POST | `/api/rides/<id>/cancel/` `status/` `pay/` `rate/` `rate-rider/` | ride lifecycle (driver rates the rider with `rate-rider/`) |
| POST | `/api/rides/<id>/accept/` `reject/` | driver actions |
| GET/POST | `/api/driver/status/` | go online/offline, location |
| GET | `/api/driver/requests/`, `/api/driver/earnings/` | driver feed, earnings |
| GET/POST | `/api/wallet/`, `/api/wallet/topup/` | wallet |
| GET/POST/DELETE | `/api/safety/contacts/`, `/api/safety/contacts/<id>/` | emergency contacts (up to 5) |
| POST | `/api/safety/sos/` | raise an SOS: shows in the admin at once, returns contacts to text |
| GET/POST | `/api/support/tickets/` | report a problem; replies written in the admin show in the app |

---

## Before going live
These are demo shortcuts and need replacing:
- **Payments:** wallet top-up and card/transfer payments are simulated. Integrate Paystack or Flutterwave, and credit wallets only from their verified webhooks. With `DJANGO_DEBUG=0` they are switched off (`DEMO_PAYMENTS_ENABLED`) until you do; cash and wallet payments keep working.
- **Cash trips:** the driver keeps the cash, and their wallet is charged Minna Ride's commission (it can go negative: that's what they owe). Decide how drivers settle up, e.g. deducting it from card-trip earnings.
- **SMS:** use Firebase phone auth or an SMS provider (e.g. Termii). With `DJANGO_DEBUG=0` the fixed demo code is off by default (`DEMO_OTP_ENABLED`) and codes are random; until an SMS provider is connected they only appear in the server log.
- **Driver onboarding:** any user can switch to driver mode and gets a Keke profile automatically. Add driver vetting (documents, vehicle checks) and approval in admin.
- **Live tracking:** demo drivers' movement is animated on the phone. For real drivers, the rider app polls the API every 3s; consider Firebase Realtime Database or WebSockets at scale.
- **Server:** with `DJANGO_DEBUG=0` the API refuses to start until `DJANGO_SECRET_KEY` and `DJANGO_ALLOWED_HOSTS` are set, and turns on HTTPS-only cookies, HSTS and the HTTPS redirect. Set `DATABASE_URL=postgres://user:pass@host:5432/minnaride` (and `pip install psycopg`) to use PostgreSQL, `CORS_ALLOWED_ORIGINS` / `CSRF_TRUSTED_ORIGINS` for any web front end, run `python manage.py check --deploy`, and remove `usesCleartextTraffic` from the Android manifest.
- **Login security:** a code stops working after 5 wrong tries, only the newest code is valid, and one number can request at most 5 codes per 15 minutes.
- **Service area:** rides must start and end within 40 km of Minna (`SERVICE_RADIUS_KM` in `rides/pricing.py`).
- Place coordinates are approximate; correct them in admin → *Places*.
