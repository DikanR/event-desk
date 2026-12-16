import 'package:flutter/material.dart';
import 'package:flutter_application/account.dart';
import 'package:flutter_application/api.dart';
import 'package:flutter_application/common.dart';
import 'package:flutter_application/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz;

class _TestEssentialsApi extends AttendanceApi {
  @override
  Future<void> restore() async {}

  @override
  Future<Json> call(
    String path, {
    String method = 'GET',
    Json? body,
    Map<String, String>? query,
  }) async {
    if (path == 'events') {
      return {
        'data': [
          for (var i = 1; i <= 12; i++)
            {
              'id': i,
              'type': i.isEven ? 'seminar' : 'workshop',
              'title': 'Community Event $i',
              'venue': 'Hall $i',
              'timezone': 'Asia/Makassar',
              'starts_at': '2027-04-10T01:00:00Z',
              'remaining_seats': 1250 + i,
              'availability': 'open',
            },
        ],
        'last_page': 1,
      };
    }
    return {'data': [], 'last_page': 1};
  }
}

void main() {
  setUpAll(tz.initializeTimeZones);

  test('StringX guards null, empty, and serialized "null"', () {
    const String? missing = null;
    expect(missing.isUsable, isFalse);
    expect(missing.orPlaceholder(), '-');
    expect(''.isUsable, isFalse);
    expect(''.orPlaceholder('N/A'), 'N/A');
    expect('null'.isUsable, isFalse);
    expect('  NULL  '.orPlaceholder('Pending'), 'Pending');
    expect('  Event Desk  '.isUsable, isTrue);
    expect('  Event Desk  '.orPlaceholder(), 'Event Desk');
  });

  test('NumX formats counts cleanly', () {
    expect(1234567.humanizedCount(), '1,234,567');
    expect(42.humanizedCount(), '42');
    expect(1200000.humanizedCompact(), '1.2M');
  });

  test('DateTimeX formats dates and handles null gracefully', () {
    const DateTime? missing = null;
    expect(missing.formattedDateTime('en'), 'N/A');
    expect(missing.formattedDate('en'), 'N/A');
    expect(missing.formattedTime, 'N/A');
    expect(missing.formattedDayOrDate('en'), 'N/A');
    expect(missing.formattedForBackend, '');

    final sample = DateTime(2027, 3, 12, 9, 5);
    expect(sample.formattedDate('en'), '12 Mar 2027');
    expect(sample.formattedTime, '09:05');
    expect(sample.formattedForBackend, '2027-03-12');
  });

  testWidgets('BottomPadding uses the larger of viewPadding.bottom and minimum', (
    tester,
  ) async {
    late double computed;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(viewPadding: EdgeInsets.only(bottom: 34)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(
            builder: (context) {
              computed = BottomPadding.of(context, minimum: 16);
              return const BottomPadding(minimum: 16);
            },
          ),
        ),
      ),
    );
    expect(computed, 34);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(viewPadding: EdgeInsets.only(bottom: 8)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Builder(
            builder: (context) {
              computed = BottomPadding.of(context, minimum: 16);
              return const BottomPadding(minimum: 16);
            },
          ),
        ),
      ),
    );
    expect(computed, 16);
  });

  testWidgets('EventTile avoids rendering "null" for missing fields', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EventTile(
            const {
              'type': 'workshop',
              'title': 'null',
              'venue': '',
              'timezone': 'Asia/Makassar',
              'availability': 'open',
              'remaining_seats': 1234,
            },
            '1,234 seats available',
            () {},
          ),
        ),
      ),
    );

    expect(find.textContaining('null'), findsNothing);
    expect(find.text('Untitled draft'), findsOneWidget);
    expect(find.text('Venue pending'), findsOneWidget);
    expect(find.text('1,234 seats available'), findsOneWidget);
  });

  testWidgets('MainApp sets textSelectionTheme and clamps extreme textScaler', (
    tester,
  ) async {
    final api = _TestEssentialsApi();
    late ThemeData theme;
    late double scaledFontSize;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(3.5)),
        child: MainApp(api: api),
      ),
    );
    await tester.pumpAndSettle();

    final context = tester.element(find.text('Community Event 1'));
    theme = Theme.of(context);
    scaledFontSize = MediaQuery.textScalerOf(context).scale(10);

    expect(theme.textSelectionTheme.cursorColor, isNotNull);
    expect(scaledFontSize, 20.0);
    expect(find.byType(Scrollbar), findsWidgets);
  });

  testWidgets('Reselecting active Explore tab scrolls list back to top', (
    tester,
  ) async {
    final api = _TestEssentialsApi();
    await tester.pumpWidget(MainApp(api: api));
    await tester.pumpAndSettle();

    final listFinder = find.byType(ListView);
    await tester.drag(listFinder, const Offset(0, -500));
    await tester.pumpAndSettle();

    final controller = PrimaryScrollController.of(
      tester.element(listFinder),
    );
    expect(controller.offset, greaterThan(0));

    await tester.tap(find.text('Explore').last);
    await tester.pumpAndSettle();

    expect(controller.offset, 0);
  });

  testWidgets('AccountPage wraps fields in AutofillGroup and strips digits in Name', (
    tester,
  ) async {
    final api = _TestEssentialsApi();
    await tester.pumpWidget(MaterialApp(home: AccountPage(api)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create an attendee account'));
    await tester.pumpAndSettle();

    expect(find.byType(AutofillGroup), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Rani123 Putri');
    await tester.pump();
    expect(find.text('Rani Putri'), findsOneWidget);
  });

  testWidgets('FriendlyErrorView renders friendly message without raw stack trace', (
    tester,
  ) async {
    await tester.pumpWidget(
      FriendlyErrorView(
        details: FlutterErrorDetails(exception: StateError('boom')),
      ),
    );
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.textContaining('boom'), findsNothing);
  });
}
