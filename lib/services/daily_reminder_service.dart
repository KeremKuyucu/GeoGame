import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:geogame/config/supabase_config.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/daily_challenge_service.dart';
import 'package:geogame/services/localization_service.dart';

/// Süren gün serisi için akşam tek bir hatırlatma kurar (yalnızca Android).
///
/// Bildirimi DailyReminderWorker.kt gösterir; göstermeden önce o günün yarışı
/// başka cihazda bitmiş mi diye sunucuya bakar. Seri bozulunca yenisi
/// kurulmaz, yani oynamayan oyuncuya ikinci bildirim gitmez.
abstract final class DailyReminderService {
  static const int hour = 20;
  static const String _askedKey = 'daily_reminder_asked';

  @visibleForTesting
  static const MethodChannel channel = MethodChannel('geogame/daily_reminder');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Map<String, Object?>? _scheduled;

  /// Seri ya da dil değiştikçe hatırlatmayı günceller.
  static Future<void> start() {
    _scheduled = null;
    for (final source in <Listenable>[
      DailyChallengeService.revision,
      Localization.localeNotifier,
    ]) {
      source
        ..removeListener(refresh)
        ..addListener(refresh);
    }
    return refresh();
  }

  /// Sıradaki hatırlatmanın zamanı; gerek yoksa null.
  @visibleForTesting
  static DateTime? nextAt(DateTime now) {
    final today = DailyChallengeService.dayKey(now);
    if (!SettingsController.settings.dailyReminder ||
        DailyChallengeService.streakOn(today) == 0) {
      return null;
    }
    final daysLater = DailyChallengeService.isFinished(today) ? 1 : 0;
    final at = DateTime(now.year, now.month, now.day + daysLater, hour);
    return at.isAfter(now) ? at : null;
  }

  static Future<void> refresh() async {
    if (!isSupported) return;
    final now = DailyChallengeService.clock();
    final at = nextAt(now);
    if (at == null) {
      _scheduled = null;
      await _invoke('cancel');
      return;
    }

    final l10n = Localization.current;
    final today = DailyChallengeService.dayKey(now);
    final reminder = <String, Object?>{
      'day': DailyChallengeService.dayKey(at),
      'title': l10n.dailyReminderTitle(DailyChallengeService.streakOn(today)),
      'body': l10n.gameDailyReady(DailyChallengeService.questionCount),
      'channelName': l10n.settingsDailyReminder,
      'checkKey': DailyChallengeService.checkKey,
      'url': SupabaseConfig.url,
      'apiKey': SupabaseConfig.publishableKey,
    };
    if (mapEquals(reminder, _scheduled)) return;
    _scheduled = reminder;
    await _invoke(
        'schedule', {...reminder, 'delayMs': at.difference(now).inMilliseconds});
  }

  static Future<bool> hasPermission() async =>
      isSupported && (await _invoke('hasPermission') ?? false);

  /// İlk günlük yarış bitince bir kez sorar.
  static Future<void> askOnce() async {
    if (!isSupported || !SettingsController.settings.dailyReminder) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_askedKey) ?? false) return;
    await prefs.setBool(_askedKey, true);
    await _invoke('requestPermission', {'openSettings': false});
  }

  /// Ayarlardan açılınca sorar; Android artık sormuyorsa bildirim ayarını açar.
  static Future<bool> requestPermission() async =>
      await _invoke('requestPermission', {'openSettings': true}) ?? false;

  static Future<bool?> _invoke(String method, [Object? arguments]) async {
    try {
      return await channel.invokeMethod<bool>(method, arguments);
    } catch (e) {
      debugPrint('❌ Daily reminder error ($method): $e');
      return null;
    }
  }
}
