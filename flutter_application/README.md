[← Event Desk](../README.md) · [Laravel API](../web-api/README.md) · [Run the app](#run-the-app) · [Refresh screenshots](#refresh-screenshots)

<img src="docs/event-desk.png" width="80" align="right" alt="Event Desk app icon">

# Event Desk for Android

![App version](https://img.shields.io/badge/app-v1.0.0-073E35)

Browse events without an account. Choose **Attendee** at sign-up to reserve a seat and retrieve a personal QR pass. Choose **Organizer** to create events, manage the roster and check in arrivals. Open **Profile** to view your account role, activity counts and session status.

| Explore | My pass | At the door | Profile |
| :---: | :---: | :---: | :---: |
| <img src="docs/screens/explore.png" width="190" alt="Explore"> | <img src="docs/screens/pass.png" width="190" alt="My pass"> | <img src="docs/screens/accepted.png" width="190" alt="At the door"> | <img src="docs/screens/profile-attendee.png" width="190" alt="Profile"> |

## Mobile gallery

These 58 screenshots come from the Flutter app at **390 × 844 logical pixels**, exported as 780 × 1688 PNGs. The [widget suite](test/gallery_test.dart) uses fictional attendees, an inert QR payload and simulated server decisions. The black camera preview is a test stand-in. Each section follows a task, including empty, error and confirmation dialog states.

<details open>
<summary><strong>Explore and filter</strong> · 11 screens</summary>

| Upcoming events | Conference | Seminar |
| :---: | :---: | :---: |
| <img src="docs/screens/explore.png" width="238" alt="Upcoming events"> | <img src="docs/screens/conference.png" width="238" alt="Conference"> | <img src="docs/screens/seminar.png" width="238" alt="Seminar"> |

| Workshop | No matches & reset | No upcoming events |
| :---: | :---: | :---: |
| <img src="docs/screens/workshop.png" width="238" alt="Workshop"> | <img src="docs/screens/no-results.png" width="238" alt="No matches & reset"> | <img src="docs/screens/empty.png" width="238" alt="No upcoming events"> |

| Loading | Connection lost | Session recovery |
| :---: | :---: | :---: |
| <img src="docs/screens/loading.png" width="238" alt="Loading"> | <img src="docs/screens/offline.png" width="238" alt="Connection lost"> | <img src="docs/screens/session.png" width="238" alt="Session recovery"> |

| First page | Last page |
| :---: | :---: |
| <img src="docs/screens/page-one.png" width="238" alt="First page"> | <img src="docs/screens/page-two.png" width="238" alt="Last page"> |

</details>

<details>
<summary><strong>Accounts and access</strong> · 6 screens</summary>

| Guest view | Sign in | Invalid credentials |
| :---: | :---: | :---: |
| <img src="docs/screens/guest.png" width="238" alt="Guest view"> | <img src="docs/screens/login.png" width="238" alt="Sign in"> | <img src="docs/screens/login-error.png" width="238" alt="Invalid credentials"> |

| Create account | Missing name | No bookings |
| :---: | :---: | :---: |
| <img src="docs/screens/signup.png" width="238" alt="Create account"> | <img src="docs/screens/validation.png" width="238" alt="Missing name"> | <img src="docs/screens/no-passes.png" width="238" alt="No bookings"> |

</details>

<details>
<summary><strong>Profile and session</strong> · 5 screens</summary>

| Guest profile | Attendee profile | Organizer profile |
| :---: | :---: | :---: |
| <img src="docs/screens/profile-guest.png" width="238" alt="Guest profile"> | <img src="docs/screens/profile-attendee.png" width="238" alt="Attendee profile"> | <img src="docs/screens/profile-organizer.png" width="238" alt="Organizer profile"> |

| Activity retry | Sign-out confirmation |
| :---: | :---: |
| <img src="docs/screens/profile-error.png" width="238" alt="Activity retry"> | <img src="docs/screens/sign-out-confirm.png" width="238" alt="Sign-out confirmation"> |

</details>

<details>
<summary><strong>Reservations and passes</strong> · 9 screens</summary>

| Open registration | Full | Deadline passed |
| :---: | :---: | :---: |
| <img src="docs/screens/details.png" width="238" alt="Open registration"> | <img src="docs/screens/full.png" width="238" alt="Full"> | <img src="docs/screens/closed.png" width="238" alt="Deadline passed"> |

| Last seat taken | Saved despite timeout | Already registered |
| :---: | :---: | :---: |
| <img src="docs/screens/sold-out.png" width="238" alt="Last seat taken"> | <img src="docs/screens/recovered.png" width="238" alt="Saved despite timeout"> | <img src="docs/screens/reserved.png" width="238" alt="Already registered"> |

| My Events | Personal QR pass | Details unavailable |
| :---: | :---: | :---: |
| <img src="docs/screens/passes.png" width="238" alt="My Events"> | <img src="docs/screens/pass.png" width="238" alt="Personal QR pass"> | <img src="docs/screens/detail-error.png" width="238" alt="Details unavailable"> |

</details>

<details>
<summary><strong>Drafts and publication</strong> · 11 screens</summary>

| No managed events | Manage Events | New draft |
| :---: | :---: | :---: |
| <img src="docs/screens/no-events.png" width="238" alt="No managed events"> | <img src="docs/screens/manage.png" width="238" alt="Manage Events"> | <img src="docs/screens/create.png" width="238" alt="New draft"> |

| Missing title | Discard draft prompt | Edit details |
| :---: | :---: | :---: |
| <img src="docs/screens/draft-error.png" width="238" alt="Missing title"> | <img src="docs/screens/discard-confirm.png" width="238" alt="Discard draft prompt"> | <img src="docs/screens/edit.png" width="238" alt="Edit details"> |

| Date picker | Time picker | Review schedule |
| :---: | :---: | :---: |
| <img src="docs/screens/calendar.png" width="238" alt="Date picker"> | <img src="docs/screens/time.png" width="238" alt="Time picker"> | <img src="docs/screens/review.png" width="238" alt="Review schedule"> |

| Confirm publication | Rejected schedule |
| :---: | :---: |
| <img src="docs/screens/publish-confirm.png" width="238" alt="Confirm publication"> | <img src="docs/screens/publish-error.png" width="238" alt="Rejected schedule"> |

</details>

<details>
<summary><strong>Attendance and manual lookup</strong> · 8 screens</summary>

| Empty roster | Attendance summary | No match |
| :---: | :---: | :---: |
| <img src="docs/screens/zero.png" width="238" alt="Empty roster"> | <img src="docs/screens/roster.png" width="238" alt="Attendance summary"> | <img src="docs/screens/no-match.png" width="238" alt="No match"> |

| Matching names | Reference search | Early check-in notice |
| :---: | :---: | :---: |
| <img src="docs/screens/names.png" width="238" alt="Matching names"> | <img src="docs/screens/lookup.png" width="238" alt="Reference search"> | <img src="docs/screens/checkin-warning.png" width="238" alt="Early check-in notice"> |

| Confirm identity | Manual admission |
| :---: | :---: |
| <img src="docs/screens/confirm.png" width="238" alt="Confirm identity"> | <img src="docs/screens/manual.png" width="238" alt="Manual admission"> |

</details>

<details>
<summary><strong>Scan and resolve</strong> · 8 screens</summary>

| Simulated preview | Permission denied | First admission |
| :---: | :---: | :---: |
| <img src="docs/screens/camera.png" width="238" alt="Simulated preview"> | <img src="docs/screens/denied.png" width="238" alt="Permission denied"> | <img src="docs/screens/accepted.png" width="238" alt="First admission"> |

| Repeat scan | Wrong event | Window closed |
| :---: | :---: | :---: |
| <img src="docs/screens/already_admitted.png" width="238" alt="Repeat scan"> | <img src="docs/screens/invalid_for_event.png" width="238" alt="Wrong event"> | <img src="docs/screens/window_closed.png" width="238" alt="Window closed"> |

| Access denied | Pending confirmation |
| :---: | :---: |
| <img src="docs/screens/unauthorized.png" width="238" alt="Access denied"> | <img src="docs/screens/pending.png" width="238" alt="Pending confirmation"> |

</details>

## Run the app

From `flutter_application`, start an Android device or emulator and run the following commands. The [repository guide](../README.md#run-the-project) includes the Laravel setup and organizer approval steps.

```sh
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

### API configuration

| Target | Value for `API_BASE_URL` |
| --- | --- |
| Android emulator with Artisan | `http://10.0.2.2:8000/api/v1` |
| Android emulator with the XAMPP alias | `http://10.0.2.2/event-attendance/api/v1` |
| Hosted API | `https://event-desk.wasmer.app/api/v1` |
| Physical device or release | A reachable HTTPS URL ending in `/api/v1` |

The [client](lib/api.dart) defaults to the Wasmer API at `https://event-desk.wasmer.app/api/v1`. During configuration, this endpoint returned JSON HTTP 500 from `GET /events`. Check the Wasmer deployment logs and confirm the database migrations have completed before using registration or sign-in.

```sh
flutter build apk --release
```

To override the API URL for another deployment, pass `--dart-define=API_BASE_URL=https://your-host.example/api/v1`.

## Tests

```sh
flutter analyze
flutter test
```

The [interaction tests](test/attendance_test.dart) check filter preservation and retrying the same booking after a lost admission response. The [gallery tests](test/gallery_test.dart) navigate the production screens, including the Profile tab and confirmation dialogs, check disabled reservation buttons, recover from failed requests, and verify that two camera callbacks trigger one submission. The [profile tests](test/profile_test.dart), [pop-up tests](test/popups_test.dart), and [UI essentials tests](test/ui_essentials_test.dart) cover account summaries, check-in window warnings, accessibility scaling, and formatting guards.

### Refresh screenshots

Run this from `flutter_application` with a Flutter SDK that includes the Roboto fonts under `engine/src/flutter/txt/third_party/fonts` (and `bin/cache/artifacts/material_fonts/roboto-bold.ttf` when present). The test loads Material icons from the app bundle.

```sh
flutter test --dart-define=CAPTURE=true test/gallery_test.dart
```

The capture flag writes [the PNG files](docs/screens/). Ordinary test runs leave the gallery untouched. Review the changed images alongside the UI changes.

### Physical device checks

Use two Android phones and a staging event. Display a pass on one phone, scan it on the other, and scan again to verify the original admission time. Deny camera access and confirm the same booking through manual lookup. Refresh the roster and check that it counts one arrival. Repeat with another event’s pass to verify rejection.
