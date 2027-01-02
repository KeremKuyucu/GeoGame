import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/daily_challenge_service.dart';
import 'package:geogame/services/daily_reminder_service.dart';
import 'package:geogame/services/localization_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final calls = <MethodCall>[];

  Future<void> finish(String day) async {
    for (var i = 0; i < DailyChallengeService.questionCount; i++) {
      await DailyChallengeService.recordAnswer(day, i, true);
    }
  }

  setUp(() async {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(DailyReminderService.channel, (call) async {
      calls.add(call);
      return true;
    });
    SharedPreferences.setMockInitialValues({});
    SettingsController.settings = AppSettings(language: 'en');
    Localization.localeNotifier.value = const Locale('en');
    DailyChallengeService.clock = () => DateTime(2027, 1, 2, 12);
    await DailyChallengeService.load();
    await DailyReminderService.start();
  });

  tearDown(() {
    DailyChallengeService.clock = DateTime.now;
    SettingsController.settings = AppSettings();
  });

  test('seri yokken hatırlatma kurulmaz', () {
    expect(DailyReminderService.nextAt(DateTime(2027, 1, 2, 12)), isNull);
    expect(calls.map((c) => c.method), everyElement('cancel'));
  });

  test('bugün bitmediyse bu akşama, bittiyse yarın akşama kurulur', () async {
    await finish('2027-01-01');
    expect(DailyReminderService.nextAt(DateTime(2027, 1, 2, 12)),
        DateTime(2027, 1, 2, 20));
    await finish('2027-01-02');
    expect(DailyReminderService.nextAt(DateTime(2027, 1, 2, 12)),
        DateTime(2027, 1, 3, 20));
  });

  test('saati geçtiyse ya da seri bozulduysa kurulmaz', () async {
    await finish('2027-01-01');
    expect(DailyReminderService.nextAt(DateTime(2027, 1, 2, 20)), isNull);
    expect(DailyReminderService.nextAt(DateTime(2027, 1, 3, 12)), isNull);
  });

  test('telefona günü, seriyi ve kalan süreyi bir kez gönderir', () async {
    await finish('2027-01-01');
    await finish('2027-01-02');
    await pumpEventQueue();
    final args = calls.last.arguments as Map;
    expect(calls.last.method, 'schedule');
    expect(args['day'], '2027-01-03');
    expect(args['title'], contains('2-day'));
    expect(args['delayMs'], const Duration(hours: 32).inMilliseconds);

    final count = calls.length;
    await DailyReminderService.refresh();
    expect(calls, hasLength(count));
  });

  test('ayar kapatılınca iptal edilir', () async {
    await finish('2027-01-01');
    SettingsController.settings.dailyReminder = false;
    await DailyReminderService.refresh();
    expect(calls.last.method, 'cancel');
  });

  test('izin yarış bitince yalnızca bir kez sorulur', () async {
    await DailyReminderService.askOnce();
    await DailyReminderService.askOnce();
    expect(calls.where((c) => c.method == 'requestPermission'), hasLength(1));
  });
}
