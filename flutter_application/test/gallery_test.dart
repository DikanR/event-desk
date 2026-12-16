import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application/api.dart';
import 'package:flutter_application/main.dart';
import 'package:flutter_application/entry.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:timezone/data/latest.dart' as tz;

const export = bool.fromEnvironment('CAPTURE');
const workshop = {
  'id': 1,
  'title': 'Flutter Studio',
  'type': 'workshop',
  'venue': 'Design Lab, Makassar',
  'description': 'Build your first Flutter screen, connect it to an API and test it on a phone. Bring a laptop with Flutter installed.',
  'timezone': 'Asia/Makassar',
  'starts_at': '2027-03-12T01:00:00Z',
  'ends_at': '2027-03-12T04:00:00Z',
  'registration_deadline': '2027-03-11T10:00:00Z',
  'check_in_opens_at': '2027-03-12T00:30:00Z',
  'check_in_closes_at': '2027-03-12T02:00:00Z',
  'published_at': '2027-02-01T00:00:00Z',
  'capacity': 20,
  'registrations_count': 3,
  'remaining_seats': 17,
  'availability': 'open',
};
final events = [
  workshop,
  {
    ...workshop,
    'id': 2,
    'title': 'Open Data Summit',
    'venue': 'Main Auditorium',
    'type': 'conference',
    'availability': 'full',
    'remaining_seats': 0,
    'registrations_count': 20,
    'starts_at': '2027-03-15T02:00:00Z',
    'ends_at': '2027-03-15T07:00:00Z',
    'description': 'Meet the teams building public data tools.',
  },
  {
    ...workshop,
    'id': 3,
    'title': 'Design for Everyone',
    'venue': 'Library Hall',
    'type': 'seminar',
    'availability': 'closed',
    'starts_at': '2027-03-18T06:00:00Z',
    'ends_at': '2027-03-18T08:00:00Z',
    'description': 'Explore accessible design with campus researchers.',
  },
];
const booking = {
  'id': 42,
  'event': workshop,
  'booking_reference': 'A37B82FE41D906CA',
  'qr_payload': 'DEMO-EVENT-DESK-0123456789-INVALID-FOR-ADMISSION',
};
const roster = [
  {
    'id': 42,
    'name': 'Rani Putri',
    'masked_email': 'r***@example.org',
    'booking_reference': 'A37B82FE41D906CA',
  },
  {
    'id': 43,
    'name': 'Rani Putri',
    'masked_email': 'p***@example.net',
    'booking_reference': 'C045E7B6D4819FE3',
    'admitted_at': '2027-03-12T00:38:00Z',
    'method': 'qr',
  },
  {
    'id': 44,
    'name': 'Yusuf Ali',
    'masked_email': 'y***@example.org',
    'booking_reference': 'D7854392AEC7F860',
    'admitted_at': '2027-03-12T00:41:00Z',
    'method': 'manual',
  },
];

class GalleryApi extends AttendanceApi {
  bool empty = false,
      booked = false,
      offline = false,
      denyLogin = false,
      full = false,
      profileError = false;
  String outcome = 'accepted';
  Json draft = {
    ...workshop,
    'id': 4,
    'title': 'Mobile Prototyping',
    'published_at': null,
    'availability': 'draft',
    'registrations_count': 0,
  };
  final entries = <Json>[];
  late final loading = Completer<Json>();
  bool wait = false;
  void login({bool organizer = false, String? name, String? email}) {
    session = {
      'user': {
        'id': organizer ? 2 : 1,
        'name': name ?? (organizer ? 'Event Host' : 'Rani Putri'),
        'email': email ?? (organizer ? 'host@example.org' : 'rani@example.org'),
        'is_organizer': organizer,
      },
    };
    notifyListeners();
  }

  @override
  Future<void> restore() async {
    if (restoreFails) throw ApiError('Storage unavailable');
  }

  bool restoreFails = false;
  bool paginated = false;
  bool rejectPublish = false;
  bool loseConfirmation = false;
  @override
  Future<void> logout() async {
    session = null;
    notifyListeners();
  }

  @override
  Future<void> authenticate(bool register, Json fields) async {
    if (denyLogin) throw ApiError('Invalid credentials.');
    login(
      organizer: fields['account_type'] == 'organizer',
      name: fields['name'] as String?,
      email: fields['email'] as String?,
    );
  }

