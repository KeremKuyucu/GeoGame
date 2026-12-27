import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/game_log_service.dart';

/// Sunucu yerine geçer; [rejected] türlerini kısıt hatasıyla geri çevirir.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final accepted = <String>[];
  final rejected = <String>{};
  var requests = 0;
  String? errorCode;

  setUpAll(() async {
    SettingsController.settings.telemetryEnabled = false;
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
      const EventChannel('com.llfbandit.app_links/events'),
      MockStreamHandler.inline(onListen: (_, __) {}),
    );
    await Supabase.initialize(
      url: 'http://localhost',
      publishableKey: 'test',
      httpClient: MockClient((request) async {
        if (!request.url.path.endsWith('/question_logs')) {
          return http.Response('{}', 404, request: request);
        }
        requests++;
        final types = [
          for (final row in jsonDecode(request.body) as List)
            (row as Map)['game_type'] as String,
        ];
        if (types.any(rejected.contains)) {
          return http.Response(
            jsonEncode({'code': errorCode, 'message': 'rejected'}),
            400,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        accepted.addAll(types);
        return http.Response('', 201, request: request);
      }),
    );
    String part(Map<String, Object> m) =>
        base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
    final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400;
    await Supabase.instance.client.auth.recoverSession(jsonEncode({
      'access_token':
          '${part({'alg': 'none'})}.${part({'exp': exp, 'sub': 'me'})}.x',
      'token_type': 'bearer',
      'refresh_token': 'x',
      'expires_at': exp,
      'user': {
        'id': 'me',
        'aud': 'authenticated',
        'created_at': '2024-01-01T00:00:00Z',
        'app_metadata': <String, Object>{},
        'user_metadata': <String, Object>{},
      },
    }));
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    accepted.clear();
    rejected.clear();
    requests = 0;
    errorCode = '23514';
  });

  Future<void> queue(List<String> types) async {
    for (final type in types) {
      await GameLogService.logQuestion(
        gameType: type,
        correctAnswer: 'TUR',
        options: ['TUR', 'GRC'],
        scoreEarned: 10,
      );
    }
  }

  test('hepsi kabul edilirse tek istekle gönderilir', () async {
    await queue(['flag', 'higherlower', 'daily']);
    await GameLogService.syncPendingLogs();
    expect(requests, 1);
    expect(await GameLogService.getPendingQuestionCount(), 0);
  });

  test('reddedilen yeni mod eski modların puanını tıkamaz', () async {
    rejected.add('higherlower');
    await queue(['flag', 'higherlower', 'capital', 'flag']);
    await GameLogService.syncPendingLogs();
    expect(accepted..sort(), ['capital', 'flag', 'flag']);
    expect(await GameLogService.getPendingQuestionCount(), 1);

    // Sunucu sonradan kabul ederse bekleyen puan da gider.
    rejected.clear();
    await GameLogService.syncPendingLogs();
    expect(accepted, contains('higherlower'));
    expect(await GameLogService.getPendingQuestionCount(), 0);
  });

  test('veriyle ilgisiz hatada tek tek denenmez, kuyruk korunur', () async {
    errorCode = 'PGRST301'; // Oturum süresi doldu.
    rejected.addAll(['flag', 'daily']);
    await queue(['flag', 'daily']);
    await GameLogService.syncPendingLogs();
    expect(requests, 1);
    expect(await GameLogService.getPendingQuestionCount(), 2);
  });
}
