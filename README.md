# DriveCheck: DVIR Inspections

The Flutter app behind **DriveCheck**, a fleet inspection app that replaces paper Driver Vehicle Inspection Reports (DVIRs) with digital, structured records. It's live on Google Play with 100+ installs.

[![Get it on Google Play](https://img.shields.io/badge/Google_Play-DriveCheck-34A853?logo=googleplay&logoColor=white)](https://play.google.com/store/apps/details?id=com.jmvs.inspectionapp)
&nbsp;[Website: getdrivecheck.app](https://getdrivecheck.app)

## The problem

Drivers in trucking, delivery, construction, and service fleets complete pre-trip and post-trip vehicle inspections, traditionally on paper. Paper forms get lost, are hard to search, and give fleet admins no real-time view of vehicle condition. DriveCheck captures those inspections as structured data that admins can see immediately and export.

## Features

- **Pre-trip and post-trip inspections** with mileage and fuel capture
- **Photo capture** of defects using the device camera
- **Custom inspection templates** that admins create and edit for their fleet
- **Vehicle management** for adding and organizing fleet vehicles
- **Driver and admin roles**, with organization management and token-based login
- **Real-time sync**, so admins see completed inspections as drivers submit them
- **Inspection history and CSV export** for record-keeping and analysis
- **Guided walkthroughs** for first-time users, plus account deletion and password reset

## Architecture

```
Flutter app (this repo)
   |-- REST API over HTTPS ----> Custom backend API (private repo) --> PostgreSQL
   |-- Socket.IO (real-time) --> live inspection updates for admins
   |-- Sentry -----------------> crash and error monitoring
```

The app follows a layered structure:

| Folder | Purpose |
|---|---|
| `lib/screens/` | UI screens: login, dashboard, inspection form, templates, vehicles, admin views |
| `lib/providers/` | State management with Provider (auth, inspections, vehicles, real-time socket, theme) |
| `lib/services/` | API calls and business logic (auth, inspections, photos, templates, export, organizations) |
| `lib/themes/` | Light and dark themes |

## Tech stack

| Area | Tools |
|---|---|
| App | Flutter, Dart |
| State management | Provider |
| Networking | REST (http), Socket.IO |
| Device features | Camera, file sharing, deep links |
| Monitoring | Sentry |
| Backend | Custom REST API, PostgreSQL, hosted on Render (private repo) |
| Version control | Git, GitHub |

## Run it locally

Requires the [Flutter SDK](https://docs.flutter.dev/get-started/install).

```bash
flutter pub get
flutter run
```

The app points at the hosted DriveCheck API, so you'll need an account to log in.

## About

Designed, built, published, and supported by Joshua Van Sant, including customer support for live users.

[LinkedIn](https://www.linkedin.com/in/joshua-vansant/) · [GitHub](https://github.com/joshua-vansant)
