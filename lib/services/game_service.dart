import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:collection/collection.dart';

import 'package:geogame/app.dart';
import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/game_button.dart';
import 'package:geogame/models/game/guess_result.dart';
import 'package:geogame/models/game/border_path_data.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game_metadata.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/game_log_service.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/services/haptic_service.dart';
import 'package:geogame/services/question_factory.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/theme/app_theme.dart';

// ============================================================================
// GAME SERVICE
// ============================================================================

class GameService {
  static final math.Random _random = math.Random();
  static List<GameButton> _buttons = [];
  static final List<String> _distanceGuesses = [];

  // --- Shuffle Bag & Soru Seçim Hafızası ---
  static List<Country> _unaskedDeck = [];
  static final List<String> _recentTargetIso3s = [];
  static final List<String> _lastRoundOptionIso3s = [];
  static final List<String> _recentBorderPathStarts = [];
  static int _lastPoolSize = 0;

  static GameButton buttonAt(int index) => _buttons[index];
  static int get buttonCount => _buttons.length;

  @visibleForTesting
  static void debugSetButtons(List<GameButton> buttons) {
    _buttons = buttons;
    buttonsRevision.value++;
  }

  /// Şıkların durumu değiştiğinde artar; şık butonları bunu dinler.
  static final ValueNotifier<int> buttonsRevision = ValueNotifier<int>(0);

  /// Doğru şıkkın yeşil gösterildiği, yeni soruya geçilmeden önceki süre.
  static const Duration revealDuration = Duration(milliseconds: 700);

  /// Doğru cevap gösterilirken yeni dokunuşlar yok sayılır.
  static bool _isRevealing = false;

  static Map<String, Country>? _cachedCountryMap;
  static Map<String, Country> get _countryMap {
    if (_cachedCountryMap == null || _cachedCountryMap!.isEmpty) {
      _cachedCountryMap = {for (var c in Country.all) c.iso3: c};
    }
    return _cachedCountryMap!;
  }

  static GameType _currentGameType = GameType.flag;

  // --------------------------------------------------------------------------
  // GAME INITIALIZATION
  // --------------------------------------------------------------------------

  static Future<void> initializeGame(GameType type) async {
    _currentGameType = type;
    _isRevealing = false;
    // Oyun başladığında deste ve geçmişi temizle ki yeni taze bir deste oluşsun
    _unaskedDeck.clear();
    _lastRoundOptionIso3s.clear();
    _distanceGuesses.clear();
    _lastPoolSize = 0;

    final multiplier = poolMultiplier();
    final scores = getInitialScores(type, multiplier);
    debugPrint(
        '🎯 Havuz çarpanı: ${multiplier.toStringAsFixed(2)}x '
        '(${Country.activePool.length}/${Country.all.length} ülke) '
        '→ start=${scores['start']}, min=${scores['min']}, maxPenalty=${scores['maxPenalty']}');

    GameLogService.resetSession(
      startScore: scores['start']!,
      minScore: scores['min']!,
      maxWrongPenalty: scores['maxPenalty'],
    );

    // Cache'i temizle veya güncelle (Eğer ülke listesi değişmişse diye)
    _cachedCountryMap = null;

    // Bu oyunlar sorularını kendi denetleyicilerinde kurar.
    if (type != GameType.borderpath &&
        type != GameType.higherlower &&
        type != GameType.daily) {
      await startNewRound();
    }
  }

  /// Seçilen ülke havuzunun büyüklüğüne göre bir puan çarpanı döner.
  ///
  /// Formül: multiplier = (ratio × 0.7 + 0.3).clamp(0.3, 1.0)
  /// - BM dışı ülkeler dahil hepsi açık (250/250) → 1.0x (tam puan)
  /// - Varsayılan, BM üyeleri (193/250) → 0.84x
  /// - Minimum sınır              → 0.3x
  static double poolMultiplier() {
    final total = Country.all.length;
    final pool  = Country.activePool.length;
    if (total == 0) return 1.0;
    final ratio = pool / total;
    return (ratio * 0.7 + 0.3).clamp(0.3, 1.0);
  }

  /// Soruların verdiği puanın tam puana oranı, yüzde olarak.
  static int get scorePercent => (poolMultiplier() * 100).round();

