import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:geogame/services/bonus_service.dart';

/// Soru tamamlandığında dönen sonuç modeli
class QuestionResult {
  final int scoreEarned;
  final int wrongCount;
  final DateTime startTime;

  const QuestionResult({
    required this.scoreEarned,
    required this.wrongCount,
    required this.startTime,
  });
}

/// Oyun oturumu boyunca skor, soru bazlı puan ve sayaçları yöneten model
class GameSession {
  static final GameSession current = GameSession();

  /// Sayaçlar değiştiğinde artar; skor çubuğu bunu dinler.
  final ValueNotifier<int> revision = ValueNotifier<int>(0);

  int totalScore = 0;
  int correctCount = 0;
  int wrongCount = 0;
  int passCount = 0;

  /// Üst üste, ilk denemede ve ipucusuz bilinen soru sayısı.
  int streak = 0;

  String sessionId = '';

  int _startScore = 50;
  int _minScore = 20;
  int? _maxWrongPenalty;

  int currentQuestionScore = 50;
  int currentQuestionWrongCount = 0;
  DateTime currentQuestionStartTime = DateTime.now().toUtc();

  int lastQuestionScoreEarned = 0;
  int lastQuestionWrongCount = 0;

  void reset({
    required int startScore,
    required int minScore,
    int? maxWrongPenalty,
  }) {
    totalScore = 0;
    correctCount = 0;
    wrongCount = 0;
    passCount = 0;
    streak = 0;

    sessionId = const Uuid().v4();

    _startScore = startScore;
    _minScore = minScore;
    _maxWrongPenalty = maxWrongPenalty;

    currentQuestionScore = _startScore;
    startNewQuestion();
    revision.value++;
  }

  void startNewQuestion() {
    currentQuestionWrongCount = 0;
    currentQuestionStartTime = DateTime.now().toUtc();
    currentQuestionScore = _startScore;
  }

  /// Yanlış cevap verildiğinde çağrılır:
  /// Bu soru için yanlış sayısını artırır, ceza puanını düşer ve oturum geneli yanlışı artırır.
  void submitWrong() {
    wrongCount++;
    currentQuestionWrongCount++;
    streak = 0;

    final proportional = (_startScore * 0.2).round();
    final cap = _maxWrongPenalty ?? _startScore;
    final penalty = proportional.clamp(1, cap);

    currentQuestionScore -= penalty;

    if (currentQuestionScore < _minScore) {
      currentQuestionScore = _minScore;
    }
    revision.value++;
  }

  /// Doğru cevap verildiğinde çağrılır.
  /// İsteğe bağlı [customScore] ve [customWrongCount] alabilir.
  /// [applyBonus] false ise 2x puan bonusu uygulanmaz.
  /// Soru sonucunu [QuestionResult] olarak döndürür ve yeni soru için hazırlar.
  QuestionResult submitCorrect({
    int? customScore,
    int? customWrongCount,
    bool applyBonus = true,
  }) {
    correctCount++;

    if (customWrongCount != null && customWrongCount > 0) {
      wrongCount += customWrongCount;
      currentQuestionWrongCount = customWrongCount;
    }

    final baseScore = customScore ?? currentQuestionScore;
    final multiplied =
        applyBonus ? baseScore * BonusService.scoreMultiplier : baseScore;

    lastQuestionScoreEarned = multiplied;
    lastQuestionWrongCount = currentQuestionWrongCount;

    totalScore += multiplied;
    streak = currentQuestionWrongCount == 0 && baseScore > 0 ? streak + 1 : 0;

    final result = QuestionResult(
      scoreEarned: multiplied,
      wrongCount: currentQuestionWrongCount,
      startTime: currentQuestionStartTime,
    );

    currentQuestionScore = _startScore;
    revision.value++;
    return result;
  }

  QuestionResult submitPass() {
    passCount++;
    streak = 0;
    lastQuestionScoreEarned = 0;
    lastQuestionWrongCount = currentQuestionWrongCount;

    final result = QuestionResult(
      scoreEarned: 0,
      wrongCount: currentQuestionWrongCount,
      startTime: currentQuestionStartTime,
    );

    currentQuestionScore = _startScore;
    revision.value++;
    return result;
  }
}
