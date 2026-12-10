# StockWise Mobile

Flutter client for the StockWise API. Authentication, organization selection,
and workspace data use the same Express API as StockWise Web. When **Remember
me** is selected, the mobile access token is kept in Android/iOS secure storage
and remains valid for 30 days. Otherwise it is kept only for the current app
session. The private `INTERNAL_API_KEY` is never included in the app.

## Point the app at the API

Deploy `StockWise_web/server` as a Render web service and configure its
`DATABASE_URL` to the Supabase Postgres connection string. Keep
`INTERNAL_API_KEY` configured on the server and the web server only. Apply the
repository migrations to the Supabase database before using the app.

Build/run the mobile app with the public HTTPS URL of the Render API:

```powershell
flutter run --dart-define=STOCKWISE_API_URL=https://your-service.onrender.com
```

The app allows up to 60 seconds for an API request, including the response
body, so a sleeping Render service has time to start.

For a local API on the Android emulator, the default `http://10.0.2.2:8000`
address reaches the host machine. The debug Android manifest permits cleartext
HTTP for local development only. Use HTTPS for the Render deployment.

For a physical Android device connected over USB, forward the API port through
ADB and use the device's loopback address. This avoids exposing the local API
through the computer's firewall:

```powershell
& "$env:LOCALAPPDATA\Android\sdk\platform-tools\adb.exe" reverse tcp:8000 tcp:8000
flutter run --dart-define=STOCKWISE_API_URL=http://127.0.0.1:8000
```

When the `E:\StockWise_App` workspace is open in VS Code, press F5 and choose
**StockWise Mobile (Phone)**. The workspace launch profile sets up the USB
forwarding and launches `StockWise_mobile\lib\main.dart` automatically. If you
open `StockWise_mobile` directly instead, its **StockWise on phone** launch
profile does the same. For wireless debugging without ADB reverse, the phone
must be able to reach the computer's Wi-Fi IPv4 address on port 8000; disabling
the firewall alone may not be sufficient if the Wi-Fi network blocks devices
from connecting to each other.

## Project structure

- `lib/app`: app entry and authentication gate
- `lib/core/network`: shared API client, response parsing, and secure session storage
- `lib/core/network/apis`: API services grouped by inventory, orders, sales, reports, organizations, and settings
- `lib/core/theme`: shared colors and component styling
- `lib/core/widgets`: reusable brand and panel components
- `lib/features/auth`: sign-in, two-factor verification, and organization setup
- `lib/features/shell`: mobile navigation and app shell
- `lib/features/dashboard`: live dashboard queries and presentation
- `lib/features/inventory`: product search, creation, and stocktake
- `lib/features/orders`: purchase orders and receipts
- `lib/features/sales`: cart and checkout
- `lib/features/reports`: inventory reports
- `lib/features/users`: member listing and invitations
- `lib/features/settings`: profile and inventory defaults

## Google sign-in configuration

Google sign-in requires OAuth clients for the mobile application. Set the web
OAuth client ID used by the API as `GOOGLE_SERVER_CLIENT_ID`. On iOS, also set
the iOS OAuth client ID as `GOOGLE_IOS_CLIENT_ID` and register its reversed
client ID as a URL scheme in `ios/Runner/Info.plist`. Android must have an
Android OAuth client registered for `com.example.stockwise_mobile` and the
SHA-1 fingerprints of the signing certificates used to build the app. You may
instead configure Android with a `google-services.json` that includes a web
OAuth client.

For example, run Android with:

```powershell
flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=your-web-client-id.apps.googleusercontent.com
```

For iOS, also pass
`--dart-define=GOOGLE_IOS_CLIENT_ID=your-ios-client-id.apps.googleusercontent.com`.
The Google client IDs are identifiers, not client secrets. Never include a
Google client secret in the mobile app.
