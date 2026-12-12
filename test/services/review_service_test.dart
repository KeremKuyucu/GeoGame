import 'package:flutter_test/flutter_test.dart';
import 'package:geogame/services/review_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('ReviewService', () {
    test('isGoodSession doğru sayısı veya puan eşiğine göre karar vermeli', () {
      expect(
        ReviewService.isGoodSession(sessionCorrect: 0, sessionScore: 0),
        isFalse,
      );
      expect(
        ReviewService.isGoodSession(sessionCorrect: 2, sessionScore: 80),
        isFalse,
      );
      expect(
        ReviewService.isGoodSession(sessionCorrect: 3, sessionScore: 60),
        isTrue,
      );
      // Distance / BorderPath tek tur galibiyeti (100+ puan)
      expect(
        ReviewService.isGoodSession(sessionCorrect: 1, sessionScore: 100),
        isTrue,
      );
    });

    test('İlk başarılı oturumda hemen istem yapılmamalı, 2. oturumda uygun olmalı',
        () async {
      final t1 = DateTime(2026, 12, 13, 12, 0);

      // 1. oturum: 4 doğru -> toplam 4 doğru, 1 iyi oturum -> henüz erken
      final first = await ReviewService.recordSessionAndCheckEligibility(
        sessionCorrect: 4,
        sessionScore: 200,
        now: t1,
      );
      expect(first, isFalse);

      // 2. oturum: 3 doğru -> toplam 7 doğru, 2 iyi oturum -> uygun!
      final second = await ReviewService.recordSessionAndCheckEligibility(
        sessionCorrect: 3,
        sessionScore: 150,
        now: t1.add(const Duration(minutes: 10)),
      );
      expect(second, isTrue);
    });

    test('Başarısız oturum (0 doğru) değerlendirme tetiklememeli', () async {
      final t1 = DateTime(2026, 12, 13, 12, 0);

      await ReviewService.recordSessionAndCheckEligibility(
        sessionCorrect: 5,
        sessionScore: 250,
        now: t1,
      );
      await ReviewService.recordSessionAndCheckEligibility(
        sessionCorrect: 5,
        sessionScore: 250,
        now: t1.add(const Duration(minutes: 5)),
      );

      // Eşik aşıldı ama mevcut oturum kötü (1 doğru, 30 puan) -> istem olmamalı
      final badSession = await ReviewService.recordSessionAndCheckEligibility(
        sessionCorrect: 1,
        sessionScore: 30,
        now: t1.add(const Duration(minutes: 10)),
      );
      expect(badSession, isFalse);
    });

    test('30 günlük cooldown süresi dolmadan tekrar istem yapılmamalı', () async {
      final t0 = DateTime(2026, 1, 1);

      await ReviewService.recordSessionAndCheckEligibility(
        sessionCorrect: 4,
        sessionScore: 200,
        now: t0,
      );
      final eligible = await ReviewService.recordSessionAndCheckEligibility(
        sessionCorrect: 4,
        sessionScore: 200,
        now: t0.add(const Duration(hours: 1)),
      );
      expect(eligible, isTrue);

      await ReviewService.markPromptRequested(
        now: t0.add(const Duration(hours: 1)),
      );

      // 29 gün sonra -> hâlâ cooldown içinde
      final tooSoon = await ReviewService.recordSessionAndCheckEligibility(
        sessionCorrect: 5,
        sessionScore: 250,
        now: t0.add(const Duration(days: 29)),
      );
      expect(tooSoon, isFalse);

      // 31 gün sonra -> tekrar uygun
      final afterCooldown =
          await ReviewService.recordSessionAndCheckEligibility(
        sessionCorrect: 5,
        sessionScore: 250,
        now: t0.add(const Duration(days: 31)),
      );
      expect(afterCooldown, isTrue);
    });

    test('Maksimum ömür boyu istem sınırından (3) sonra istem yapılmamalı',
        () async {
      var time = DateTime(2026, 1, 1);

      // Eşiği geç
      await ReviewService.recordSessionAndCheckEligibility(
        sessionCorrect: 5,
        sessionScore: 250,
        now: time,
      );

      for (int i = 0; i < ReviewService.maxPromptCount; i++) {
        time = time.add(const Duration(days: 35));
        final ok = await ReviewService.recordSessionAndCheckEligibility(
          sessionCorrect: 5,
          sessionScore: 250,
          now: time,
        );
        expect(ok, isTrue, reason: '${i + 1}. istem uygun olmalıydı');
        await ReviewService.markPromptRequested(now: time);
      }

      // 4. deneme -> artık asla istem olmamalı
      time = time.add(const Duration(days: 60));
      final fourth = await ReviewService.recordSessionAndCheckEligibility(
        sessionCorrect: 10,
        sessionScore: 500,
        now: time,
      );
      expect(fourth, isFalse);
    });
  });
}
