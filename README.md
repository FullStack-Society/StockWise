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
- Select an organization or create one for an account that has none.
- View inventory totals and products at or below their reorder point.
- Search the inventory by product name, SKU, or category and refresh live data.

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

## Web design alignment

The desktop sign-in and workspace use the web app's brand panel, dark palette,
teal-to-orange background, orange accent, glass-style borders, sidebar and
top-bar proportions, dashboard stat cards, and inventory table styling. The
desktop-specific API URL is kept outside the sign-in card. Dashboard and
inventory are the workspace screens currently implemented in the desktop app;
the other web sections are not yet available there.

## Project structure

```text
StockWise_desktop/
├── Models/                          # API response and domain models
├── Resources/
│   └── Theme.xaml                   # Shared colors and WPF control styles
├── Services/
│   └── Api/                         # HTTP client, domain requests, API errors
├── Views/
│   ├── MainWindow.xaml              # Application view and layout
│   ├── MainWindow.xaml.cs           # Window initialization and shared state
│   ├── MainWindow.Authentication.cs # Sign-in and 2FA interactions
│   ├── MainWindow.Organization.cs   # Organization setup and selection
│   └── MainWindow.Workspace.cs      # Dashboard, inventory, and navigation
├── App.xaml                         # Application startup and shared resources
└── StockWise.Desktop.csproj
```

The window's partial code files are grouped by feature so authentication,
organization selection, and workspace behavior can be debugged independently.
API requests are grouped by domain; transport, response parsing, and API error
messages have separate files.

## Run locally

1. Start the StockWise API using the setup steps in
   [StockWise Web](../StockWise_web/README.md).
2. From this folder, run:

   ```powershell
   dotnet run --project StockWise.Desktop.csproj
   ```

3. Create an account in the desktop sign-in screen or sign in using an
   existing StockWise account.

The desktop client uses `http://127.0.0.1:8000` by default, matching the API's
default port. Set `STOCKWISE_API_URL` to override the API address when its
`APP_PORT` differs.

The client uses the API's mobile-client login contract to receive a signed
bearer token. The token stays in memory for the current desktop session and is
discarded when the app signs out or closes. Do not put `INTERNAL_API_KEY` or
`MOBILE_TOKEN_SECRET` in this project.
