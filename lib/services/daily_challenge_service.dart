import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/quiz_question.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/auth_service.dart';
import 'package:geogame/services/question_factory.dart';
import 'package:geogame/services/seeded_random.dart';
import 'package:geogame/services/telemetry_service.dart';

/// Günlük yarış: sorular tarihten üretilir. Sonuç ve gün serisi cihazda durur,
/// giriş yapılmışsa hesapla eşitlenir.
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
  static const String _table = 'geogame_daily_progress';

  static _Progress _progress = _Progress();

  /// Kaydın ait olduğu hesap. Misafir kaydı ilk giriş yapan hesaba geçer;
  /// çıkış yapılınca kayıt aynı hesapta kalır.
  static String? _owner;

  /// Hatırlatma, oturum açmadan yalnızca "gün bitti mi" diye bununla sorar.
  static String? _checkKey;
  static String? get checkKey => _checkKey;

  static Future<void>? _activeSync;

  /// Sonuç değişince artar; lobi kartı bunu dinler.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static Future<void> load() async {
    _progress = _Progress();
    _owner = null;
    _checkKey = null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw != null) {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        _progress = _Progress.fromJson(data);
        _owner = data['owner_id'] as String?;
        _checkKey = data['check_key'] as String?;
      }
    } catch (e) {
      debugPrint('❌ Daily challenge load error: $e');
    }
    revision.value++;
  }

  static Future<void> _save() async {
    try {
      final data = jsonEncode({
        ..._progress.toJson(),
        'owner_id': _owner,
        'check_key': _checkKey,
      });
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, data);
    } catch (e) {
      debugPrint('❌ Daily challenge save error: $e');
    }
  }

  static List<bool> answersOf(String day) =>
      [for (final c in (_progress.days[day] ?? '').split('')) c == '1'];

  static int correctCountOf(String day) =>
      answersOf(day).where((correct) => correct).length;

  static int scoreOf(String day) => correctCountOf(day) * pointsPerCorrect;

  static bool isFinished(String day) => _progress.isFinished(day);

  static int get bestStreak => _progress.bestStreak;

  /// [day] gününde geçerli seri. Dün bitirildiyse bugün henüz bozulmamıştır.
  static int streakOn(String day) => _progress.streakOn(day);

  /// [index] numaralı sorunun cevabını kaydeder. Soru daha önce cevaplandıysa
  /// false döner; çağıran o zaman puan vermemelidir.
  static Future<bool> recordAnswer(String day, int index, bool correct) async {
    final answers = _progress.days[day] ?? '';
    if (index != answers.length || index >= questionCount) return false;

    _progress.record(day, answers + (correct ? '1' : '0'));
    revision.value++;
    await _save();
    return true;
  }

  // --------------------------------------------------------------------------
  // HESAPLA EŞİTLEME
  // --------------------------------------------------------------------------

  static String? get _currentUserId {
    try {
      return AuthService.currentUserId;
    } catch (_) {
      return null; // Supabase başlatılamadı.
    }
  }

  /// Hesaptaki kayıtla cihazdakini birleştirir ve sonucu iki tarafa da yazar.
  /// Misafirken ya da bağlantı yokken cihazdaki kayıt olduğu gibi kalır.
  static Future<void> sync() =>
      _activeSync ??= _sync().whenComplete(() => _activeSync = null);

  static Future<void> _sync() async {
    try {
      // Eşitleme sürerken hesap değiştiyse yeni hesap için baştan yapılır.
      for (var uid = _currentUserId; uid != null;) {
        await _syncAs(uid);
        final current = _currentUserId;
        if (current == uid) return;
        uid = current;
      }
    } catch (e) {
      debugPrint('❌ Daily challenge sync error: $e');
      if (e is PostgrestException) {
        TelemetryService.sendError(
          event: 'daily_sync_error',
          error: e,
          metadata: {'code': e.code},
        );
      }
    }
  }

  static Future<void> _syncAs(String uid) async {
    await _switchOwner(uid);

    final table = Supabase.instance.client.from(_table);
    final row = await table
        .select('days, streak, streak_day, best_streak')
        .eq('user_id', uid)
        .maybeSingle()
        .timeout(const Duration(seconds: 10));
    if (_currentUserId != uid) return;

    var onServer = _Progress();
    if (row != null) {
      onServer = _Progress.fromJson(row);
      final merged = _progress.mergedWith(onServer);
      if (!merged.sameAs(_progress)) {
        _progress = merged;
        revision.value++;
        await _save();
      }
    }

    // Gönderim sürerken verilen cevaplar da gitsin.
    while (_currentUserId == uid && !_progress.sameAs(onServer)) {
      final sent = _progress.copy();
      await table.upsert({
        'user_id': uid,
        ...sent.toJson(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).timeout(const Duration(seconds: 10));
      onServer = sent;
    }
    if (_checkKey == null) await _loadCheckKey(uid);
  }

  static Future<void> _loadCheckKey(String uid) async {
    final row = await Supabase.instance.client
        .from(_table)
        .select('check_key')
        .eq('user_id', uid)
        .maybeSingle()
        .timeout(const Duration(seconds: 10));
    final key = row?['check_key'] as String?;
    if (key == null || _currentUserId != uid) return;
    _checkKey = key;
    revision.value++;
    await _save();
  }

  /// Başka hesaba geçilirse öncekinin kaydı ona karışmaz; henüz gönderilmemiş
  /// olabileceği için cihazda saklanır.
  static Future<void> _switchOwner(String uid) async {
    if (_owner == uid) return;
    if (_owner != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          '${_key}_$_owner', jsonEncode(_progress.toJson()));
      final own = prefs.getString('${_key}_$uid');
      _progress = own == null
          ? _Progress()
          : _Progress.fromJson(jsonDecode(own) as Map<String, dynamic>);
      revision.value++;
    }
    _owner = uid;
    _checkKey = null;
    await _save();
  }
}

