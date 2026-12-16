import 'package:flutter/material.dart';
import 'package:flutter_application/api.dart';
import 'package:flutter_application/main.dart';
import 'package:flutter_application/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz;

class FakeProfileApi extends AttendanceApi {
  bool failRequests = false;
  bool failLogout = false;
  int registeredTotal = 0;
  int managedTotal = 0;
  int logoutCalls = 0;
  final List<String> requestedPaths = [];

  void setUser({
    String? name,
    String? email,
    bool organizer = false,
    bool includeIdentity = true,
  }) {
    session = {
      'token': 'secret-bearer-token-do-not-render',
      'user': {
        'id': organizer ? 2 : 1,
        'is_organizer': organizer,
        if (includeIdentity) ...{'name': name, 'email': email},
      },
    };
    notifyListeners();
  }

  @override
  Future<void> restore() async {}

  @override
  Future<void> authenticate(bool register, Json fields) async {
    final organizer = fields['account_type'] == 'organizer';
    setUser(
      name:
          (fields['name'] as String?) ??
          (organizer ? 'Bayu Host' : 'Rani Putri'),
      email: fields['email'] as String?,
      organizer: organizer,
    );
  }

  @override
  Future<void> logout() async {
    logoutCalls++;
    if (failLogout) {
      throw ApiError('Check your connection and try again.', uncertain: true);
    }
    session = null;
    notifyListeners();
  }

  @override
  Future<Json> call(
    String path, {
    String method = 'GET',
    Json? body,
    Map<String, String>? query,
  }) async {
    requestedPaths.add(path);
    if (failRequests) {
      throw ApiError('Check your connection and try again.', uncertain: true);
    }
    if (path == 'me/registrations') {
      return {'data': [], 'total': registeredTotal, 'last_page': 1};
    }
    if (path == 'organizer/events') {
      return {'data': [], 'total': managedTotal, 'last_page': 1};
    }
    if (path == 'events') {
      return {'data': [], 'last_page': 1};
    }
    throw StateError('Unexpected request: $path');
  }
}

