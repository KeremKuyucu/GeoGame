import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:geogame/models/game_metadata.dart';

/// Lobideki öne çıkan kart için son oynanan oyunu hatırlar.
abstract final class LastGameService {
  static const String _key = 'last_game_type';

  /// Öne çıkan kartta yer alabilen modlar. Günlük yarışın lobide kendi kartı
  /// var ve günde bir kez oynanır.
  static final List<GameType> modes = [
    for (final type in GameType.values)
      if (type != GameType.daily) type,
  ];

  static final ValueNotifier<GameType?> notifier =
      ValueNotifier<GameType?>(null);

  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      notifier.value =
          modes.where((t) => t.key == saved).firstOrNull;
    } catch (e) {
      debugPrint('❌ Last game load error: $e');
    }
  }

  static Future<void> remember(GameType type) async {
    if (type == GameType.daily) return;
    notifier.value = type;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, type.key);
    } catch (e) {
      debugPrint('❌ Last game save error: $e');
    }
  }

  /// Henüz oyun oynanmadıysa öne çıkarılan, her gün değişen mod.
  static GameType modeOfTheDay([DateTime? now]) {
    final date = now ?? DateTime.now();
    final day = DateTime.utc(date.year, date.month, date.day)
        .difference(DateTime.utc(2024))
        .inDays;
    return modes[day % modes.length];
  }
}
