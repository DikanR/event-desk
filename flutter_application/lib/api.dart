import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

typedef Json = Map<String, dynamic>;

class ApiError implements Exception {
  final String message;
  final bool uncertain;
  ApiError(this.message, {this.uncertain = false});
  @override
  String toString() => message;
}

class AttendanceApi extends ChangeNotifier {
  static const storage = FlutterSecureStorage();
  static const base = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://event-desk.wasmer.app/api/v1',
  );
  String get storageKey => 'attendance.session.$base';
  Json? session;
  bool get signedIn => session != null;
  bool get organizer => session?['user']['is_organizer'] == true;
  Future<void> restore() async {
    final value = await storage.read(key: storageKey);
    if (value != null) session = jsonDecode(value);
  }

  Future<void> clear() async {
    await storage.delete(key: storageKey);
    session = null;
    notifyListeners();
  }

  Future<Json> call(
    String path, {
    String method = 'GET',
    Json? body,
    Map<String, String>? query,
  }) async {
    if (base.isEmpty || (kReleaseMode && Uri.parse(base).scheme != 'https')) {
      throw ApiError('Configure the HTTPS API_BASE_URL for this build.');
    }
    final token = session?['token'];
    final uri = Uri.parse('${base.replaceFirst(RegExp(r'/$'), '')}/$path')
        .replace(queryParameters: query);
    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    try {
      final response = await (switch (method) {
        'POST' => http.post(
          uri,
          headers: headers,
          body: jsonEncode(body ?? {}),
        ),
        'PATCH' => http.patch(
          uri,
          headers: headers,
          body: jsonEncode(body ?? {}),
        ),
        _ => http.get(uri, headers: headers),
      }).timeout(const Duration(seconds: 15));
      if (response.statusCode == 401 &&
          token != null &&
          session?['token'] == token &&
          !path.startsWith('auth/login')) {
        await clear();
      }
      if (response.statusCode >= 500) {
        throw ApiError(
          'The hosted API returned HTTP ${response.statusCode}. Check the server deployment logs.',
          uncertain: true,
        );
      }
      if (response.body.trimLeft().startsWith('<')) {
        throw ApiError(
          'The API host returned a web page instead of JSON. Check the server configuration.',
          uncertain: method != 'GET',
        );
      }
      final Json data = response.body.isEmpty
          ? {}
          : jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 400 && data['outcome'] == null) {
        final errors = data['errors'] as Map?;
        final message = errors == null
            ? data['message']
            : errors.values.expand((v) => v as List).join('\n');
        throw ApiError(switch (message) {
          'event_full' => 'This event is full.',
          'registration_closed' => 'Registration has closed.',
          'unauthorized' => 'Access denied. Check your account.',
          _ => message?.toString() ?? 'Request failed.',
        });
      }
      return data;
    } on TimeoutException {
      throw ApiError('Connection timed out. Please retry.', uncertain: true);
    } on http.ClientException {
      throw ApiError('Check your connection and try again.', uncertain: true);
    } on FormatException {
      throw ApiError(
        'The service returned an unreadable response. Please retry.',
        uncertain: true,
      );
    }
  }

  Future<void> authenticate(bool register, Json fields) async {
    final data = await call(
      'auth/${register ? 'register' : 'login'}',
      method: 'POST',
      body: fields,
    );
    await storage.write(key: storageKey, value: jsonEncode(data));
    session = data;
    notifyListeners();
  }

  Future<void> logout() async {
    await call('auth/logout', method: 'POST');
    await clear();
  }

  Future<Json?> existingPass(int eventId) async {
    for (var page = 1; ; page++) {
      final result = await call('me/registrations', query: {'page': '$page'});
      for (final booking in result['data']) {
        if (booking['event']['id'] == eventId) return booking as Json;
      }
      if (page >= result['last_page']) return null;
    }
  }
}