/// Bir oyuncunun cevapları ve gün serisi.
class _Progress {
  /// Eski günler silinir; saat geri alınsa da yakın günler tekrar oynanamaz.
  static const int _keptDays = 60;

  /// Gün → cevaplar. '1' doğru, '0' yanlış; örnek: "1101".
  final Map<String, String> days;
  int streak;
  String streakDay;
  int bestStreak;

  _Progress({
    Map<String, String>? days,
    this.streak = 0,
    this.streakDay = '',
    this.bestStreak = 0,
  }) : days = days ?? {};

  factory _Progress.fromJson(Map<String, dynamic> data) {
    final days = Map<String, String>.from(data['days'] as Map);
    final streakDay = data['streak_day'] as String? ?? '';
    // Gün bozuksa seri yüklenmez.
    if (DateTime.tryParse(streakDay) == null) return _Progress(days: days);
    return _Progress(
      days: days,
      streak: data['streak'] as int,
      streakDay: streakDay,
      bestStreak: data['best_streak'] as int,
    );
  }

  Map<String, dynamic> toJson() => {
        'days': days,
        'streak': streak,
        'streak_day': streakDay.isEmpty ? null : streakDay,
        'best_streak': bestStreak,
      };

  _Progress copy() => _Progress(
        days: {...days},
        streak: streak,
        streakDay: streakDay,
        bestStreak: bestStreak,
      );

  bool sameAs(_Progress other) =>
      mapEquals(days, other.days) &&
      streak == other.streak &&
      streakDay == other.streakDay &&
      bestStreak == other.bestStreak;

  bool isFinished(String day) =>
      (days[day]?.length ?? 0) >= DailyChallengeService.questionCount;

  int streakOn(String day) =>
      streakDay.isNotEmpty && _dayNumber(day) - _dayNumber(streakDay) <= 1
          ? streak
          : 0;

  void record(String day, String answers) {
    days[day] = answers;
    if (isFinished(day)) _extendStreak(day);
    _dropOldDays(keep: day);
  }

  void _extendStreak(String day) {
    final gap = streakDay.isEmpty
        ? null
        : _dayNumber(day) - _dayNumber(streakDay);
    // Saati geri alıp eski bir günü oynamak seriyi değiştirmez.
    if (gap != null && gap <= 0) return;
    streak = gap == 1 ? streak + 1 : 1;
    streakDay = day;
    bestStreak = max(bestStreak, streak);
  }

  void _dropOldDays({String? keep}) {
    if (days.length <= _keptDays) return;
    final oldestFirst = days.keys.toList()..sort();
    for (final old in oldestFirst.take(days.length - _keptDays)) {
      if (old != keep) days.remove(old);
    }
  }

  /// İki cihazın kaydını birleştirir; hangi taraftan çağrıldığı fark etmez.
  _Progress mergedWith(_Progress other) {
    final merged = copy();
    other.days.forEach((day, answers) {
      final mine = merged.days[day] ?? '';
      // Günü daha ileri götüren geçerli; eşitse iki cihaz aynısını seçsin.
      if (answers.length > mine.length ||
          (answers.length == mine.length && answers.compareTo(mine) > 0)) {
        merged.days[day] = answers;
      }
    });
    merged._mergeStreak(other);
    merged._dropOldDays();
    return merged;
  }

  void _mergeStreak(_Progress other) {
    bestStreak = max(bestStreak, other.bestStreak);
    if (streakDay.isEmpty && other.streakDay.isEmpty) return;

    // Serinin kapsadığı günler: [start, end].
    final runs = [
      for (final p in [this, other])
        if (p.streakDay.isNotEmpty)
          (
            start: _dayNumber(p.streakDay) - p.streak + 1,
            end: _dayNumber(p.streakDay),
          ),
    ]..sort((a, b) => b.end.compareTo(a.end));

    final end = runs.first.end;
    var start = runs.first.start;
    // Bir gün telefonda, ertesi gün tablette oynandıysa seri sürer.
    if (runs.last.end >= start - 1) start = min(start, runs.last.start);
    while (isFinished(_dayOf(start - 1))) {
      start--;
    }

    streakDay = _dayOf(end);
    streak = end - start + 1;
    bestStreak = max(bestStreak, streak);
  }

  static final DateTime _epoch = DateTime.utc(2024);

  static int _dayNumber(String day) =>
      DateTime.parse('${day}T00:00:00Z').difference(_epoch).inDays;

  static String _dayOf(int number) =>
      DailyChallengeService.dayKey(_epoch.add(Duration(days: number)));
}
