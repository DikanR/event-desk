[← Event Desk](../README.md) · [Flutter app](../flutter_application/README.md) · [Screen gallery](../flutter_application/README.md#mobile-gallery)

<img src="../flutter_application/docs/event-desk.png" width="80" align="right" alt="Event Desk app icon">

# Event Desk REST API

Laravel owns the seat count, issues personal passes and records the first admission for each registration. The Android app uses the same check-in endpoint for QR scans and confirmed roster matches.

| Reserve a seat | Retrieve a pass | Reconcile attendance |
| :---: | :---: | :---: |
| <img src="../flutter_application/docs/screens/details.png" width="220" alt="Event availability"> | <img src="../flutter_application/docs/screens/pass.png" width="220" alt="Sample QR pass"> | <img src="../flutter_application/docs/screens/roster.png" width="220" alt="Organizer roster and turnout"> |
| `POST /events/{id}/registrations` | `GET /me/registrations/{id}` | `GET /organizer/events/{id}/summary` |

*Examples from the Flutter test gallery use fictional data. Paths below are relative to `/api/v1`.*

Laravel 12 serves JSON under `/api/v1`. On this XAMPP installation the base URL is `http://localhost/event-attendance/api/v1`. Apache serves only Laravel's `public` directory. XAMPP's MariaDB uses Laravel's `mysql` connection and InnoDB tables.

## Local setup

In `web-api`, run `composer install`, copy `.env.example` to `.env` on a new installation, and run `php artisan key:generate` once. Keep that key across restarts and restores because it protects stored passes. Create the database `event_attendance`, set the MySQL host and credentials in `.env`, then run `php artisan migrate`. For development without an Apache mapping, run `php artisan serve` and use `http://127.0.0.1:8000/api/v1`.

Use JSON request bodies and `Accept: application/json`. For protected calls, send `Authorization: Bearer <token>`. The Android emulator reaches the host Apache server at `http://10.0.2.2/event-attendance/api/v1`. Use HTTPS for a pilot deployment.

## Accounts and discovery

| Method | Path | Input or response |
| --- | --- | --- |
| POST | /auth/register | Send name, email, password (at least 8 characters). Returns user and token, HTTP 201. |
| POST | /auth/login | Send email and password. Returns user and a new token. |
| POST | /auth/logout | Revokes the current token, HTTP 204. |
| GET | /events | Upcoming published events ordered by start time. Optional search, type, and page query parameters. |
| GET | /events/{event} | Published event details, local times, remaining seats and availability. |
| POST | /events/{event}/registrations | Reserve with the caller's token. Returns a pass (201), the original pass on retry (200), or a 409 with message event_full or registration_closed. |
| GET | /me/registrations | Paginated personal passes with event details. |
| GET | /me/registrations/{registration} | One personal pass. Render qr_payload as a QR code. |

## Organizer operations

During sign-up, choose the Organizer account type to receive organizer access immediately. Attendee accounts cannot manage events. All paths below start with `/organizer/events` and require an organizer's token. Event-specific calls require ownership.

| Method | Suffix | Purpose |
| --- | --- | --- |
| GET | / | List the organizer's drafts and published events. |
| POST | / | Create a draft from an empty or partial JSON object. |
| GET | /{event} | Read the event and availability. |
| PATCH | /{event} | Update draft fields. |
| POST | /{event}/publish | Validate all fields and publish. |
| GET | /{event}/roster | Paginate bookings with masked email, admission time and method. Optional search by name or booking reference. |
| POST | /{event}/check-ins | Send a QR payload or a manually confirmed registration ID. |
| GET | /{event}/summary | Registered, checked_in, yet_to_arrive and turnout (fraction, null for an empty event). |

Example draft body (types are conference, seminar and workshop). Supply timestamps with an explicit UTC offset or Z. The API stores them in UTC. Registration closes at the earlier of the deadline and event start. The admission window includes its opening instant and ends at its closing instant.

```json
{
  "type": "workshop",
  "title": "Mobile development workshop",
  "description": "Build a Flutter app in the campus lab.",
  "venue": "Lab A",
  "timezone": "Asia/Makassar",
  "starts_at": "2027-03-12T09:00:00+08:00",
  "ends_at": "2027-03-12T12:00:00+08:00",
  "registration_deadline": "2027-03-11T18:00:00+08:00",
  "check_in_opens_at": "2027-03-12T08:30:00+08:00",
  "check_in_closes_at": "2027-03-12T10:00:00+08:00",
  "capacity": 50
}
```

For scanning, send `{"method":"qr","qr_payload":"<pass>"}`. After confirming a roster match, send `{"method":"manual","registration_id":42}`. The response's `outcome` is `accepted` (201), `already_admitted` (200 with original method and UTC time), `invalid_for_event` (404), or `window_closed` (409). Access errors return 401 or 403, and validation errors return 422. Successful lists contain `data`, pagination counts, and navigation URLs.

Run `php artisan test` for the in-memory feature suite. The application writes structured API latency, status and check-in outcome metrics to the configured Laravel log.
