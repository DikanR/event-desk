<div align="center">

<img src="flutter_application/docs/event-desk.png" width="112" alt="Event Desk app icon">

# Event Desk

**Reserve a seat, show a QR pass, and count arrivals from one shared roster.**

![App version](https://img.shields.io/badge/app-v1.0.0-073E35)
![Flutter](https://img.shields.io/badge/Flutter-Android-02569B?logo=flutter&logoColor=white)
![Laravel](https://img.shields.io/badge/Laravel-12-BF362B?logo=laravel&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-InnoDB-245676?logo=mysql&logoColor=white)
![ML Kit](https://img.shields.io/badge/ML_Kit-QR_scanning-27594C)

[Flutter guide](flutter_application/README.md) · [Screen gallery](flutter_application/README.md#mobile-gallery) · [REST API](web-api/README.md) · [Product requirements](prd.md)

</div>

| Find an event | Show your pass | Track arrivals | View profile |
| :---: | :---: | :---: | :---: |
| <img src="flutter_application/docs/screens/explore.png" width="190" alt="Find an event"> | <img src="flutter_application/docs/screens/pass.png" width="190" alt="Show your pass"> | <img src="flutter_application/docs/screens/roster.png" width="190" alt="Track arrivals"> | <img src="flutter_application/docs/screens/profile-organizer.png" width="190" alt="View profile"> |

*Flutter widget captures at 390 × 844 logical pixels. The bookings and QR code are fictional.*

## One event, two views

An attendee finds **Flutter Studio** in Explore and reserves a free seat. At the door, the organizer scans the pass or looks up the booking reference. Both paths reach the same Laravel check-in operation. A second scan shows the original admission time, and the attendance count stays the same.

| In the app | Behind the screen |
| --- | --- |
| Browse conferences, seminars and workshops | Public listings include local time, capacity and availability. |
| Reopen a pass in My Events | A unique attendee–event pair keeps reservation retries tied to one seat. |
| Publish a draft | Laravel validates ownership, capacity and the check-in schedule. |
| Find two attendees with the same name | Masked email and a booking reference help the organizer confirm the right person. |
| Review turnout | The roster shows each arrival’s time and method. An empty roster has no turnout percentage. |
| Check your profile & activity | The Profile tab displays your role, registered and managed event counts, and sign-out confirmation. |

## Run the project

Use an Android emulator, Flutter with Dart 3.13.2 or compatible, PHP 8.2+, Composer and MySQL or MariaDB. Create the `event_attendance` database first.

**1. Start Laravel** from the repository root in PowerShell.

```powershell
cd web-api
composer install
if (!(Test-Path .env)) { Copy-Item .env.example .env }
```

Set the MySQL connection in `.env` and set `DB_DATABASE=event_attendance`. Generate an app key with `php artisan key:generate` only when `APP_KEY` is empty. Existing passes depend on that key.

```powershell
php artisan migrate
php artisan db:seed
php artisan serve
```

**2. Launch Flutter** from the repository root in a second terminal. The emulator reaches the host computer through `10.0.2.2`.

```powershell
cd flutter_application
flutter pub get
flutter run --dart-define=API_BASE_URL=https://event-desk.wasmer.app/api/v1
```

For local development, override the API URL with `http://10.0.2.2:8000/api/v1` on an Android emulator or `http://127.0.0.1:8000/api/v1` in Chrome. See the [hosted API setup](flutter_application/README.md#api-configuration).

**3. Publish the first event.** Create an account in the app and choose **Organizer**. Open **Manage → New draft**, save the event, review it and publish. Create a second account as an attendee, reserve a seat and present its pass during the check-in window.

## Explore the repository

| Directory | Start here |
| --- | --- |
| [Flutter app](flutter_application/README.md) | Android setup, screenshot gallery, widget tests and capture instructions |
| [Laravel API](web-api/README.md) | Database setup, role approval, request examples and admission outcomes |
| [Product brief](prd.md) | Acceptance criteria, accessibility goals and pilot checks |

## Verify a change

| Directory | Command | Coverage |
| --- | --- | --- |
| `flutter_application` | `flutter analyze` | Dart analyzer and lint rules |
| `flutter_application` | `flutter test` | Discovery, accounts, profile, passes, drafts, pop-ups, roster and simulated scans |
| `web-api` | `php artisan test` | In-memory Laravel tests including pass ownership and repeat admission |

Before a pilot, rehearse phone-to-phone scanning and concurrent entry against the deployment. The [mobile gallery](flutter_application/README.md#mobile-gallery) uses deterministic test data.
