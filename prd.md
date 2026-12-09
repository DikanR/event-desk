# Product Requirements Document: Event Attendance System

## Product Overview

**Product Vision:** An attendee can find a conference, seminar, or workshop, reserve a seat, and show a personal QR pass at the door using one Flutter app. In the same app, an organizer can publish an event, check people in, and see how many registered attendees arrived.

**Target Users:** Attendees at free, in-person conferences, seminars, and workshops and the organizers responsible for registration and entry.

**Business Objectives:** Replace the separate sign-up form and door spreadsheet with one roster. Give attendees a clear reservation status and organizers an attendance count they can use as soon as the doors close.

**Success Metrics:** Proposed pilot targets are at least 9 of 10 first-time participants retrieving their pass unaided within one minute of opening the app, a median door transaction of 10 seconds or less from presenting a readable pass to seeing confirmation, and an exact match between confirmed admissions and an independent count in a controlled rehearsal.

## User Personas

### Persona 1: Rani, event attendee

- **Demographics:** Illustrative persona. A university student who uses mobile apps daily and attends campus seminars and practical workshops.
- **Goals:** Check the date and venue before committing, secure one seat, and find the pass quickly in the entrance queue.
- **Pain Points:** A submitted form can leave her unsure whether a seat is reserved. Searching old messages for a ticket slows down entry.
- **User Journey:** Filter upcoming events by type, open the details, sign in to register, then reopen the pass from My Events on event day.

### Persona 2: Bayu, event organizer

- **Demographics:** Illustrative persona. A student committee coordinator familiar with spreadsheets who runs the entrance desk with a phone.
- **Goals:** Publish accurate event details, stay within capacity, admit registered attendees, and report turnout.
- **Pain Points:** Two desks using separate lists can admit the same pass twice. A damaged screen can hold up the queue even when the person has a reservation.
- **User Journey:** Create and publish an event, open its roster, scan or look up arrivals, then review the final count.

## Feature Requirements

| Feature | Description | User Stories | Priority | Acceptance Criteria | Dependencies |
|---------|-------------|--------------|----------|---------------------|--------------|
| Accounts and access | Public browsing, attendee accounts, and approved organizers. | As an attendee, I want my passes to follow my account. As an organizer, I want access to the events I run. | Must | Email sign-up creates an attendee. Signing in restores access to that person's registrations. Only approved organizers can publish. Each organizer can manage only their own events. | Laravel authentication and event ownership |
| Event publishing | Create a draft and open it for registration. | As an organizer, I want to check the details before anyone can reserve a seat. | Must | Publication requires exactly one event type (Conference, Seminar, or Workshop), a title, description, venue, time zone, start and end times, registration deadline, positive capacity, and check-in window. End follows start, registration closes by check-in opening, and check-in closes by event end. Drafts appear only to their owner. | Organizer access |
| Discovery | Browse upcoming published events, search by title, and filter by type. | As an attendee, I want to know where an event takes place and whether I can still join. | Must | Explore initially shows all three types, soonest first. Selecting a type limits results to that type and preserves the title search. Show the type on each listing and detail screen. Details show local date, time zone, venue, and availability. Full and closed events remain visible until they start, with registration disabled. An empty search offers a way back to the list. | Published events |
| Registration and pass | Reserve one seat and issue a personal pass. | As an attendee, I want to know my seat is confirmed and where to find my QR code. | Must | A successful reservation appears in My Events with the event title, type, QR, and booking reference. Each event has its own seat allocation and pass. Repeated requests return the existing reservation. When two people request the final seat, exactly one succeeds. A late request returns registration closed. | Account, capacity, registration deadline |
| QR check-in | Scan an attendee's pass within the selected event. | As an organizer, I want to know immediately whether I can admit this person. | Must | Show confirmation only after Laravel records the first admission. A repeat returns the original admission time. Unknown passes, passes for another event, and attempts outside the window leave the count unchanged. Two simultaneous scans produce one admission. | ML Kit, camera access, online API, registration |
| Manual check-in | Search the event roster when a pass cannot be read. | As an organizer, I want to find the correct booking even if the attendee's phone is unavailable. | Must | Search by name or booking reference. Show a masked email to distinguish matching names. Confirm the selected booking before admission. Apply the same ownership, time, and duplicate checks as a scan and record the method. | Authorized roster and check-in service |
| Attendance summary | Show registered, checked in, and yet to arrive. | As an organizer, I want to reconcile turnout before handing over the event report. | Must | After refresh, totals match the event roster. Yet to arrive equals registered minus unique check-ins. Each admitted row shows server time and entry method. An empty roster shows zeros. | Registration and check-in records |

## User Flows

### Flow 1: Discover an event and retrieve a pass

1. Rani opens Explore, filters by Workshop, and searches for a mobile development workshop. She checks its date, venue, and remaining availability.
2. She taps Register. If prompted to sign in or create an account, she returns to the same event afterward.
3. On confirmation, she opens her pass. On event day she goes directly to My Events, selects the event, and presents the QR.
   - If a seat sells out while she signs in, the app shows Full and offers a return to Explore.
   - If confirmation times out, reopening the event checks her existing reservation before offering another attempt.

