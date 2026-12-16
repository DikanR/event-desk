import 'package:flutter/material.dart';
import 'package:flutter_application/api.dart';
import 'package:flutter_application/attendee.dart';
import 'package:flutter_application/draft.dart';
import 'package:flutter_application/entry.dart';
import 'package:flutter_application/manage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:timezone/data/latest.dart' as tz;

class FakePopupApi extends AttendanceApi {
  String checkInOutcome = 'window_closed';
  String? reserveError;
  int publishCalls = 0;
  final List<String> calls = [];

  void loginOrganizer() {
    session = {
      'token': 'token',
      'user': {
        'id': 1,
        'name': 'Bayu Organizer',
        'email': 'bayu@eventdesk.test',
        'is_organizer': true,
      },
    };
  }

  void loginAttendee() {
    session = {
      'token': 'token',
      'user': {
        'id': 2,
        'name': 'Rani Attendee',
        'email': 'rani@eventdesk.test',
        'is_organizer': false,
      },
    };
  }

  @override
  Future<Json> call(
    String path, {
    String method = 'GET',
    Json? body,
    Map<String, String>? query,
  }) async {
    calls.add('$method $path');
    if (path.endsWith('/summary')) {
      return {
        'registered': 1,
        'checked_in': 0,
        'yet_to_arrive': 1,
        'turnout': 0.0,
      };
    }
    if (path.endsWith('/roster')) {
      return {
        'data': [
          {
            'id': 42,
            'name': 'Rani Putri',
            'masked_email': 'r***@example.org',
            'booking_reference': 'BOOK1234',
          },
        ],
        'last_page': 1,
      };
    }
    if (path.endsWith('/publish')) {
      publishCalls++;
      return {
        ..._futureEvent(),
        'published_at': '2026-12-16T00:00:00Z',
        'availability': 'open',
      };
    }
    if (path.endsWith('/check-ins')) {
      return {
        'outcome': checkInOutcome,
        if (checkInOutcome == 'already_admitted') ...{
          'name': 'Rani Putri',
          'admitted_at': '2026-12-17T01:00:00Z',
          'method': 'qr',
        },
      };
    }
    if (path == 'events/10') {
      return _futureEvent(published: true);
    }
    if (path == 'me/registrations') {
      return {'data': [], 'last_page': 1};
    }
    if (path == 'events/10/registrations' && method == 'POST') {
      if (reserveError != null) throw ApiError(reserveError!);
      return {
        'id': 99,
        'event': _futureEvent(published: true),
        'booking_reference': 'REF99',
        'qr_payload': 'QR99',
      };
    }
    throw StateError('Unexpected call: $method $path');
  }
}

class StubCamera extends MobileScannerPlatform {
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
  Widget buildCameraView() => const ColoredBox(color: Colors.black);

  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) async =>
      const MobileScannerViewAttributes(
        cameraDirection: CameraFacing.back,
        currentTorchMode: TorchState.off,
        size: Size(390, 844),
      );
}

Json _futureEvent({bool published = true}) {
  final now = DateTime.now().toUtc();
  final opens = now.add(const Duration(hours: 2));
  final starts = now.add(const Duration(hours: 3));
  final closes = now.add(const Duration(hours: 4));
  final ends = now.add(const Duration(hours: 6));
  return {
    'id': 10,
    'type': 'workshop',
    'title': 'Future Flutter Lab',
    'description': 'Hands-on session',
    'venue': 'Lab A',
    'timezone': 'Asia/Makassar',
    'starts_at': starts.toIso8601String(),
    'ends_at': ends.toIso8601String(),
    'registration_deadline': now
        .add(const Duration(hours: 1))
        .toIso8601String(),
    'check_in_opens_at': opens.toIso8601String(),
    'check_in_closes_at': closes.toIso8601String(),
    'published_at': published
        ? now.subtract(const Duration(days: 1)).toIso8601String()
        : null,
    'capacity': 30,
    'registrations_count': 1,
    'remaining_seats': 29,
    'availability': published ? 'open' : 'draft',
  };
}

