# Event Desk

Android Flutter client for the event attendance API. Explore is public. Sign in to reserve a seat or open a QR pass from My Events. Approved organizers see Manage, where they can publish drafts, scan passes, search the roster, and review attendance.

## Run locally

Start the Laravel service and database as described in [the API setup](../web-api/README.md). From this directory, run:

```sh
flutter pub get
flutter run
```

Debug builds default to the Android emulator address for the project's XAMPP Apache mapping. For a different server, supply the complete API base URL, including the version. A physical phone needs a server address reachable from the phone.

```sh
flutter run --dart-define=API_BASE_URL=https://your-host.example/api/v1
flutter build apk --release --dart-define=API_BASE_URL=https://your-host.example/api/v1
```

Release builds require HTTPS. To test organizer access, approve the attendee account with the Laravel operator command documented in the API setup, then sign in again. Allow camera access for QR scanning, or use roster lookup at the same event desk.

## Verify

Run `flutter analyze` and `flutter test` in this directory. Rehearse QR scanning on physical Android phones against staging before pilot use.