### Flow 2: Publish an event and admit an attendee

1. Bayu creates a draft, chooses Seminar for a guest lecture, reviews the venue, schedule, windows, and capacity, then publishes it. He can see the registration count as people sign up.
2. At the entrance, he selects the event and taps Scan. The scanner keeps the event title visible. ML Kit reads the QR on the device and Flutter sends its value to Laravel for validation.
3. The app shows the attendee's name and confirmation after the server accepts the check-in. Bayu advances to the next person and can refresh the roster at any time.
   - If camera access is denied or the QR is unreadable, he opens roster lookup and confirms the matching booking with the attendee.
   - If the pass was used, the app shows its first admission time. If the connection drops, the app shows that confirmation is pending and offers a retry. The retry resolves the original result even if the server had already saved it.

## Non-Functional Requirements

### Performance

- **Load Time:** Open the event list and an existing pass within two seconds at the 95th percentile on the pilot venue network with a signed-in account.
- **Concurrent Users:** Rehearse with 100 browsing or registering users and two scanning devices against a 500-person roster.
- **Response Time:** At that load, 95% of decoded scans should show the server decision within two seconds. Measure camera acquisition separately.

### Security

- **Authentication:** Use email and password, hashed passwords, securely stored mobile access tokens, and token revocation at sign-out.
- **Authorization:** Laravel checks the requester and event on every write and roster read. Attendees can read only their own passes. A designated operator grants organizer privileges before the pilot.
- **Data Protection:** Use HTTPS and an opaque, unpredictable pass value. Exclude names and emails from QR payloads. Redact raw QR values and access tokens from logs. Restrict identifiable rosters to the owning organizer and agree a retention period before the pilot.

### Compatibility

- **Devices:** Proposed first release targets Android camera phones. Verify scanning on at least two physical devices from the pilot inventory, including its oldest supported phone.
- **Browsers:** All attendee and organizer screens run in Flutter mobile. Laravel exposes a JSON API only.
- **Screen Sizes:** Support portrait widths from 320 to 600 logical pixels. Keep the full QR visible and allow event details and rosters to scroll.

### Accessibility

- **Compliance Level:** Target applicable WCAG 2.2 AA criteria for the mobile workflows.
- **Specific Requirements:** Label controls for TalkBack, announce scan outcomes in text and speech, support 200% text scaling, and provide 48 logical pixel touch targets. Offer manual lookup wherever scanning is available.

## Technical Specifications

### Frontend

- **Technology Stack:** Use the existing Flutter/Dart project in `flutter_application`. Render the issued pass as a QR. On the organizer's phone, use a Flutter integration with Google ML Kit Barcode Scanning configured for QR only. Camera frames stay on the device. [Google ML Kit barcode scanning](https://developers.google.com/ml-kit/vision/barcode-scanning)
- **Design System:** Use Material components. Provide Explore and My Events for attendees and Manage Events for organizers. Pair each admission result with text, an icon, and a next action.
- **Responsive Design:** Prioritize one-handed scanning. Pause detection after reading a pass until the organizer acknowledges the result, so a stationary code does not trigger repeated submissions.

### Backend

- **Technology Stack:** Use the existing PHP/Laravel 12 application in `web-api` for authentication, registration, admission decisions, and reporting.
- **API Requirements:** Version the JSON API under `/api/v1`. Return the event type in list and detail responses. Support an optional type filter on the list and reject unsupported type values on publish. Expose public event browsing, authenticated registration and pass retrieval, and owner-only publishing, roster, check-in, and summary operations. Both entry methods use the same admission rules. Return distinct outcomes for accepted, already admitted, invalid for this event, window closed, and unauthorized.
- **Database:** Use MySQL with InnoDB for the pilot. Local development uses the MySQL-compatible database service bundled with XAMPP. A user can own many events. Each published event has one required type drawn from conference, seminar, and workshop. Capacity, registration, and attendance belong to the individual event. A registration links one attendee to one event with a unique pair constraint. A check-in belongs to one registration with a unique constraint and records organizer, method, and server timestamp. Allocate seats atomically. Use server time for deadlines and store instants in UTC for display in the event time zone.

### Infrastructure

- **Hosting:** One HTTPS Laravel service and a backed-up relational database for the pilot. Distribute the Flutter build to pilot phones before the rehearsal.
- **Scaling:** Paginate event and roster lists, index registrations by event, and verify seat allocation and check-in uniqueness with concurrent requests.
- **CI/CD:** Before a pilot release, run Flutter analysis and tests, Laravel API tests, and a physical-device scan rehearsal against staging. Verify a database restore before collecting live registrations.

## Analytics & Monitoring

