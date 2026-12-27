import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/quiz_question.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/question_factory.dart';
import 'package:geogame/services/seeded_random.dart';

void main() {
  final all = [
    for (final c
        in jsonDecode(File('assets/countries.json').readAsStringSync()) as List)
      Country.fromJson(c as Map<String, dynamic>),
  ];
  final un = all.where((c) => c.isUNMember).toList();
  Country byIso(String iso3) => all.firstWhere((c) => c.iso3 == iso3);

  group('SeededRandom', () {
    // Bu sayılar değişirse günlük yarışın soruları da değişir.
    test('aynı tohum her sürümde aynı sırayı verir', () {
      final random = SeededRandom('geogame');
      expect([for (var i = 0; i < 8; i++) random.nextInt(1000)],
          [30, 695, 213, 51, 877, 427, 966, 675]);
    });

    test('farklı tohum farklı sıra verir, sınır aşılmaz', () {
      final a = SeededRandom('2026-12-28'), b = SeededRandom('2026-12-29');
      final first = [for (var i = 0; i < 500; i++) a.nextInt(10)];
      final second = [for (var i = 0; i < 500; i++) b.nextInt(10)];
      expect(first, isNot(second));
      expect(first.toSet(), {for (var i = 0; i < 10; i++) i});
    });

    test('karıştırma eleman kaybetmez', () {
      final shuffled =
          [1, 2, 3, 4, 5].shuffledWith(SeededRandom('x').nextInt);
      expect(shuffled..sort(), [1, 2, 3, 4, 5]);
    });
  });

  group('Büyük mü Küçük mü?', () {
    test('değerler dolu ve ayırt edilir, doğru şık büyük olandır', () {
      final random = math.Random(1);
      for (var i = 0; i < 1500; i++) {
        final q = QuestionFactory.compare(all, random.nextInt)!;
        final [a, b] = [for (final c in q.options) q.metric!.valueOf(c)];
        expect(math.min(a, b), greaterThan(0));
        expect(math.max(a, b) / math.min(a, b),
            inInclusiveRange(1.2, QuestionFactory.maxCompareRatio));
        expect(q.metric!.valueOf(q.answer), math.max(a, b));
      }
    });

    test('nüfusu 0 olan ve kaçınılan ülke sorulmaz', () {
      final random = math.Random(2);
      final pool = [byIso('BVT'), byIso('TUR'), byIso('DEU'), byIso('GRC')];
      for (var i = 0; i < 50; i++) {
        final q = QuestionFactory.compare(pool, random.nextInt,
            metric: CompareMetric.population)!;
        expect(q.options.map((c) => c.iso3), isNot(contains('BVT')));
      }
      final q = QuestionFactory.compare(un, random.nextInt,
          avoid: {for (final c in un.skip(20)) c.iso3})!;
      expect(un.take(20), containsAll(q.options));
    });

    test('uygun çift yoksa null döner', () {
      final random = math.Random(3);
      expect(QuestionFactory.compare([], random.nextInt), isNull);
      expect(QuestionFactory.compare([byIso('TUR')], random.nextInt), isNull);
      expect(
          QuestionFactory.compare(
              [byIso('BVT'), byIso('HMD')], random.nextInt,
              metric: CompareMetric.population),
          isNull);
    });

    test('puan seriyle artar, 50 ile sınırlıdır', () {
      expect([
        for (final s in [0, 1, 5, 6, 40])
          GameService.higherLowerScore(s, multiplier: 1),
      ], [20, 25, 45, 50, 50]);
      expect(GameService.higherLowerScore(0, multiplier: 0.3), 6);
    });
  });

  group('Hangisi Komşu Değildir?', () {
    test('üç şık komşudur, biri değildir', () {
      final random = math.Random(4);
      for (final (pool, universe) in [(un, un), (all, all)]) {
        for (var i = 0; i < 800; i++) {
          final q =
              QuestionFactory.notNeighbor(pool, universe, random.nextInt)!;
          expect(q.options.toSet().length, 4);
          expect(q.options, isNot(contains(q.subject)));
          for (final option in q.options) {
            expect(q.subject.borders.contains(option.iso3),
                option.iso3 != q.answer.iso3);
          }
          expect(QuestionFactory.isNeighbor(q.subject, q.answer), isFalse);
          expect(q.answer.continents.any(q.subject.continents.contains),
              isTrue);
        }
      }
    });

    test('denizaşırı ve tartışmalı sınırlar komşu sayılır', () {
      expect(QuestionFactory.isNeighbor(byIso('BRA'), byIso('FRA')), isTrue);
      expect(QuestionFactory.isNeighbor(byIso('SRB'), byIso('ALB')), isTrue);
      expect(QuestionFactory.isNeighbor(byIso('TUR'), byIso('EGY')), isFalse);
    });

    test('üç komşulu ülke yoksa null döner', () {
      final oceania =
          un.where((c) => c.continents.contains('Oceania')).toList();
      expect(
          QuestionFactory.notNeighbor(oceania, un, math.Random(5).nextInt),
          isNull);
    });
  });

  test('bayrak, başkent ve arma soruları geçerlidir', () {
    final random = math.Random(6);
    for (final type in [
      GameType.flag,
      GameType.capital,
      GameType.coatofarms,
    ]) {
      for (var i = 0; i < 300; i++) {
        final q = QuestionFactory.identify(type, un, random.nextInt)!;
        expect(q.options.toSet().length, 4);
        expect(q.answer, q.subject);
        if (type == GameType.coatofarms) {
          expect(q.subject.coatOfArmsUrl, isNotEmpty);
        }
      }
    }
  });
}