void main() {
  setUpAll(tz.initializeTimeZones);

  testWidgets(
    'Guest can open AccountPage from Profile tab and stay on Profile after Organizer sign-up',
    (tester) async {
      final api = FakeProfileApi()
        ..registeredTotal = 2
        ..managedTotal = 4;

      await tester.pumpWidget(MainApp(api: api));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profile').last);
      await tester.pumpAndSettle();

      expect(find.text('Sign in to view your profile'), findsOneWidget);
      await tester.tap(find.text('Sign in or create account'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Create an attendee account'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Bayu Host');
      await tester.enterText(find.byType(TextField).at(1), 'bayu@example.org');
      await tester.enterText(find.byType(TextField).last, 'password123');
      await tester.tap(find.text('Organizer'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
      await tester.pumpAndSettle();

      expect(find.text('Bayu Host'), findsOneWidget);
      expect(find.text('bayu@example.org'), findsOneWidget);
      expect(find.text('BH'), findsOneWidget);
      expect(find.text('Organizer'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.textContaining('secret-bearer-token'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Attendee profile shows registration count, skips organizer API, and opens My Events',
    (tester) async {
      final api = FakeProfileApi()
        ..registeredTotal = 1234
        ..setUser(name: 'Rani Putri', email: 'rani@example.org');

      await tester.pumpWidget(MainApp(api: api));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profile').last);
      await tester.pumpAndSettle();

      expect(find.text('Rani Putri'), findsOneWidget);
      expect(find.text('rani@example.org'), findsOneWidget);
      expect(find.text('RP'), findsOneWidget);
      expect(find.text('Attendee'), findsOneWidget);
      expect(find.text('1,234'), findsOneWidget);
      expect(find.text('Managed events'), findsNothing);
      expect(api.requestedPaths, isNot(contains('organizer/events')));

      await tester.tap(find.text('Registered events'));
      await tester.pumpAndSettle();
      expect(find.text('Your reservations will appear here.'), findsOneWidget);
    },
  );

  testWidgets('Organizer profile shortcut opens Manage Events', (tester) async {
    final api = FakeProfileApi()
      ..registeredTotal = 1
      ..managedTotal = 5
      ..setUser(
        name: 'Siti Rahayu',
        email: 'panitia@eventdesk.test',
        organizer: true,
      );

    await tester.pumpWidget(MainApp(api: api));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();

    expect(find.text('Managed events'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);

    await tester.tap(find.text('Managed events'));
    await tester.pumpAndSettle();
    expect(find.text('New draft'), findsOneWidget);
  });

  testWidgets(
    'Null-safe fallback avoids showing "null" when user identity fields are missing',
    (tester) async {
      final api = FakeProfileApi()
        ..setUser(name: 'null', email: '', organizer: false);

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Profile(api))));
      await tester.pumpAndSettle();

      expect(find.textContaining('null'), findsNothing);
      expect(find.text('Attendee account'), findsOneWidget);
      expect(find.text('Email unavailable'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);

      api.setUser(includeIdentity: false, organizer: true);
      await tester.pumpAndSettle();

      expect(find.textContaining('null'), findsNothing);
      expect(find.text('Organizer account'), findsOneWidget);
      expect(find.text('O'), findsOneWidget);
    },
  );

  testWidgets(
    'Network error shows Retry while keeping identity and recovers on retry',
    (tester) async {
      final api = FakeProfileApi()
        ..failRequests = true
        ..registeredTotal = 3
        ..setUser(name: 'Rani Putri', email: 'rani@example.org');

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Profile(api))));
      await tester.pumpAndSettle();

      expect(find.text('Rani Putri'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);

      final signOutFinder = find.widgetWithText(OutlinedButton, 'Sign out');
      await tester.scrollUntilVisible(
        signOutFinder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(signOutFinder, findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Try again'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      api.failRequests = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('3'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
    },
  );

  testWidgets('Pull to refresh updates activity counts', (tester) async {
    final api = FakeProfileApi()
      ..registeredTotal = 2
      ..setUser(name: 'Rani Putri', email: 'rani@example.org');

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Profile(api))));
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);

    api.registeredTotal = 7;
    await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
    await tester.pumpAndSettle();

    expect(find.text('7'), findsOneWidget);
  });

  testWidgets('Sign out asks confirmation before calling logout', (
    tester,
  ) async {
    final api = FakeProfileApi()
      ..setUser(name: 'Rani Putri', email: 'rani@example.org');

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Profile(api))));
    await tester.pumpAndSettle();

    final signOutButton = find.widgetWithText(OutlinedButton, 'Sign out');
    await tester.scrollUntilVisible(
      signOutButton,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(signOutButton);
    await tester.pumpAndSettle();

    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.logoutCalls, 0);
    expect(api.signedIn, isTrue);

    await tester.tap(signOutButton);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();

    expect(api.logoutCalls, 1);
    expect(api.signedIn, isFalse);
    expect(find.text('Sign in to view your profile'), findsOneWidget);
  });

  testWidgets(
    'Profile adapts cleanly to 320px width, 200% text scaling, and >=48dp targets',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 844);
      addTearDown(tester.view.reset);

      final api = FakeProfileApi()
        ..registeredTotal = 9
        ..managedTotal = 2
        ..setUser(
          name: 'Rani Kusumawardhani',
          email: 'rani.kusumawardhani@student.example.ac.id',
          organizer: true,
        );

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Scaffold(
            body: Profile(api, onOpenMyEvents: () {}, onOpenManage: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);

      final activityRowSize = tester.getSize(
        find.ancestor(
          of: find.text('Registered events'),
          matching: find.byType(InkWell),
        ),
      );
      expect(activityRowSize.height, greaterThanOrEqualTo(48));

      final signOutButton = find.widgetWithText(OutlinedButton, 'Sign out');
      await tester.scrollUntilVisible(
        signOutButton,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      final signOutSize = tester.getSize(signOutButton);
      expect(signOutSize.height, greaterThanOrEqualTo(48));
    },
  );
}
