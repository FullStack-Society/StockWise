<<<<<<< HEAD
# StockWise: Retail Inventory Management System

## Project Description

StockWise is a web-based retail inventory management system designed to help retail business owners and managers manage products and monitor stock levels efficiently. It aims to simplify inventory management by providing a centralized system for maintaining product records, tracking stock quantities, and identifying products that need restocking.

The system is intended for retail businesses that need a more organized way to manage their inventory and monitor product availability.

## Objectives

- Develop a web-based inventory management system for retail businesses.
- Manage product information and inventory records.
- Monitor current product stock quantities.
- Track stock additions and deductions through inventory management functions.
- Identify products that reach or fall below their minimum stock levels.
- Provide secure user authentication and role-based access.
- Store and manage inventory data using a centralized PostgreSQL database.

## Scope and Limitations

### Scope

StockWise will focus on the following functions:

- Product information management
- Inventory stock monitoring
- Recording stock additions and deductions
- Minimum stock level monitoring
- Low-stock alerts
- Email and password authentication
- Role-based access control
- Centralized inventory data management

### Limitations

The system will not include the following features:

- Full Point-of-Sale (POS) checkout and receipt generation
- Online payment processing
- Accounting and payroll management
- Supplier marketplace
- Advanced AI-based demand forecasting
- Multi-branch inventory management
- Automatic supplier ordering
- Offline inventory updates and synchronization

StockWise is designed for a single retail store and requires an internet connection to access the centralized inventory system.

## Technologies and Tools

### Frontend
- HTML
- CSS
- JavaScript

### Database
- PostgreSQL
- pgAdmin

### Development Tools
- Visual Studio Code
- Postman
- Git
- GitHub

### Backend
- Framework and programming language: To be determined
- API architecture: RESTful API

## Hardware Requirements

- Existing laptop or desktop computer
- At least 8 GB RAM
- Internet connection
- Smartphone for testing, when needed

## Project Status

**Status:** Planning and Development

The project is currently being prepared for implementation. The backend framework and programming language will be finalized during the development process.

## Project Purpose

StockWise aims to help retail business owners and managers organize inventory records, monitor product availability, and identify products that require restocking through a centralized web-based system.
=======
# StockWise Mobile

Flutter client for the existing StockWise API. Authentication, organization
selection, and dashboard data use the same Express routes as the web client.
Mobile access tokens are kept in Android/iOS secure storage; the private
`INTERNAL_API_KEY` is never included in the app.

## Point the app at the API

Deploy `StockWise/server` as a Render web service and configure its
`DATABASE_URL` to the Supabase Postgres connection string. Keep
`INTERNAL_API_KEY` configured on the server and the web server only. Apply the
repository migrations to the Supabase database before using the app.

Build/run the mobile app with the public HTTPS URL of the Render API:

```powershell
flutter run --dart-define=STOCKWISE_API_URL=https://your-service.onrender.com
```

For a local API on the Android emulator, the default `http://10.0.2.2:8000`
address reaches the host machine. The debug Android manifest permits cleartext
HTTP for local development only. Use HTTPS for the Render deployment.

## Project structure

- `lib/app`: app entry and authentication gate
- `lib/core/network`: API client and secure session storage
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
- `lib/core/network/workspace_api.dart`: authenticated feature API calls
>>>>>>> 0e01afd (Mobile StockWise Application)
# Google sign-in configuration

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

For iOS, also pass `--dart-define=GOOGLE_IOS_CLIENT_ID=your-ios-client-id.apps.googleusercontent.com`.
The Google client IDs are identifiers, not client secrets. Never include a
Google client secret in the mobile app.