Json _closedEvent() {
  final now = DateTime.now().toUtc();
  return {
    ..._futureEvent(),
    'starts_at': now.subtract(const Duration(hours: 3)).toIso8601String(),
    'ends_at': now.add(const Duration(hours: 1)).toIso8601String(),
    'check_in_opens_at': now
        .subtract(const Duration(hours: 4))
        .toIso8601String(),
    'check_in_closes_at': now
        .subtract(const Duration(hours: 1))
        .toIso8601String(),
  };
}

void main() {
  setUpAll(tz.initializeTimeZones);

  testWidgets(
    'Desk shows early check-in pop-up before check_in_opens_at and closed pop-up after check_in_closes_at',
    (tester) async {
      final previous = MobileScannerPlatform.instance;
      MobileScannerPlatform.instance = StubCamera();
      addTearDown(() => MobileScannerPlatform.instance = previous);

      final api = FakePopupApi()..loginOrganizer();

      await tester.pumpWidget(MaterialApp(home: Desk(api, _futureEvent())));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Scan a pass'));
      await tester.pumpAndSettle();

      expect(find.text('Check-in has not started'), findsOneWidget);
      expect(find.textContaining('Check-in opens:'), findsOneWidget);
      expect(find.textContaining('Event starts:'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilledButton, 'OK'));
      await tester.pumpAndSettle();
      expect(find.byType(Admission), findsNothing);

      await tester.tap(find.text('Rani Putri'));
      await tester.pumpAndSettle();
      expect(find.text('Check-in has not started'), findsOneWidget);
      await tester.tap(find.text('Continue anyway'));
      await tester.pumpAndSettle();
      expect(find.text('Admit this attendee?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        MaterialApp(
          home: Desk(api, _closedEvent(), key: const ValueKey('closed')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Scan a pass'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Check-in window closed'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Check-in closed:'), findsOneWidget);
    },
  );

  testWidgets(
    'Admission shows distinct pop-ups for not-open-yet, closed, already_admitted, and invalid_for_event',
    (tester) async {
      final previous = MobileScannerPlatform.instance;
      MobileScannerPlatform.instance = StubCamera();
      addTearDown(() => MobileScannerPlatform.instance = previous);

      final api = FakePopupApi()..loginOrganizer();

      await tester.pumpWidget(
        MaterialApp(home: Admission(api, _futureEvent())),
      );
      await tester.pumpAndSettle();

      final detect = tester.widget<QrCamera>(find.byType(QrCamera)).onDetect;
      final code = BarcodeCapture(
        barcodes: [
          const Barcode(rawValue: 'QR-PASS-1', format: BarcodeFormat.qrCode),
        ],
      );

      api.checkInOutcome = 'window_closed';
      detect(code);
      await tester.pumpAndSettle();

      expect(find.text('Check-in not open yet'), findsOneWidget);
      expect(find.textContaining('Check-in opens:'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Scan next pass'));
      await tester.pumpAndSettle();
      expect(find.byType(QrCamera), findsOneWidget);

      api.checkInOutcome = 'already_admitted';
      tester.widget<QrCamera>(find.byType(QrCamera)).onDetect(code);
      await tester.pumpAndSettle();
      expect(find.text('Pass already checked in'), findsOneWidget);
      expect(
        find.textContaining('Rani Putri already checked in'),
        findsOneWidget,
      );
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      expect(find.text('Already admitted'), findsOneWidget);
      await tester.tap(find.text('Scan next pass'));
      await tester.pumpAndSettle();

      api.checkInOutcome = 'invalid_for_event';
      tester.widget<QrCamera>(find.byType(QrCamera)).onDetect(code);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Invalid pass for this event'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.textContaining('Future Flutter Lab'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Look up attendee'));
      await tester.pumpAndSettle();
      expect(find.byType(Admission), findsNothing);
    },
  );

  testWidgets(
    'Admission shows Check-in window closed pop-up when check-in already ended',
    (tester) async {
      final previous = MobileScannerPlatform.instance;
      MobileScannerPlatform.instance = StubCamera();
      addTearDown(() => MobileScannerPlatform.instance = previous);

      final api = FakePopupApi()
        ..loginOrganizer()
        ..checkInOutcome = 'window_closed';

      await tester.pumpWidget(
        MaterialApp(home: Admission(api, _closedEvent())),
      );
      await tester.pumpAndSettle();

      tester
          .widget<QrCamera>(find.byType(QrCamera))
          .onDetect(
            BarcodeCapture(
              barcodes: [
                const Barcode(
                  rawValue: 'QR-PASS-2',
                  format: BarcodeFormat.qrCode,
                ),
              ],
            ),
          );
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('Check-in closed:'), findsOneWidget);
    },
  );

  testWidgets('Publish button asks confirmation before calling publish API', (
    tester,
  ) async {
    final api = FakePopupApi()..loginOrganizer();
    final draft = _futureEvent(published: false);

    await tester.pumpWidget(MaterialApp(home: Desk(api, draft)));
    await tester.pumpAndSettle();

    final publishButton = find.widgetWithText(FilledButton, 'Publish event');
    await tester.scrollUntilVisible(
      publishButton,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(publishButton);
    await tester.pumpAndSettle();

    expect(find.text('Publish event?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.publishCalls, 0);

    await tester.tap(publishButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Publish'));
    await tester.pumpAndSettle();
    expect(api.publishCalls, 1);
    expect(find.text('Scan a pass'), findsOneWidget);
  });

  testWidgets(
    'DraftEditor pops directly if unchanged and confirms discard when edited',
    (tester) async {
      final api = FakePopupApi()..loginOrganizer();

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => DraftEditor(api)),
                ),
                child: const Text('Open editor'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open editor'));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsNothing);
      expect(find.text('Open editor'), findsOneWidget);

      await tester.tap(find.text('Open editor'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Unsaved Title');
      await tester.pump();

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);

      await tester.tap(find.text('Keep editing'));
      await tester.pumpAndSettle();
      expect(find.text('Unsaved Title'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Open editor'), findsOneWidget);
    },
  );

  testWidgets(
    'EventPage shows reservation unavailable pop-up and returns to Explore',
    (tester) async {
      final api = FakePopupApi()
        ..loginAttendee()
        ..reserveError = 'This event is full.';

      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: FilledButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => EventPage(api, 10)),
                ),
                child: const Text('Open event'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open event'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, 'Reserve a seat'));
      await tester.pumpAndSettle();

      expect(find.text('Event is full'), findsOneWidget);
      expect(find.textContaining('This event is full.'), findsWidgets);

      await tester.tap(find.widgetWithText(FilledButton, 'Back to Explore'));
      await tester.pumpAndSettle();
      expect(find.text('Open event'), findsOneWidget);
    },
  );

  testWidgets(
    'Pop-ups stay overflow-free at 320px width, 200% scale, and >=48dp buttons',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 844);
      addTearDown(tester.view.reset);

      final previous = MobileScannerPlatform.instance;
      MobileScannerPlatform.instance = StubCamera();
      addTearDown(() => MobileScannerPlatform.instance = previous);

      final api = FakePopupApi()..loginOrganizer();

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Desk(api, _futureEvent()),
        ),
      );
      await tester.pumpAndSettle();

      final scanButton = find.widgetWithText(FilledButton, 'Scan a pass');
      await tester.ensureVisible(scanButton);
      await tester.pumpAndSettle();
      await tester.tap(scanButton);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Check-in has not started'), findsOneWidget);
      expect(
        tester
            .getSize(find.widgetWithText(TextButton, 'Continue anyway'))
            .height,
        greaterThanOrEqualTo(48),
      );
      expect(
        tester.getSize(find.widgetWithText(FilledButton, 'OK')).height,
        greaterThanOrEqualTo(48),
      );
    },
  );
}
