import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/daily_challenge_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Sunucudaki satırlar, hesaba göre.
  final rows = <String, Map<String, dynamic>>{};
  var writes = 0;
  var offline = false;

  /// Bir sonraki yazma isteği sunucudayken çalışır.
  Future<void> Function()? duringWrite;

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
        if (request.url.pathSegments.last != 'geogame_daily_progress') {
          return http.Response('[]', 200, request: request);
        }
        if (offline) throw http.ClientException('offline');
        if (request.method == 'GET') {
          final uid = request.url.queryParameters['user_id']!.substring(3);
          return http.Response(
            jsonEncode([if (rows[uid] != null) rows[uid]]),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        writes++;
        final hook = duringWrite;
        duringWrite = null;
        await hook?.call();
        final row = jsonDecode(request.body) as Map<String, dynamic>;
        rows[row['user_id'] as String] = row;
        return http.Response('', 201, request: request);
      }),
    );
  });

  Future<void> signIn(String uid) {
    String part(Map<String, Object> m) =>
        base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
    final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400;
    return Supabase.instance.client.auth.recoverSession(jsonEncode({
      'access_token':
          '${part({'alg': 'none'})}.${part({'exp': exp, 'sub': uid})}.x',
      'token_type': 'bearer',
      'refresh_token': 'x',
      'expires_at': exp,
      'user': {
        'id': uid,
        'aud': 'authenticated',
        'created_at': '2024-01-01T00:00:00Z',
        'app_metadata': <String, Object>{},
        'user_metadata': <String, Object>{},
      },
    }));
  }

  /// Cihazların yerel kayıtları; biri kullanılırken diğeri burada bekler.
  final devices = <String, String>{};
  var device = 'telefon';

  Future<void> use(String name) async {
    final prefs = await SharedPreferences.getInstance();
    devices[device] = prefs.getString('daily_challenge') ?? '';
    device = name;
    final stored = devices[name] ?? '';
    SharedPreferences.setMockInitialValues(
        {if (stored.isNotEmpty) 'daily_challenge': stored});
    await DailyChallengeService.load();
  }

  Future<void> finish(String day) async {
    for (var i = 0; i < DailyChallengeService.questionCount; i++) {
      await DailyChallengeService.recordAnswer(day, i, true);
    }
  }

  setUp(() async {
    rows.clear();
    devices.clear();
    device = 'telefon';
    writes = 0;
    offline = false;
    duringWrite = null;
    SharedPreferences.setMockInitialValues({});
    await DailyChallengeService.load();
    await signIn('me');
  });

  test('yeni cihazda seri sürer, oynanan gün tekrar oynanmaz', () async {
    await finish('2027-01-01');
    await finish('2027-01-02');
    await DailyChallengeService.sync();

    await use('tablet');
    expect(DailyChallengeService.streakOn('2027-01-02'), 0);
    await DailyChallengeService.sync();
    expect(DailyChallengeService.streakOn('2027-01-02'), 2);
    expect(DailyChallengeService.isFinished('2027-01-02'), isTrue);

    await finish('2027-01-03');
    await DailyChallengeService.sync();
    await use('telefon');
    await DailyChallengeService.sync();
    expect(DailyChallengeService.streakOn('2027-01-03'), 3);
    expect(DailyChallengeService.bestStreak, 3);
  });

  test('cihazlarda çevrimdışı, sırayla oynanan günler tek seri olur', () async {
    await finish('2027-01-01');
    await finish('2027-01-02');
    await finish('2027-01-04');
    await use('tablet');
    await finish('2027-01-03');
    await DailyChallengeService.sync();
    await use('telefon');
    await DailyChallengeService.sync();
    expect(DailyChallengeService.streakOn('2027-01-04'), 4);
  });

  test('atlanan gün birleştirince de seriyi bozar', () async {
    await finish('2027-01-01');
    await finish('2027-01-02');
    await DailyChallengeService.sync();
    await use('tablet');
    await finish('2027-01-04');
    await DailyChallengeService.sync();
    expect(DailyChallengeService.streakOn('2027-01-04'), 1);
    expect(DailyChallengeService.bestStreak, 2);
  });

  test('60 günden uzun seri kısalmaz', () async {
    for (var i = 0; i < 70; i++) {
      await finish(DailyChallengeService.dayKey(DateTime.utc(2027, 1, 1 + i)));
    }
    await DailyChallengeService.sync();
    await use('tablet');
    await DailyChallengeService.sync();
    await finish('2027-03-12');
    expect(DailyChallengeService.streakOn('2027-03-12'), 71);
  });

  test('yarım kalan yarış diğer cihazda kaldığı yerden sürer', () async {
    await DailyChallengeService.recordAnswer('2027-01-01', 0, true);
    await DailyChallengeService.recordAnswer('2027-01-01', 1, false);
    await DailyChallengeService.sync();
    await use('tablet');
    await DailyChallengeService.sync();
    expect(DailyChallengeService.answersOf('2027-01-01'), [true, false]);
  });

  test('bağlantı yokken kayıt korunur, değişiklik yoksa yazılmaz', () async {
    offline = true;
    await finish('2027-01-01');
    await DailyChallengeService.sync();
    expect(DailyChallengeService.streakOn('2027-01-01'), 1);

    offline = false;
    await DailyChallengeService.sync();
    await DailyChallengeService.sync();
    expect(rows['me']!['streak'], 1);
    expect(writes, 1);
  });

  test('hatırlatma anahtarı hesaptan gelir, başka hesaba taşınmaz', () async {
    rows['me'] = {'user_id': 'me', 'days': {}, 'streak': 0, 'best_streak': 0, 'check_key': 'k1'};
    await DailyChallengeService.sync();
    expect(DailyChallengeService.checkKey, 'k1');
    await DailyChallengeService.load();
    expect(DailyChallengeService.checkKey, 'k1');

    await signIn('other');
    await DailyChallengeService.sync();
    expect(DailyChallengeService.checkKey, isNull);
  });

  test('gönderim sürerken verilen cevap da gider', () async {
    await finish('2027-01-01');
    duringWrite = () => finish('2027-01-02');
    await DailyChallengeService.sync();
    expect(rows['me']!['streak'], 2);
  });

  test('başka hesaba geçince seriler karışmaz', () async {
    offline = true;
    await finish('2027-01-01');
    await DailyChallengeService.sync();

    offline = false;
    await signIn('other');
    await DailyChallengeService.sync();
    expect(DailyChallengeService.streakOn('2027-01-01'), 0);
    expect(rows, isEmpty);

    // Gönderilemeden kalan kayıt sahibini bekler.
    await signIn('me');
    await DailyChallengeService.sync();
    expect(rows['me']!['streak'], 1);
  });

  test('misafirken oynanan gün giriş yapılan hesaba geçer', () async {
    await Supabase.instance.client.auth.signOut();
    await finish('2027-01-01');
    await DailyChallengeService.sync();
    expect(rows, isEmpty);

    await signIn('me');
    await DailyChallengeService.sync();
    expect(rows['me']!['streak'], 1);
  });
}