  static Map<String, int> getInitialScores(GameType type, double multiplier) {
    switch (type) {
      case GameType.distance:
        return {
          'start': (300 * multiplier).round().clamp(60, 300),
          'min':   (100 * multiplier).round().clamp(20, 100),
          'maxPenalty': 20,
        };
      case GameType.borderpath:
        return {
          'start': (100 * multiplier).round().clamp(20, 100),
          'min':   (40  * multiplier).round().clamp(8,  40),
        };
      case GameType.higherlower:
        final score = higherLowerScore(0, multiplier: multiplier);
        return {'start': score, 'min': score};
      default: // capital, flag, borderline, findmap, coatofarms, notneighbor
        return {
          'start': (50  * multiplier).round().clamp(10, 50),
          'min':   (20  * multiplier).round().clamp(4,  20),
        };
    }
  }

  // --------------------------------------------------------------------------
  // ROUND MANAGEMENT
  // --------------------------------------------------------------------------

  static Future<void> startNewRound() async {
    debugPrint('🔄 Yeni soru seçiliyor...');

    if (_currentGameType == GameType.notneighbor) {
      _startNeighborRound();
      return;
    }

    // Arması ya da başkenti olmayan yer (ör. Antarktika) sorulursa soru
    // boş görünür.
    bool canAsk(Country c) => switch (_currentGameType) {
          GameType.coatofarms => c.coatOfArmsUrl.isNotEmpty,
          GameType.capital => c.capital.isNotEmpty,
          _ => true,
        };
    final pool = Country.activePool.where(canAsk).toList();
    final available =
        pool.length >= 4 ? pool : Country.all.where(canAsk).toList();

    if (available.length < 4) {
      debugPrint('⚠️ Yetersiz havuz boyutu: ${available.length}');
      // Fallback: Tüm ülkeleri kullan veya hata fırlat
      return;
    }

    // Deste boşsa veya havuz filtreleri değiştiyse desteyi yeniden doldur
    final bool poolChanged = _lastPoolSize != available.length ||
        _unaskedDeck.any((c) => !available.any((a) => a.iso3 == c.iso3));

    if (_unaskedDeck.isEmpty || poolChanged) {
      _lastPoolSize = available.length;
      final newDeck = List<Country>.from(available)..shuffle(_random);

      // Yeni destenin ilk çekilecek elemanı (son eleman), az önce sorulmuş ülkeyle
      // aynıysa üst üste gelmemesi için destenin içindeki farklı bir ülkeyle takas et
      if (_recentTargetIso3s.isNotEmpty && newDeck.length > 1) {
        final lastAsked = _recentTargetIso3s.last;
        if (newDeck.last.iso3 == lastAsked) {
          final swapIndex = _random.nextInt(newDeck.length - 1);
          final temp = newDeck.last;
          newDeck.last = newDeck[swapIndex];
          newDeck[swapIndex] = temp;
        }
      }
      _unaskedDeck = newDeck;
    }

    // Desteden sıradaki hedef ülkeyi çek (tüm havuz bitene kadar tekrar etmez)
    final target = _unaskedDeck.removeLast();
    Country.targetCountry = target;

    // Geçmiş tamponuna ekle (en fazla 15 eleman)
    _recentTargetIso3s.add(target.iso3);
    if (_recentTargetIso3s.length > 15) {
      _recentTargetIso3s.removeAt(0);
    }

    // Çeldiricileri optimize edilmiş algoritma ile seç
    final distractors = _getDistractors(available, target);

    // Seçenekleri oluştur ve karıştır
    final options = [target, ...distractors]..shuffle(_random);
    _buttons = GameButton.createButtons(options);
    buttonsRevision.value++;

    // Sonraki soruda aynı şıkların tekrar gelmemesi için son şıkları kaydet
    _lastRoundOptionIso3s
      ..clear()
      ..addAll(options.map((c) => c.iso3));

    GameLogService.startNewQuestion();
  }

  /// "Hangisi Komşu Değildir?" sorusunda komşuları sorulan ülke.
  static Country neighborSubject = Country.empty();
  static final List<String> _recentNeighborSubjects = [];

  /// Kıta ayarına bakılmadan sorulabilecek ülkeler.
  static List<Country> get _universe =>
      SettingsController.gameFilter.includeNonUN
          ? Country.all
          : Country.all.where((c) => c.isUNMember).toList();

