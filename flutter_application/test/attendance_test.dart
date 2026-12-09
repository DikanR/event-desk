import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application/api.dart';
import 'package:flutter_application/attendee.dart';
import 'package:flutter_application/entry.dart';
import 'package:timezone/data/latest.dart' as tz;

class TestApi extends AttendanceApi {
  Map<String, String>? lastQuery;
  final admissions = <Json>[];
  @override
  Future<Json> call(
    String path, {
    String method = 'GET',
    Json? body,
    Map<String, String>? query,
  }) async {
    lastQuery = query;
    if (path.endsWith('check-ins')) {
      admissions.add(body!);
      if (admissions.length == 1) {
        throw ApiError('Connection lost.', uncertain: true);
      }
      return {
        'outcome': 'already_admitted',
        'name': 'Rani',
        'admitted_at': '2026-12-09T00:00:00Z',
        'method': 'qr',
      };
    }
    return {'data': [], 'last_page': 1};
  }
}

void main() {
  setUpAll(tz.initializeTimeZones);
  testWidgets(
    'Type filters preserve the search and an empty search can reset both',
    (tester) async {
      final api = TestApi();
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Explore(api))));
      await tester.enterText(find.byType(TextField), 'Mobile');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.text('Workshop'));
      await tester.pumpAndSettle();
      expect(api.lastQuery, {
        'page': '1',
        'search': 'Mobile',
        'type': 'workshop',
      });
      await tester.tap(find.text('Show all events'));
      await tester.pumpAndSettle();
      expect(api.lastQuery, {'page': '1'});
    },
  );
  testWidgets(
    'A lost admission response retries the same booking and displays original admission',
    (tester) async {
      final api = TestApi();
      await tester.pumpWidget(
        MaterialApp(
          home: Admission(
            api,
            {'id': 3, 'title': 'Workshop', 'timezone': 'Asia/Makassar'},
            booking: {'id': 14},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Confirmation pending'), findsOneWidget);
      await tester.tap(find.text('Retry check-in'));
      await tester.pumpAndSettle();
      expect(api.admissions, [
        {'method': 'manual', 'registration_id': 14},
        {'method': 'manual', 'registration_id': 14},
      ]);
      expect(find.text('Already admitted'), findsOneWidget);
      expect(find.textContaining('08:00 · qr'), findsOneWidget);
    },
  );
}
