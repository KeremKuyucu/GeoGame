import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game/quiz_question.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_log_service.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/haptic_service.dart';
import 'package:geogame/services/question_factory.dart';
import 'package:geogame/services/seeded_random.dart';

class HigherLowerController {
  static const String _bestStreakKey = 'higherlower_best_streak';

  final math.Random _random = math.Random();
  final List<String> _recent = [];

  QuizQuestion? question;

  /// Seçilen kart; cevap verilmeden önce null.
  int? selected;
  int bestStreak = 0;

  /// Sunucu her kaydı bir doğru cevap sayar, bu yüzden yanlışlar ayrı
  /// gönderilmez; bir sonraki doğru cevabın yanlış sayısına eklenir.
  int _unreportedWrongs = 0;

  Future<void> initializeGame() async {
    await GameService.initializeGame(GameType.higherlower);
    nextQuestion();
    try {
      final prefs = await SharedPreferences.getInstance();
      bestStreak = prefs.getInt(_bestStreakKey) ?? 0;
    } catch (e) {
      debugPrint('❌ Best streak load error: $e');
    }
  }

  void nextQuestion() {
    final previous = {...?question?.options.map((c) => c.iso3)};
    question = _ask(Country.activePool, previous) ??
        _ask(Country.activePool) ??
        _ask(Country.all);
    selected = null;
    if (question == null) return;

    _recent.addAll(question!.options.map((c) => c.iso3));
    if (_recent.length > 16) _recent.removeRange(0, _recent.length - 16);
    GameLogService.startNewQuestion();
  }

  /// Bir ölçütte uygun ikili kalmadıysa diğerine bakar.
  QuizQuestion? _ask(List<Country> pool, [Set<String> previous = const {}]) {
    for (final metric in CompareMetric.values.shuffledWith(_random.nextInt)) {
      final question = QuestionFactory.compare(pool, _random.nextInt,
          metric: metric, avoid: _recent.toSet(), previous: previous);
      if (question != null) return question;
    }
    return null;
  }

  /// Durum hemen değişir; dönen iş yalnızca kaydın yazılmasını bekler.
  Future<void> answer(int index) async {
    final current = question;
    if (current == null || selected != null) return;
    selected = index;

    final session = GameSession.current;
    if (index != current.correctIndex) {
      HapticService.wrong();
      session.submitWrong();
      _unreportedWrongs++;
      return;
    }

    HapticService.correct();
    final result = session.submitCorrect(
      customScore: GameService.higherLowerScore(session.streak),
    );
    final wrongs = _unreportedWrongs;
    _unreportedWrongs = 0;
    final isRecord = session.streak > bestStreak;
    if (isRecord) bestStreak = session.streak;

    try {
      await GameLogService.logQuestion(
        gameType: GameType.higherlower.key,
        correctAnswer: current.answer.iso3,
        options: [for (final c in current.options) c.iso3],
        wrongCount: wrongs,
        scoreEarned: result.scoreEarned,
        questionStartTime: result.startTime,
      );
      if (isRecord) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt(_bestStreakKey, bestStreak);
      }
    } catch (e) {
      debugPrint('❌ Higher or lower save error: $e');
    }
  }
}