  static void _startNeighborRound() {
    final universe = _universe;
    var subjects =
        QuestionFactory.neighborSubjects(Country.activePool, universe);
    // Okyanusya gibi kara komşusu az havuzlarda tüm ülkelerden sorulur.
    if (subjects.isEmpty) {
      subjects = QuestionFactory.neighborSubjects(universe, universe);
    }
    // Küçük havuzda hepsi yakın zamanda sorulmuştur; yalnız son yarısından
    // kaçınılır ki aynı ülke art arda gelmesin.
    final recent = _recentNeighborSubjects.reversed
        .where((iso3) => subjects.any((c) => c.iso3 == iso3))
        .take(subjects.length ~/ 2);
    final question = QuestionFactory.notNeighbor(
        subjects, universe, _random.nextInt,
        avoid: recent.toSet());
    if (question == null) return;

    neighborSubject = question.subject;
    _recentNeighborSubjects.add(question.subject.iso3);
    if (_recentNeighborSubjects.length > 15) {
      _recentNeighborSubjects.removeAt(0);
    }

    Country.targetCountry = question.answer;
    _buttons = GameButton.createButtons(question.options);
    buttonsRevision.value++;
    GameLogService.startNewQuestion();
  }

  /// Optimize edilmiş, tekrar önleyici çeldirici algoritması
  static List<Country> _getDistractors(
      List<Country> available, Country target) {
    // 1. Aynı kıtadan adayları filtrele
    final sameContinentCandidates = available
        .where((c) =>
            c.iso3 != target.iso3 &&
            c.continents.any((cont) => target.continents.contains(cont)))
        .toList();

    final distractors = <Country>[];

    // Bir önceki soruda şık olarak çıkmamış "taze" aynı kıta ülkelerini önceliklendir
    if (sameContinentCandidates.isNotEmpty) {
      final freshSameContinent = sameContinentCandidates
          .where((c) => !_lastRoundOptionIso3s.contains(c.iso3))
          .toList();

      if (freshSameContinent.length >= 3) {
        distractors.addAll(freshSameContinent.pickRandomCount(3, _random));
      } else {
        distractors.addAll(freshSameContinent);
        final remainingSameContinent = sameContinentCandidates
            .where((c) => !distractors.any((d) => d.iso3 == c.iso3))
            .toList();
        final neededFromSame = math.min(3 - distractors.length, remainingSameContinent.length);
        if (neededFromSame > 0) {
          distractors.addAll(
              remainingSameContinent.pickRandomCount(neededFromSame, _random));
        }
      }
    }

    // 2. Eğer aynı kıtadan 3 tane çıkmadıysa, kalan havuzdan tamamla
    if (distractors.length < 3) {
      final needed = 3 - distractors.length;
      final otherCandidates = available
          .where((c) =>
              c.iso3 != target.iso3 &&
              !distractors.any((d) => d.iso3 == c.iso3))
          .toList();

      // Havuzdan da öncelikle önceki soruda şıklarda yer almamış ülkeleri seç
      final freshOther = otherCandidates
          .where((c) => !_lastRoundOptionIso3s.contains(c.iso3))
          .toList();

      if (freshOther.length >= needed) {
        distractors.addAll(freshOther.pickRandomCount(needed, _random));
      } else {
        distractors.addAll(freshOther);
        final stillNeeded = 3 - distractors.length;
        final restCandidates = otherCandidates
            .where((c) => !distractors.any((d) => d.iso3 == c.iso3))
            .toList();
        if (stillNeeded > 0 && restCandidates.isNotEmpty) {
          distractors.addAll(restCandidates.pickRandomCount(
              math.min(stillNeeded, restCandidates.length), _random));
        }
      }
    }

    return distractors;
  }

  // --------------------------------------------------------------------------
  // STANDARD GAME CHECK
  // --------------------------------------------------------------------------

  static Future<bool> checkStandardAnswer(
      String? guessIso3, GameType type, int? buttonIndex) async {
    if (_isRevealing) return false;

    final isCorrect =
        guessIso3 != null && guessIso3 == Country.targetCountry.iso3;
    final bool isButtonMode =
        !type.hasTypingMode || SettingsController.gameFilter.isButtonMode;

    if (isCorrect) {
      _isRevealing = true;
      final sessionId = GameSession.current.sessionId;
      HapticService.correct();
      if (isButtonMode) {
        _markButton(buttonIndex, AnswerState.correct);
      } else {
        showCorrectSnackBar(Country.targetCountry
            .getLocalizedName(SettingsController.settings.language));
      }

      final saving = _saveCorrect(
        type.key,
        _buttons.map((b) => b.country.iso3).toList(),
      );
      // Yazarak oynarken kayıt beklenmez; o sırada basılan Pas soru atlatırdı.
      if (isButtonMode) {
        await Future.wait([saving, Future<void>.delayed(revealDuration)]);
      }

      // Beklerken oyundan çıkıldıysa başka oyunun sorusunu değiştirme.
      if (GameSession.current.sessionId != sessionId) return false;
      _isRevealing = false;
      await startNewRound();
      return true;
    } else {
      HapticService.wrong();
      GameSession.current.submitWrong();
      if (isButtonMode) {
        _markButton(buttonIndex, AnswerState.wrong);
      } else {
        _showSnackBar(
          '${Localization.current.gameCommonWrongTryAgain}'
          '${GameSession.current.currentQuestionScore}',
          icon: Icons.cancel,
          color: AppColors.danger,
        );
      }
      return false;
    }
  }