  @override
  Future<Json> call(
    String path, {
    String method = 'GET',
    Json? body,
    Map<String, String>? query,
  }) async {
    final term = query?['search']?.toLowerCase() ?? '';
    Json page(Iterable rows) => {
      'data': empty ? [] : rows.toList(),
      'last_page': 1,
    };
    if (offline) {
      throw ApiError('Check your connection and try again.', uncertain: true);
    }
    if (path == 'events') {
      if (paginated) {
        return {
          'data': query?['page'] == '2'
              ? events.skip(2).toList()
              : events.take(2).toList(),
          'last_page': 2,
        };
      }
      if (wait) return loading.future;
      return page(
        events.where(
          (e) =>
              (query?['type'] == null || query?['type'] == e['type']) &&
              e['title'].toString().toLowerCase().contains(term),
        ),
      );
    }
    if (path == 'me/registrations') {
      if (profileError) {
        throw ApiError('Check your connection and try again.', uncertain: true);
      }
      return page(booked ? [booking] : []);
    }
    if (path == 'me/registrations/42') return booking;
    if (path == 'events/1/registrations') {
      if (full) throw ApiError('This event is full.');
      booked = true;
      if (loseConfirmation) {
        throw ApiError('Connection timed out. Please retry.', uncertain: true);
      }
      return booking;
    }
    if (path.startsWith('events/')) {
      return full
          ? {...workshop, 'availability': 'full'}
          : events[int.parse(path.split('/').last) - 1];
    }
    if (path == 'organizer/events') {
      if (profileError) {
        throw ApiError('Check your connection and try again.', uncertain: true);
      }
      if (method == 'POST') {
        draft = {...draft, ...body!};
        return draft;
      }
      return page([draft, workshop]);
    }
    if (path.endsWith('/publish')) {
      if (rejectPublish) {
        throw ApiError(
          'Check the event dates, registration deadline and check-in window.',
        );
      }
      return {
        ...draft,
        'published_at': workshop['published_at'],
        'availability': 'open',
      };
    }
    if (path == 'organizer/events/4') {
      if (body != null) {
        draft = {...draft, ...body};
        if (draft['capacity'] is String) {
          draft['capacity'] =
              int.tryParse(draft['capacity'] as String) ?? draft['capacity'];
        }
      }
      return draft;
    }
    if (path.endsWith('/summary')) {
      return {
        'registered': empty ? 0 : 3,
        'checked_in': empty ? 0 : 2,
        'yet_to_arrive': empty ? 0 : 1,
        'turnout': empty ? null : 2 / 3,
      };
    }
    if (path.endsWith('/roster')) {
      return page(
        roster.where(
          (r) =>
              r['name'].toString().toLowerCase().contains(term) ||
              r['booking_reference'].toString().toLowerCase() == term,
        ),
      );
    }
    if (path.endsWith('/check-ins')) {
      entries.add(body!);
      if (outcome == 'pending') {
        throw ApiError('Connection lost.', uncertain: true);
      }
      if (outcome == 'unauthorized') {
        throw ApiError('Access denied. Check your account.');
      }
      return {
        'outcome': outcome,
        if (['accepted', 'already_admitted'].contains(outcome)) ...{
          'name': 'Rani Putri',
          'method': body['method'],
          'admitted_at': '2027-03-12T00:45:00Z',
        },
      };
    }
    throw StateError('Unexpected request $path');
  }
}

class TestCamera extends MobileScannerPlatform {
  bool denied = false;
  @override
  Stream<BarcodeCapture?> get barcodesStream => const Stream.empty();
  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();
  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();
  @override
  Future<void> dispose() async {}
  @override
  Future<void> stop() async {}
  @override
  Future<void> updateScanWindow(Rect? window) async {}
  @override
  Widget buildCameraView() => const ColoredBox(
    color: Colors.black,
    child: Center(
      child: Text('Simulated camera', style: TextStyle(color: Colors.white)),
    ),
  );
  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) async {
    if (denied) {
      throw const MobileScannerException(
        errorCode: MobileScannerErrorCode.permissionDenied,
      );
    }
    return const MobileScannerViewAttributes(
      cameraDirection: CameraFacing.back,
      currentTorchMode: TorchState.off,
      size: Size(390, 844),
    );
  }
}

