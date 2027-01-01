import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/quiz_question.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/question_factory.dart';
import 'package:geogame/services/seeded_random.dart';

/// Günlük yarış: sorular tarihten üretilir, sonuç ve gün serisi cihazda durur.
///
/// Gün, cihazın yerel takvim tarihidir: yarış herkeste kendi gece yarısında
/// yenilenir ve aynı tarihte herkese aynı sorular çıkar.
abstract final class DailyChallengeService {
  static const int pointsPerCorrect = 50;

  static const List<GameType> _types = [
    GameType.flag,
    GameType.flag,
    GameType.capital,
    GameType.capital,
    GameType.coatofarms,
    GameType.coatofarms,
    GameType.higherlower,
    GameType.higherlower,
    GameType.notneighbor,
    GameType.notneighbor,
  ];

  static int get questionCount => _types.length;

  // --------------------------------------------------------------------------
  // SORULAR
  // --------------------------------------------------------------------------

  static String dayKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  /// Testler günü ileri alabilsin diye değiştirilebilir.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  static String get today => dayKey(clock());

  /// [day] gününün soruları. Oyuncunun kıta ayarından etkilenmez.
  ///
  /// Buradaki ya da [QuestionFactory] içindeki bir seçim adımı değişirse o
  /// günün soruları sürümler arasında farklılaşır; tohumdaki sürüm artırılmalı.
  static List<QuizQuestion> questionsFor(String day) {
    final random = SeededRandom('geogame-daily-2-$day');
    final pool = Country.all.where((c) => c.isUNMember).toList()
      ..sort((a, b) => a.iso3.compareTo(b.iso3));
    final used = <String>{};
    final metrics = CompareMetric.values.shuffledWith(random.nextInt);

    final questions = <QuizQuestion>[];
    for (final type in _types.shuffledWith(random.nextInt)) {
      final question = switch (type) {
        GameType.higherlower => QuestionFactory.compare(
            pool,
            random.nextInt,
            metric: metrics.removeLast(),
            avoid: used,
          ),
        GameType.notneighbor => QuestionFactory.notNeighbor(
            pool,
            pool,
            random.nextInt,
            avoid: used,
          ),
        _ => QuestionFactory.identify(type, pool, random.nextInt, avoid: used),
      };
      if (question == null) continue;
      questions.add(question);
      used.add(question.subject.iso3);
      if (type == GameType.higherlower) {
        used.addAll(question.options.map((c) => c.iso3));
      }
    }
    return questions;
  }

  // --------------------------------------------------------------------------
  // SONUÇ VE GÜN SERİSİ
  // --------------------------------------------------------------------------

  static const String _key = 'daily_challenge';

  /// Eski günler silinir; saat geri alınsa da yakın günler tekrar oynanamaz.
  static const int _keptDays = 60;

  /// Gün → cevaplar. '1' doğru, '0' yanlış; örnek: "1101".
  static Map<String, String> _days = {};
  static int _streak = 0;
  static String _streakDay = '';
  static int _bestStreak = 0;

  /// Sonuç değişince artar; lobi kartı bunu dinler.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static Future<void> load() async {
    _days = {};
    _streak = 0;
    _streakDay = '';
    _bestStreak = 0;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        _days = Map<String, String>.from(data['days'] as Map);
        final streakDay = data['streak_day'] as String;
        if (streakDay.isNotEmpty) {
          _dayNumber(streakDay); // Bozuksa seri yüklenmez.
          _streak = data['streak'] as int;
          _bestStreak = data['best_streak'] as int;
          _streakDay = streakDay;
        }
      }
    } catch (e) {
      debugPrint('❌ Daily challenge load error: $e');
    }
    revision.value++;
  }

  static List<bool> answersOf(String day) =>
      [for (final c in (_days[day] ?? '').split('')) c == '1'];

  static int correctCountOf(String day) =>
      answersOf(day).where((correct) => correct).length;

  static int scoreOf(String day) => correctCountOf(day) * pointsPerCorrect;

  static bool isFinished(String day) => answersOf(day).length >= questionCount;

  static int get bestStreak => _bestStreak;

  /// [day] gününde geçerli seri. Dün bitirildiyse bugün henüz bozulmamıştır.
  static int streakOn(String day) =>
      _streakDay.isNotEmpty && _dayNumber(day) - _dayNumber(_streakDay) <= 1
          ? _streak
          : 0;

  static int _dayNumber(String day) => DateTime.parse('${day}T00:00:00Z')
      .difference(DateTime.utc(2024))
      .inDays;

  /// [index] numaralı sorunun cevabını kaydeder. Soru daha önce cevaplandıysa
  /// false döner; çağıran o zaman puan vermemelidir.
  static Future<bool> recordAnswer(String day, int index, bool correct) async {
    final answers = _days[day] ?? '';
    if (index != answers.length || index >= questionCount) return false;

    _days[day] = answers + (correct ? '1' : '0');
    if (isFinished(day)) _extendStreak(day);
    if (_days.length > _keptDays) {
      final oldestFirst = _days.keys.toList()..sort();
      for (final old in oldestFirst.take(_days.length - _keptDays)) {
        if (old != day) _days.remove(old);
      }
    }
    revision.value++;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode({
          'days': _days,
          'streak': _streak,
          'streak_day': _streakDay,
          'best_streak': _bestStreak,
        }),
      );
    } catch (e) {
      debugPrint('❌ Daily challenge save error: $e');
    }
    return true;
  }

  static void _extendStreak(String day) {
    final gap = _streakDay.isEmpty
        ? null
        : _dayNumber(day) - _dayNumber(_streakDay);
    // Saati geri alıp eski bir günü oynamak seriyi değiştirmez.
    if (gap != null && gap <= 0) return;
    _streak = gap == 1 ? _streak + 1 : 1;
    _streakDay = day;
    if (_streak > _bestStreak) _bestStreak = _streak;
  }
}
