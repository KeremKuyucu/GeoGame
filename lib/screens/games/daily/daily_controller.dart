import 'dart:math';

import 'package:flutter/foundation.dart';

import 'package:geogame/models/game/game_button.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game/quiz_question.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/daily_challenge_service.dart';
import 'package:geogame/services/game_log_service.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/haptic_service.dart';

class DailyController {
  /// Açıldığı günde kalır; gece yarısını geçen yarış başladığı güne yazılır.
  final String day;

  DailyController({String? day}) : day = day ?? DailyChallengeService.today;

  late final List<QuizQuestion> questions =
      DailyChallengeService.questionsFor(day);

  int index = 0;
  int? selected;
  List<GameButton> buttons = [];

  List<bool> get answers => DailyChallengeService.answersOf(day);
  int get total => DailyChallengeService.questionCount;
  bool get isLast => index == questions.length - 1;

  /// Son sorunun cevabı da görüldükten sonra sonuç açılır.
  bool get showResult => index >= questions.length;
  QuizQuestion get question => questions[index];

  Future<void> initializeGame() async {
    await GameService.initializeGame(GameType.daily);
    _open(answers.length);
  }

  /// Yarış sürerken başka cihazın cevapları geldiyse onların ardından sürer.
  void next() => _open(max(index + 1, answers.length));

  void _open(int newIndex) {
    index = newIndex;
    selected = null;
    if (showResult) return;
    buttons = GameButton.createButtons(question.options);
    GameLogService.startNewQuestion();
  }

  /// Durum hemen değişir; dönen iş yalnızca kaydın yazılmasını bekler.
  Future<void> answer(int option) async {
    if (selected != null || showResult) return;
    selected = option;
    final current = question;
    final isCorrect = option == current.correctIndex;
    buttons[option].state = AnswerState.wrong;
    buttons[current.correctIndex].state = AnswerState.correct;
    isCorrect ? HapticService.correct() : HapticService.wrong();

    // Sunucu her kaydı bir doğru cevap sayar; bu sorudan hemen önceki
    // yanlışlar bu doğru cevabın yanlış sayısı olarak gönderilir.
    final wrongsBefore =
        answers.reversed.takeWhile((correct) => !correct).length;

    // Önce cevap saklanır: uygulama kapansa da soru ikinci kez puan vermez.
    if (!await DailyChallengeService.recordAnswer(day, index, isCorrect)) {
      return;
    }
    if (DailyChallengeService.isFinished(day)) DailyChallengeService.sync();
    if (!isCorrect) {
      GameSession.current.submitWrong();
      return;
    }
    final result = GameSession.current.submitCorrect(
      customScore: DailyChallengeService.pointsPerCorrect,
      applyBonus: false,
    );
    try {
      await GameLogService.logQuestion(
        gameType: GameType.daily.key,
        correctAnswer: current.answer.iso3,
        options: [for (final c in current.options) c.iso3],
        wrongCount: wrongsBefore,
        scoreEarned: result.scoreEarned,
        questionStartTime: result.startTime,
      );
    } catch (e) {
      debugPrint('❌ Daily challenge log error: $e');
    }
  }
}
