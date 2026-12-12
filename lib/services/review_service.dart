import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Google Play / App Store uygulama içi değerlendirme (In-App Review) servisi.
///
/// Kullanıcıyı rahatsız etmeden yalnızca olumlu oyun oturumlarının ardından,
/// belirli eşik ve bekleme süresi (cooldown) kurallarıyla native değerlendirme
/// penceresini tetikler.
abstract final class ReviewService {
  static const String _totalCorrectKey = 'review_total_correct';
  static const String _goodSessionsKey = 'review_good_sessions';
  static const String _lastPromptAtKey = 'review_last_prompt_at';
  static const String _promptCountKey = 'review_prompt_count';

  /// Bir oturumun "başarılı" sayılması için gereken minimum doğru sayısı.
  static const int minCorrectPerSession = 3;

  /// Distance / BorderPath gibi tek turlu oyunlar için oturum puan eşiği.
  static const int minScorePerSession = 100;

  /// İlk istem için gereken minimum başarılı oturum sayısı.
  static const int minGoodSessions = 2;

  /// İlk istem için gereken toplam doğru cevap sayısı.
  static const int minTotalCorrect = 6;

  /// İki değerlendirme istemi arasındaki minimum bekleme süresi.
  static const Duration cooldownDuration = Duration(days: 30);

  /// Uygulama ömrü boyunca maksimum istem sayısı.
  static const int maxPromptCount = 3;

  /// Platform desteği (Web ve masaüstünde pasif, yalnızca Android/iOS).
  static bool get isSupported {
    if (kIsWeb) return false;
    return Platform.isAndroid || Platform.isIOS;
  }

  /// Mevcut oyun oturumunun olumlu geçip geçmediğini kontrol eder.
  static bool isGoodSession({
    required int sessionCorrect,
    required int sessionScore,
  }) {
    return sessionCorrect >= minCorrectPerSession ||
        sessionScore >= minScorePerSession;
  }

  /// Oturum verisini yerel depolamaya kaydeder ve değerlendirme istemi için
  /// tüm koşulların sağlanıp sağlanmadığını döner.
  static Future<bool> recordSessionAndCheckEligibility({
    required int sessionCorrect,
    required int sessionScore,
    DateTime? now,
  }) async {
    if (sessionCorrect <= 0 && sessionScore <= 0) return false;

    final currentTime = now ?? DateTime.now();

    try {
      final prefs = await SharedPreferences.getInstance();

      final int totalCorrect =
          (prefs.getInt(_totalCorrectKey) ?? 0) + sessionCorrect;
      await prefs.setInt(_totalCorrectKey, totalCorrect);

      final bool goodSession = isGoodSession(
        sessionCorrect: sessionCorrect,
        sessionScore: sessionScore,
      );

      int goodSessions = prefs.getInt(_goodSessionsKey) ?? 0;
      if (goodSession) {
        goodSessions += 1;
        await prefs.setInt(_goodSessionsKey, goodSessions);
      }

      if (!goodSession) return false;
      if (goodSessions < minGoodSessions) return false;
      if (totalCorrect < minTotalCorrect) return false;

      final int promptCount = prefs.getInt(_promptCountKey) ?? 0;
      if (promptCount >= maxPromptCount) return false;

      final String? lastPromptStr = prefs.getString(_lastPromptAtKey);
      if (lastPromptStr != null) {
        final lastPrompt = DateTime.tryParse(lastPromptStr);
        if (lastPrompt != null &&
            currentTime.difference(lastPrompt) < cooldownDuration) {
          return false;
        }
      }

      return true;
    } catch (e) {
      debugPrint('ReviewService: Uygunluk kontrolü hatası: $e');
      return false;
    }
  }

  /// İstemin yapıldığını yerel depolamaya kaydeder.
  @visibleForTesting
  static Future<void> markPromptRequested({DateTime? now}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final int promptCount = (prefs.getInt(_promptCountKey) ?? 0) + 1;
      await prefs.setInt(_promptCountKey, promptCount);
      await prefs.setString(
        _lastPromptAtKey,
        (now ?? DateTime.now()).toIso8601String(),
      );
    } catch (e) {
      debugPrint('ReviewService: İstem kayıt hatası: $e');
    }
  }

  /// Koşullar sağlanıyorsa native Google Play / App Store In-App Review
  /// penceresini tetikler. İstemi başlattıysa `true`, aksi halde `false` döner.
  static Future<bool> requestReviewIfEligible({
    required int sessionCorrect,
    required int sessionScore,
    Duration delay = const Duration(milliseconds: 800),
  }) async {
    if (!isSupported) return false;

    final bool eligible = await recordSessionAndCheckEligibility(
      sessionCorrect: sessionCorrect,
      sessionScore: sessionScore,
    );
    if (!eligible) return false;

    try {
      final inAppReview = InAppReview.instance;
      if (!await inAppReview.isAvailable()) {
        debugPrint('ReviewService: In-App Review bu cihazda kullanılamıyor.');
        return false;
      }

      if (delay > Duration.zero) {
        await Future<void>.delayed(delay);
      }

      await markPromptRequested();
      await inAppReview.requestReview();
      debugPrint('⭐ ReviewService: In-App Review istemi gönderildi.');
      return true;
    } catch (e) {
      debugPrint('ReviewService: In-App Review hatası: $e');
      return false;
    }
  }
}