  /// Puanı hemen verir; dönen iş yalnızca kaydın yazılmasıdır. Kayıt hatası
  /// oyunu bitmiş soruda kilitli bırakmaz.
  static Future<void> _saveCorrect(String gameType, List<String> options) async {
    final result = GameSession.current.submitCorrect();
    try {
      await GameLogService.logQuestion(
        gameType: gameType,
        correctAnswer: Country.targetCountry.iso3,
        options: options,
        result: result,
      );
    } catch (e) {
      debugPrint('❌ Question log error: $e');
    }
  }

  static void _markButton(int? buttonIndex, AnswerState state) {
    if (buttonIndex != null &&
        buttonIndex >= 0 &&
        buttonIndex < _buttons.length) {
      _buttons[buttonIndex].state = state;
      buttonsRevision.value++;
    }
  }

  static Future<String> handlePass() async {
    HapticService.pass();
    _distanceGuesses.clear();
    GameSession.current.submitPass();
    final passCountryName = Country.targetCountry
        .getLocalizedName(SettingsController.settings.language);
    await startNewRound();
    return passCountryName;
  }

  // --------------------------------------------------------------------------
  // DISTANCE GAME
  // --------------------------------------------------------------------------

  /// [selected] listeden seçilen ülkedir; verilmezse ada bakılır.
  static Future<GuessResultModel?> processDistanceGuess(String inputText,
      {Country? selected}) async {
    if (inputText.isEmpty) return null;

    final guessedCountry = selected ?? _findCountryByName(inputText);
    if (guessedCountry == null) {
      debugPrint('❌ Country didn\'t find: $inputText');
      return null;
    }

    Country.tempCountry = guessedCountry;
    _distanceGuesses.add(guessedCountry.iso3);

    final target = Country.targetCountry;

    // Mesafeyi ve yönü hesapla
    final distance = distanceKm(
      guessedCountry.latitude,
      guessedCountry.longitude,
      target.latitude,
      target.longitude,
    );

    final directionData = _calculateBearing(
      guessedCountry.latitude,
      guessedCountry.longitude,
      target.latitude,
      target.longitude,
    );

    final isCorrect = guessedCountry.iso3 == target.iso3;

    if (isCorrect) {
      HapticService.correct();
      final countryName =
          target.getLocalizedName(SettingsController.settings.language);
      showCorrectSnackBar(countryName);

      unawaited(_saveCorrect('distance', List.of(_distanceGuesses)));
      _distanceGuesses.clear();
      await startNewRound();
    } else {
      HapticService.wrong();
      GameSession.current.submitWrong();
    }

    return GuessResultModel(
      countryName:
          guessedCountry.getLocalizedName(SettingsController.settings.language),
      distanceKm: distance,
      directionText: directionData.directionText,
      bearing: directionData.bearing,
      isCorrect: isCorrect,
    );
  }

  static Country? _findCountryByName(String name) {
    final input = name.toLowerCase().trim();
    final lang = SettingsController.settings.language;
    return Country.all.firstWhereOrNull(
      (c) =>
          c.getLocalizedName(lang).toLowerCase().trim() == input ||
          c.englishName.toLowerCase().trim() == input,
    );
  }

  // --------------------------------------------------------------------------
  // BORDER PATH GAME (Optimized)
  // --------------------------------------------------------------------------

  /// Seçili kıtalarda yol kurulamıyorsa (ör. yalnız Antarktika) tüm
  /// ülkelerden sorulur.
  static BorderPathGameData? createBorderPathGame() =>
      _borderPathFrom(Country.activePool) ?? _borderPathFrom(_universe);

