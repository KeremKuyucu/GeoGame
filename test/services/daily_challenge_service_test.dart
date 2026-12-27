import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/quiz_question.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/daily_challenge_service.dart';

String _describe(QuizQuestion q) => '${q.type.key} ${q.subject.iso3} '
    '${q.options.map((c) => c.iso3).join(',')} ${q.correctIndex}'
    '${q.metric == null ? '' : ' ${q.metric!.name}'}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final countries = [
    for (final c
        in jsonDecode(File('assets/countries.json').readAsStringSync()) as List)
      Country.fromJson(c as Map<String, dynamic>),
  ];

  setUp(() async {
    Country.all = countries;
    SharedPreferences.setMockInitialValues({});
    await DailyChallengeService.load();
  });

  group('Sorular', () {
    // Bu liste değişirse güncelleyen ile güncellemeyen oyuncu o gün farklı
    // sorular görür; bilerek değiştiriliyorsa tohumdaki sürüm artırılmalı.
    test('bir günün soruları sabittir', () {
      expect(
        DailyChallengeService.questionsFor('2027-01-01').map(_describe),
        [
          'coatofarms AFG AFG,IRQ,MYS,MNG 0',
          'flag FIN FIN,HRV,DNK,CZE 0',
          'notneighbor MEX GTM,USA,CUB,BLZ 2',
          'flag ZMB SOM,ZMB,SDN,TCD 1',
          'capital NLD HUN,NLD,MDA,GBR 1',
          'notneighbor BRA SUR,CHL,GUY,ARG 1',
          'coatofarms IRN IRN,SYR,NPL,OMN 0',
          'higherlower SDN SDN,LBN 0 population',
          'higherlower ITA LKA,ITA 1 area',
          'capital NPL SAU,VNM,NPL,JPN 2',
        ],
      );
    });

    test('ülke sırası ve kıta ayarı soruları değiştirmez', () {
      final before =
          DailyChallengeService.questionsFor('2027-02-03').map(_describe);
      final expected = before.toList();
      Country.all = countries.reversed.toList();
      Country.activePool = countries.take(5).toList();
      expect(
          DailyChallengeService.questionsFor('2027-02-03').map(_describe),
          expected);
    });

    test('her gün 10 geçerli soru vardır ve günler birbirinden farklıdır', () {
      final seen = <String>{};
      for (var i = 0; i < 400; i++) {
        final day = DailyChallengeService.dayKey(DateTime(2026, 12, 28 + i));
        final questions = DailyChallengeService.questionsFor(day);
        expect(questions.length, DailyChallengeService.questionCount);
        expect({for (final q in questions) q.subject.iso3}.length, 10,
            reason: day);
        expect(
          questions
              .where((q) => q.type == GameType.higherlower)
              .map((q) => q.metric)
              .toSet(),
          CompareMetric.values.toSet(),
        );
        expect(seen.add(questions.map(_describe).join()), isTrue);
      }
    });
  });

  group('Sonuç ve gün serisi', () {
    Future<void> finish(String day, {int correct = 10}) async {
      for (var i = 0; i < 10; i++) {
        expect(
            await DailyChallengeService.recordAnswer(day, i, i < correct),
            isTrue);
      }
    }

    test('gün cihazın yerel tarihidir', () {
      expect(DailyChallengeService.dayKey(DateTime(2027, 1, 5, 23, 59)),
          '2027-01-05');
      expect(DailyChallengeService.dayKey(DateTime(2027, 1, 6)), '2027-01-06');
    });

    test('yarım kalan yarış yeniden açılınca sürer', () async {
      await DailyChallengeService.recordAnswer('2027-01-01', 0, true);
      await DailyChallengeService.recordAnswer('2027-01-01', 1, false);
      await DailyChallengeService.load();
      expect(DailyChallengeService.answersOf('2027-01-01'), [true, false]);
      expect(DailyChallengeService.isFinished('2027-01-01'), isFalse);
      expect(DailyChallengeService.streakOn('2027-01-01'), 0);
    });

    test('aynı soru ve biten gün ikinci kez kaydedilmez', () async {
      await finish('2027-01-01', correct: 7);
      for (final index in [0, 9, 10]) {
        expect(
            await DailyChallengeService.recordAnswer('2027-01-01', index, true),
            isFalse);
      }
      expect(DailyChallengeService.correctCountOf('2027-01-01'), 7);
      expect(DailyChallengeService.scoreOf('2027-01-01'), 350);

      // Saat ileri alınıp geri çevrilse de gün kapalı kalır.
      await finish('2027-01-02');
      await DailyChallengeService.load();
      expect(await DailyChallengeService.recordAnswer('2027-01-01', 0, true),
          isFalse);
    });

    test('art arda günler seriyi uzatır, atlanan gün sıfırlar', () async {
      await finish('2027-02-27');
      await finish('2027-02-28');
      await finish('2027-03-01', correct: 0);
      expect(DailyChallengeService.streakOn('2027-03-01'), 3);
      expect(DailyChallengeService.streakOn('2027-03-02'), 3);
      expect(DailyChallengeService.streakOn('2027-03-03'), 0);

      await finish('2027-03-04');
      await DailyChallengeService.load();
      expect(DailyChallengeService.streakOn('2027-03-04'), 1);
      expect(DailyChallengeService.bestStreak, 3);
    });

    test('eski bir günü oynamak seriyi bozmaz', () async {
      await finish('2027-01-10');
      await finish('2027-01-11');
      await finish('2027-01-05');
      expect(DailyChallengeService.streakOn('2027-01-11'), 2);
    });

    test('eski günler silinir, bozuk kayıt açılışı engellemez', () async {
      for (var i = 0; i < 70; i++) {
        await DailyChallengeService.recordAnswer(
            DailyChallengeService.dayKey(DateTime(2027, 1, 1 + i)), 0, true);
      }
      expect(DailyChallengeService.answersOf('2027-01-01'), isEmpty);
      expect(DailyChallengeService.answersOf('2027-03-11'), [true]);

      SharedPreferences.setMockInitialValues({'daily_challenge': '{"days":3'});
      await DailyChallengeService.load();
      expect(DailyChallengeService.bestStreak, 0);
      expect(await DailyChallengeService.recordAnswer('2027-01-01', 0, true),
          isTrue);
    });
  });
}