Future<void> fonts() async {
  if (!export) return;
  final root = Platform.environment['FLUTTER_ROOT']!;
  final font = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium']) {
    final file = File(
      '$root/engine/src/flutter/txt/third_party/fonts/Roboto-$weight.ttf',
    );
    font.addFont(file.readAsBytes().then((b) => ByteData.sublistView(b)));
  }
  final bold = File('$root/bin/cache/artifacts/material_fonts/roboto-bold.ttf');
  if (bold.existsSync()) {
    font.addFont(bold.readAsBytes().then((b) => ByteData.sublistView(b)));
  }
  await font.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    tz.initializeTimeZones();
    await fonts();
  });
  late GalleryApi api;
  late WidgetTester tester;
  final boundary = GlobalKey();
  Future<void> start(
    WidgetTester t, {
    bool organizer = false,
    bool signed = false,
  }) async {
    tester = t;
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.reset);
    if (signed || organizer) api.login(organizer: organizer);
    await t.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MainApp(api: api),
      ),
    );
    if (api.wait) {
      await t.pump(const Duration(milliseconds: 100));
    } else {
      await t.pumpAndSettle();
    }
  }

  Future<void> shot(String name, String label) async {
    expect(find.textContaining(label), findsWidgets, reason: name);
    expect(tester.takeException(), isNull);
    if (!export) return;
    await tester.runAsync(() async {
      final box =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('docs/screens/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    });
  }

  Future<void> tap(String label) async {
    final action = find.widgetWithText(FilledButton, label);
    final chip = find.widgetWithText(ChoiceChip, label);
    final target = action.evaluate().isNotEmpty
        ? action
        : chip.evaluate().isNotEmpty
        ? chip
        : find.text(label).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> search(String value) async {
    await tester.enterText(find.byType(TextField), value);
    await tester.pump(const Duration(milliseconds: 350));
    tester.testTextInput.hide();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  Future<void> back() async {
    await tester.pageBack();
    await tester.pumpAndSettle();
  }

  setUp(() {
    api = GalleryApi();
  });
  testWidgets('New organizer registration receives the organizer navigation', (
    t,
  ) async {
    await start(t);
    await t.tap(find.byTooltip('Sign in'));
    await t.pumpAndSettle();
    await tap('Create an attendee account');
    await t.enterText(find.byType(TextField).first, 'Event Host');
    await t.enterText(find.byType(TextField).at(1), 'host@example.org');
    await t.enterText(find.byType(TextField).last, 'example123');
    await tap('Organizer');
    await tap('Create account');
    expect(find.text('Manage'), findsOneWidget);
  });
  testWidgets('Restore failure, paging in both directions and sign-out', (
    t,
  ) async {
    api.restoreFails = true;
    api.paginated = true;
    await start(t, organizer: true);
    await shot('session', 'Unable to restore');
    api.restoreFails = false;
    await tap('Try again');
    await shot('page-one', 'Page 1 of 2');
    await t.tap(find.byTooltip('Next page'));
    await t.pumpAndSettle();
    await shot('page-two', 'Page 2 of 2');
    expect(find.text('Design for Everyone'), findsOneWidget);
    await t.tap(find.byTooltip('Previous page'));
    await t.pumpAndSettle();
    expect(find.text('Page 1 of 2'), findsOneWidget);
    await t.tap(find.byTooltip('Sign out'));
    await t.pumpAndSettle();
    expect(find.text('Manage'), findsNothing);
    expect(find.byTooltip('Sign in'), findsOneWidget);
  });
  testWidgets('A saved reservation survives a lost response', (t) async {
    api.loseConfirmation = true;
    await start(t, signed: true);
    await tap('Flutter Studio');
    await tap('Reserve a seat');
    await shot('recovered', 'Open my pass');
    await tap('Open my pass');
    expect(find.text('Reservation confirmed'), findsOneWidget);
  });
  testWidgets('Retry event details after losing the connection', (t) async {
    await start(t);
    api.offline = true;
    await tap('Flutter Studio');
    await shot('detail-error', 'Try again');
    api.offline = false;
    await tap('Try again');
    expect(find.text('Reserve a seat'), findsOneWidget);
  });
  testWidgets('Discovery, filters, reset and unavailable seats', (t) async {
    await start(t);
    await shot('explore', 'Flutter Studio');
    for (final type in ['Conference', 'Seminar', 'Workshop']) {
      await tap(type);
      await shot(type.toLowerCase(), switch (type) {
        'Conference' => 'Open Data Summit',
        'Seminar' => 'Design for Everyone',
        _ => 'Flutter Studio',
      });
    }
    await search('Ocean');
    await shot('no-results', 'Show all events');
    await tap('Show all events');
    for (final e in events.skip(1)) {
      await tap(e['title'] as String);
      await shot(e['availability'] as String, 'Back to Explore');
      expect(
        t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tap('Back to Explore');
    }
  });
  testWidgets('Loading, empty list, network failure and recovery', (t) async {
    api.wait = true;
    await start(t);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await t.pump(const Duration(milliseconds: 550));
    await shot('loading', 'Explore');
    api.wait = false;
    api.loading.complete({'data': [], 'last_page': 1});
    await t.pumpAndSettle();
    await shot('empty', 'No upcoming');
    api.offline = true;
    await tap('Conference');
    await shot('offline', 'Try again');
    api.offline = false;
    await tap('Try again');
    expect(find.text('Open Data Summit'), findsOneWidget);
  });
  testWidgets('Guest, validation, account creation and pass retrieval', (
    t,
  ) async {
    await start(t);
    await tap('My Events');
    await shot('guest', 'Sign in to see');
    await tap('Sign in to see your passes');
    await shot('login', 'Create an attendee');
    await t.enterText(find.byType(TextField).first, 'rani@example.org');
    await t.enterText(find.byType(TextField).last, 'example123');
    api.denyLogin = true;
    await tap('Sign in');
    await shot('login-error', 'Invalid credentials.');
    api.denyLogin = false;
    await tap('Create an attendee account');
    await shot('signup', 'Already registered');
    await tap('Create account');
    await shot('validation', 'Enter your name');
    await t.enterText(find.byType(TextField).first, 'Rani Putri');
    await tap('Create account');
    await shot('no-passes', 'Your reservations');
    await tap('Explore');
    await tap('Flutter Studio');
    await shot('details', 'Reserve a seat');
    await tap('Reserve a seat');
    await shot('pass', 'Reservation confirmed');
    await back();
    await shot('reserved', 'Open my pass');
    await back();
    await tap('My Events');
    await shot('passes', 'View pass');
    await tap('Flutter Studio');
    expect(find.text('Your pass'), findsOneWidget);
  });
  testWidgets('Last seat lost while signing in', (t) async {
    await start(t);
    await tap('Flutter Studio');
    await tap('Reserve a seat');
    api.full = true;
    await t.enterText(find.byType(TextField).first, 'rani@example.org');
    await t.enterText(find.byType(TextField).last, 'example123');
    await tap('Sign in');
    await shot('sold-out', 'This event is full.');
  });
  testWidgets('Empty organizer and roster', (t) async {
    api.empty = true;
    await start(t, organizer: true);
    await tap('Manage');
    await shot('no-events', 'Create your first');
    api.empty = false;
    await tap('Explore');
    await tap('Manage');
    api.empty = true;
    await tap('Flutter Studio');
    await shot('zero', 'Turnout unavailable');
  });
  testWidgets('Draft review, creation, editing and publication', (t) async {
    await start(t, organizer: true);
    await tap('Manage');
    await shot('manage', 'Mobile Prototyping');
    await tap('New draft');
    await shot('create', 'Event type');
    await tap('Save draft');
    await t.ensureVisible(find.text('Enter a title for this draft.'));
    await t.pumpAndSettle();
    await shot('draft-error', 'Enter a title');
    await t.enterText(find.byType(TextField).first, 'Mobile Prototyping');
    await t.pump();
    await back();
    await shot('discard-confirm', 'Discard changes?');
    await tap('Keep editing');
    await tap('Save draft');
    await tap('Mobile Prototyping');
    await shot('review', 'Publish event');
    await tap('Edit draft');
    await shot('edit', 'Event start');
    await tap('Event start');
    await shot('calendar', 'OK');
    await tap('OK');
    await shot('time', 'OK');
    await tap('OK');
    await tap('Save draft');
    api.rejectPublish = true;
    await tap('Publish event');
    await shot('publish-confirm', 'Publish event?');
    await tap('Publish');
    await shot('publish-error', 'Check the event dates');
    api.rejectPublish = false;
    await tap('Publish event');
    await tap('Publish');
    expect(find.text('Scan a pass'), findsOneWidget);
  });
  testWidgets('Roster search, cancel and manual confirmation', (t) async {
    await start(t, organizer: true);
    await tap('Manage');
    await tap('Flutter Studio');
    await shot('roster', '67%');
    await search('Missing');
    await shot('no-match', 'No matching');
    await search('Rani');
    await shot('names', 'p***@example.net');
    await search('A37B82FE41D906CA');
    await shot('lookup', 'Awaiting arrival');
    await tap('Rani Putri');
    await tap('Continue anyway');
    await shot('confirm', 'Admit this attendee?');
    await tap('Cancel');
    expect(api.entries, isEmpty);
    await tap('Rani Putri');
    await tap('Continue anyway');
    await tap('Confirm check-in');
    await shot('manual', 'Admission confirmed');
    expect(api.entries.single['registration_id'], 42);
  });
  testWidgets(
    'Camera fallback and QR decisions with duplicate frame suppression',
    (t) async {
      final previous = MobileScannerPlatform.instance;
      final camera = TestCamera()..denied = true;
      MobileScannerPlatform.instance = camera;
      addTearDown(() {
        MobileScannerPlatform.instance = previous;
      });
      await start(t, organizer: true);
      await tap('Manage');
      await tap('Flutter Studio');
      await tap('Scan a pass');
      await shot('checkin-warning', 'Check-in has not started');
      await tap('Continue anyway');
      await shot('denied', 'Camera unavailable');
      await tap('Look up attendee');
      camera.denied = false;
      await tap('Scan a pass');
      await tap('Continue anyway');
      await shot('camera', 'Simulated camera');
      for (final decision in {
        'accepted': 'Admission confirmed',
        'already_admitted': 'Already admitted',
        'invalid_for_event': 'Invalid pass',
        'window_closed': 'Check-in window closed',
        'unauthorized': 'Access denied',
        'pending': 'Confirmation pending',
      }.entries) {
        api.outcome = decision.key;
        final detect = t.widget<QrCamera>(find.byType(QrCamera)).onDetect;
        final code = BarcodeCapture(
          barcodes: [
            Barcode(
              rawValue: booking['qr_payload'] as String,
              format: BarcodeFormat.qrCode,
            ),
          ],
        );
        final before = api.entries.length;
        detect(code);
        detect(code);
        await t.pumpAndSettle();
        expect(api.entries.length, before + 1);
        expect(api.entries.last['method'], 'qr');
        await shot(decision.key, decision.value);
        await tap('Scan next pass');
      }
      await tap('Look up attendee');
    },
  );
  testWidgets(
    'Profile tab displays guest, attendee, organizer, error retry and sign-out confirmation',
    (t) async {
      api.booked = true;
      await start(t);
      await tap('Profile');
      await shot('profile-guest', 'Sign in to view your profile');
      await tap('Sign in or create account');
      await t.enterText(find.byType(TextField).first, 'rani@example.org');
      await t.enterText(find.byType(TextField).last, 'example123');
      await tap('Sign in');
      await shot('profile-attendee', 'Rani Putri');
      await tap('Sign out');
      await shot('sign-out-confirm', 'Sign out?');
      await tap('Sign out');
      expect(find.text('Sign in to view your profile'), findsOneWidget);
      await tap('Sign in or create account');
      await tap('Create an attendee account');
      await t.enterText(find.byType(TextField).first, 'Event Host');
      await t.enterText(find.byType(TextField).at(1), 'host@example.org');
      await t.enterText(find.byType(TextField).last, 'example123');
      await tap('Organizer');
      await tap('Create account');
      await shot('profile-organizer', 'Event Host');
      api.profileError = true;
      await t.fling(find.byType(ListView), const Offset(0, 300), 1000);
      await t.pumpAndSettle();
      await shot('profile-error', 'Try again');
      api.profileError = false;
      await tap('Try again');
      expect(find.text('Managed events'), findsOneWidget);
    },
  );
}