  static BorderPathGameData? _borderPathFrom(List<Country> pool) {
    final connectedCountries = pool.where((c) => c.borders.isNotEmpty).toList();

    if (connectedCountries.length < 2) return null;

    // Son sorulmamış başlangıç ülkelerini önceliklendir (aynı soru tekrarını engeller)
    final freshStartCandidates = connectedCountries
        .where((c) => !_recentBorderPathStarts.contains(c.iso3))
        .toList();
    final startPool = freshStartCandidates.length >= 2
        ? freshStartCandidates
        : connectedCountries;

    // Deneme sayısını sınırlayarak sonsuz döngüyü engelle
    for (int i = 0; i < 20; i++) {
      final startCountry = startPool.pickRandom(_random);

      // BFS ile erişilebilir mesafeleri al
      // NOT: _countryMap artık önbellekten geliyor, performans kaybı yok.
      final reachableDistances = _bfsDistances(startCountry);

      // Hedefleri filtrele (Mesafe 2-5 arası)
      final validTargets = connectedCountries.where((c) {
        if (c.iso3 == startCountry.iso3) return false;
        final dist = reachableDistances[c.iso3];
        return dist != null && dist >= 2 && dist <= 5;
      }).toList();

      if (validTargets.isNotEmpty) {
        final targetCountry = validTargets.pickRandom(_random);

        _recentBorderPathStarts.add(startCountry.iso3);
        if (_recentBorderPathStarts.length > 5) {
          _recentBorderPathStarts.removeAt(0);
        }

        return BorderPathGameData(
          startCountry: startCountry,
          targetCountry: targetCountry,
          optimalPathLength: reachableDistances[targetCountry.iso3]!,
        );
      }
    }
    return null;
  }

  /// BFS Algoritması (Optimize Edilmiş)
  static Map<String, int> _bfsDistances(Country start) {
    final distances = <String, int>{start.iso3: 0};
    final queue = <String>[
      start.iso3
    ]; // Queue'da sadece ISO string tutmak daha hafiftir

    // Cachelenmiş haritayı kullan
    final map = _countryMap;

    var head = 0;
    while (head < queue.length) {
      final currentIso = queue[head++];
      final currentDist = distances[currentIso]!;

      // Haritadan ülkeyi güvenli çek
      final currentCountry = map[currentIso];
      if (currentCountry == null) continue;

      for (var neighborIso in currentCountry.borders) {
        if (!distances.containsKey(neighborIso)) {
          // Komşunun geçerli bir ülke olup olmadığını kontrol et (Veri tutarlılığı için)
          if (map.containsKey(neighborIso)) {
            distances[neighborIso] = currentDist + 1;
            queue.add(neighborIso);
          }
        }
      }
    }
    return distances;
  }

  static Future<void> completeBorderPathGame(
      int moves, int optimalMoves,
      {Country? targetCountry, Country? startCountry}) async {
    final country = targetCountry ?? Country.targetCountry;
    final countryName =
        country.getLocalizedName(SettingsController.settings.language);
    if (countryName.isNotEmpty) {
      showCorrectSnackBar(countryName);
    }

    final scoreEarned = calculateBorderPathScore(moves, optimalMoves);
    final wrongCount = math.max(0, moves - optimalMoves);
    final options = startCountry != null
        ? [startCountry.iso3, country.iso3]
        : [country.iso3];

    final result = GameSession.current.submitCorrect(
      customScore: scoreEarned,
      customWrongCount: wrongCount,
    );

    await GameLogService.logQuestion(
      gameType: 'borderpath',
      correctAnswer: country.iso3,
      options: options,
      result: result,
    );
  }

  /// Doğru cevap verildiğinde alttan yeşil bildirim (SnackBar) gösterir.
  static void showCorrectSnackBar(String countryName) {
    _showSnackBar(
      countryName.isNotEmpty
          ? Localization.current.gameCommonCorrectMsg(countryName)
          : Localization.current.gameCommonCongratulations,
      icon: Icons.check_circle,
      color: AppColors.success,
    );
  }

