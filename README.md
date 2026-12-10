# StockWise Desktop

StockWise Desktop is a native Windows WPF client built with C# and .NET 10. It
connects to the existing StockWise Node API; it does not connect directly to
PostgreSQL or require the web application's private API key.

## Features

- Register with a Gmail address and verify it using an emailed code.
- Sign in with an existing StockWise email and password.
- Sign in with Google using the system browser and a localhost OAuth callback.
- Complete authenticator or recovery-code verification when two-factor
  authentication is enabled.
- Select, create, and manage organizations; review invitations and manage
  members, roles, and ownership.
- View dashboard activity, inventory summaries, low-stock alerts, and purchase
  order summaries.
- Search, filter, create, edit, and delete inventory products and categories;
  import and export product CSV files; review movement history; adjust stock,
  issue stock, and record stocktakes.
- Create, edit, receive, and delete purchase orders, review their history, and
  filter orders by date.
- Build sales carts, scan UPCs with a keyboard-wedge scanner, complete cash,
  card, or QR sales, and configure/view the merchant payment QR.
- Generate and export inventory reports and review stock movement analytics.
- Update account profile and preferences, change passwords, configure
  two-factor authentication and privacy settings, update a profile picture,
  and deactivate the account.

## Google sign-in configuration

Create a Google OAuth client of type **Desktop app**. Set its client ID as the
`GOOGLE_DESKTOP_CLIENT_ID` in the API's `server/.env`. The desktop app reads
this public client ID from the API, so it does not need its own `.env` file.
The desktop uses it to request an authorization code, and the API exchanges
that code for an ID token. Add the OAuth client secret as
`GOOGLE_DESKTOP_CLIENT_SECRET` in the API's `server/.env`; it stays on the API
and is never sent to or stored in the desktop app.

Restart the API after changing either value.
Email registration also requires the API's email verification/SMTP settings.

The sign-in uses the system browser, authorization code flow with PKCE, a
one-time state and nonce, and a temporary loopback listener bound to
`127.0.0.1`. The loopback listener closes after the Google callback or after
five minutes.

## Web feature alignment

The desktop provides native WPF workflows for the main web workspace features
and uses the StockWise API for shared data and account actions. It retains a
desktop-specific dark WPF layout. Camera-based barcode scanning and browser
specific interactions are not available; USB/Bluetooth keyboard-wedge barcode
scanners work through the UPC search field. Saved appearance preferences are
stored by the API, but the WPF palette, density, date formatting, and currency
display do not yet adapt to those settings.

## Project structure

```text
StockWise_desktop/
├── Models/
│   └── Api/                         # API DTOs grouped by feature
├── Resources/
│   └── Theme.xaml                   # Shared colors and WPF control styles
├── Services/
│   ├── Api/                         # HTTP client and feature-specific API calls
│   └── GoogleOAuthClient.cs         # Desktop Google OAuth flow
├── Views/
│   ├── MainWindow.xaml              # Application view and layout
│   ├── MainWindow.xaml.cs           # Window initialization and shared state
│   ├── MainWindow.Authentication.cs # Sign-in and 2FA interactions
│   ├── MainWindow.Organization.cs   # Organization setup and selection
│   ├── MainWindow.Workspace.cs      # Navigation and workspace loading
│   └── Workspace/                   # Workspace pages split by feature
│       ├── MainWindow.Dashboard.cs
│       ├── MainWindow.Inventory*.cs
│       ├── MainWindow.Orders.cs
│       ├── MainWindow.Sales.cs
│       ├── MainWindow.Reports.cs
│       ├── MainWindow.Users.cs
│       └── MainWindow.Settings.cs
├── App.xaml                         # Application startup and shared resources
└── StockWise.Desktop.csproj
```

The window's partial code files are grouped by feature so authentication,
organization selection, and each workspace workflow can be understood and
maintained independently. API requests and response models are also split by
domain. The project automatically includes these nested C# files.

## Run locally

1. Start the StockWise API using the setup steps in
   [StockWise Web](../StockWise_web/README.md).
2. In VS Code, choose **StockWise Desktop** in Run and Debug and press F5.
   The workspace launch configuration builds and starts the desktop app.
   Alternatively, from this folder, run:

   ```powershell
   dotnet run --project StockWise.Desktop.csproj
   ```

3. Create an account in the desktop sign-in screen or sign in using an
   existing StockWise account.

Debug builds use the local API at `http://127.0.0.1:8000`; Release builds use
the production API at `https://application-ueeu.onrender.com`. Set
`STOCKWISE_API_URL` to override the API address for either build.

The client uses the API's mobile-client login contract to receive a signed
bearer token. The token stays in memory for the current desktop session and is
discarded when the app signs out or closes. Do not put `INTERNAL_API_KEY` or
`MOBILE_TOKEN_SECRET` in this project.