- **Key Metrics:** Track registrations per event, unique admissions, turnout as admissions divided by registrations, first-pass retrieval task time, and time to confirm a scan. Show turnout as unavailable for zero registrations.
- **Events:** Record registration confirmation, pass opened, and check-in outcome with event ID, method, duration, and result. Measure the end-to-end door transaction with an observer during rehearsal.
- **Dashboards:** The organizer sees counts and individual attendance for their event in Flutter. The pilot operator uses aggregate service metrics to inspect latency, failures, and retry rates.
- **Alerting:** During a check-in window, alert the pilot operator after three consecutive server failures or five minutes with check-in response time above the two-second target at the 95th percentile.

## Release Planning

### MVP (v1.0)

- **Features:** Publishing and discovery for conferences, seminars, and workshops, free registration, personal QR passes, online organizer scanning, manual lookup, and attendance totals. The pilot has attendee and organizer roles. A preapproved organizer account covers event administration.
- **Timeline:** Proposed six weeks from kickoff. Weeks 1–2 cover accounts, publishing, and discovery. Weeks 3–4 cover reservations, passes, and check-in. Week 5 covers roster reconciliation and concurrent-entry testing. Week 6 covers the venue rehearsal and a pilot event.
- **Success Criteria:** Meet the three pilot targets in Product Overview. Rehearse publishing, type filtering, registration, and QR admission for one event of each type. Register the same attendee for all three and verify that checking into one changes only its roster. Demonstrate final-seat contention, simultaneous scans, a lost confirmation response, denied camera permission, and cross-event access checks before opening registration.

### Future Releases

- **v1.1:** In the first month after pilot feedback, prioritize attendee cancellation and seat release if organizers report unused reservations.
- **v1.2:** In the following term, consider delegated door staff and an iOS pilot, subject to organizer demand and available test devices.
- **v2.0:** After a second pilot, evaluate session-level attendance and offline admission. Offline admission requires an agreed procedure for conflicting scans across disconnected devices.

## Open Questions & Assumptions

- **Question 1:** Which campus contact approves organizer accounts and sets the retention period for identifiable attendance records?
- **Question 2:** Do the pilot venue and attendee device mix support an Android-first, online check-in flow? Confirm at the entrance during a rehearsal.
- **Assumption 1:** Each listing represents a standalone conference, seminar, or workshop. Pilot events are free, use a fixed capacity, and count attendance once per event. A check-in records arrival only. Session participation and time spent at the venue require different evidence.
- **Assumption 2:** Each attendee books one seat for themselves. A valid pass can be copied, so scanning establishes first use of the booking. An organizer can compare the returned name with the person presenting it if identity matters.

## Appendix

### Competitive Analysis

- **Competitor 1:** pretixSCAN gives door staff distinct results for a valid pass, a previously used pass, and a rejected pass. Its documentation identifies a multi-device duplicate-entry risk during offline operation. This informs the pilot's online admission decision and first-admission timestamp. [pretixSCAN Android guide](https://docs.pretix.eu/guides/pretixscan/android/)
- **Competitor 2:** Eventbrite Organizer combines QR scanning and manual attendee lookup with broader event-day features, including ticket sales. For free events, scanning and lookup cover the relevant door tasks within one Flutter app. [Eventbrite check-in app](https://www.eventbrite.com/features/check-in-app/)

### User Research Findings

- **Finding 1:** Desk research identified name lookup as a documented fallback for attendees who cannot present a ticket. Validate the proposed flow by asking a pilot organizer to distinguish two attendees with the same name. [Eventbrite attendee check-in guidance](https://www.eventbrite.com/help/en-us/articles/308105/how-can-i-prevent-attendees-from-sharing-the-same-ticket/)
- **Finding 2:** The pretix guide identifies glare and phone brightness as causes of difficult scans. Test screen-to-camera scanning under the venue's actual lighting. Both findings come from product documentation. Direct attendee and organizer observations are pending. [pretixSCAN scanning guidance](https://docs.pretix.eu/guides/pretixscan/android/)

### AI Conversation Insights

- **Conversation 1:** December 5, 2026, Codex. The project brief established Flutter as the attendee and organizer interface, Laravel as the API, and Google ML Kit as the QR reader.
- **Conversation 2:** December 5, 2026, Codex. The follow-up brief expanded the MVP to all three event types. Each uses the same event-level registration and admission flow.
- **AI-Generated Edge Cases:** Two attendees request the final seat, two phones scan a pass together, a response is lost after admission, and two attendees share a name.
- **AI-Suggested Improvements:** Keep manual and QR admissions on the same roster. Show the first admission time when a pass is presented twice so the organizer can resolve the case at the door.

### Glossary

- **Event type:** The format an organizer selects when publishing. A conference generally brings together multiple talks or sessions, a seminar centers on a focused presentation or discussion, and a workshop centers on hands-on practice.
- **Registration:** A confirmed seat reservation tied to one attendee and one event. It makes a personal QR pass available.
- **Check-in:** The first server-confirmed arrival for a registration, recorded through a QR scan or manual lookup.