  static void _showSnackBar(
    String message, {
    required IconData icon,
    required Color color,
  }) {
    final messenger = Geogame.messengerKey.currentState;
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: AppFont.sm,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // --------------------------------------------------------------------------
  // BORDER PATH HELPERS
  // --------------------------------------------------------------------------

  /// Verilen ülke listesindeki son ülkenin komşularını döner.
  /// [currentPath] mevcut yolda ziyaret edilen ülkeler.
  /// Zaten ziyaret edilenler hariç tutulur ve isme göre sıralanır.
  static List<Country> getAvailableNeighbors(List<Country> currentPath) {
    if (currentPath.isEmpty) return [];

    final Country lastCountry = currentPath.last;
    final List<Country> neighbors = [];

    for (String borderIso3 in lastCountry.borders) {
      final Country? neighbor =
          Country.all.where((c) => c.iso3 == borderIso3).firstOrNull;

      if (neighbor != null && !currentPath.contains(neighbor)) {
        neighbors.add(neighbor);
      }
    }

    // İsme göre sırala (mevcut dile göre)
    neighbors.sort((a, b) => a
        .getLocalizedName(SettingsController.settings.language)
        .compareTo(b.getLocalizedName(SettingsController.settings.language)));

    return neighbors;
  }

  /// Verilen ülkenin mevcut yoldaki son ülkenin komşusu olup olmadığını kontrol eder.
  static bool isValidNeighborMove(List<Country> currentPath, Country country) {
    if (currentPath.isEmpty) return false;

    final Country lastCountry = currentPath.last;
    return lastCountry.borders.contains(country.iso3) &&
        !currentPath.any((c) => c.iso3 == country.iso3);
  }

  /// Border Path skoru hesaplar.
  ///
  /// Havuz çarpanı uygulanır: küçük havuzda tam skor bile düşük kalır.
  static int calculateBorderPathScore(int moves, int optimalMoves,
      {double? multiplier}) {
    final m = multiplier ?? poolMultiplier();
    final int wrongCount = (moves - optimalMoves).clamp(0, 1000);
    final rawScore = (100 - wrongCount * 10).clamp(20, 100);
    return (rawScore * m).round().clamp((20 * m).round(), 100);
  }

  /// "Büyük mü Küçük mü?" puanı: seri uzadıkça artar, [streak] bu cevaptan
  /// önceki seridir.
  static int higherLowerScore(int streak, {double? multiplier}) {
    final m = multiplier ?? poolMultiplier();
    return (math.min(20 + streak * 5, 50) * m).round();
  }

  /// Border Path performans metnini döner.
  static String getBorderPathPerformanceKey(int score) {
    if (score == 100) return 'game_borderpath.perf_perfect';
    if (score >= 80) return 'game_borderpath.perf_great';
    if (score >= 60) return 'game_borderpath.perf_good';
    return 'game_borderpath.perf_try_harder';
  }

  // --------------------------------------------------------------------------
  // MATH HELPERS
  // --------------------------------------------------------------------------

  /// İki nokta arasındaki kuş uçuşu mesafe.
  static double distanceKm(
      double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0; // Dünya yarıçapı (km)
    double toRad(double d) => d * math.pi / 180.0;

    final dLat = toRad(lat2 - lat1);
    final dLon = toRad(lon2 - lon1);

    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(toRad(lat1)) *
            math.cos(toRad(lat2)) *
            math.pow(math.sin(dLon / 2), 2);

    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return (r * c).roundToDouble(); // Virgülden sonrasını temizle
  }

  static ({String directionText, double bearing}) _calculateBearing(
      double lat1, double lon1, double lat2, double lon2) {
    double toRad(double d) => d * math.pi / 180.0;
    double toDeg(double r) => r * 180.0 / math.pi;

    final phi1 = toRad(lat1);
    final phi2 = toRad(lat2);
    final dLon = toRad(lon2 - lon1);

    final y = math.sin(dLon) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(dLon);

    final bearing = (toDeg(math.atan2(y, x)) + 360) % 360;

    // Yön metnini belirle (Record pattern)
    const sectors = [
      'north',
      'north_east',
      'east',
      'south_east',
      'south',
      'south_west',
      'west',
      'north_west',
    ];

    // 360 dereceyi 8 dilime böl (her biri 45 derece)
    // +22.5 ofseti kaydırarak dilimleri ortalarız (Örn: North 337.5 - 22.5 arasıdır)
    final index = ((bearing + 22.5) / 45.0).floor() % 8;

    return (
      directionText: Localization.current.directionName(sectors[index]),
      bearing: bearing
    );
  }
}

// ============================================================================
// HELPER EXTENSIONS 
// ============================================================================

extension ListRandomExtension<T> on List<T> {
  /// Listeden rastgele bir eleman döner
  T pickRandom(math.Random random) {
    return this[random.nextInt(length)];
  }

  /// Listeden rastgele [count] adet benzersiz eleman seçer
  List<T> pickRandomCount(int count, math.Random random) {
    if (isEmpty) return [];
    if (length <= count) return List.from(this)..shuffle(random);

    final temp = List<T>.from(this)..shuffle(random);
    return temp.take(count).toList();
  }
}
