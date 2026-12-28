import 'dart:math' as math;

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/quiz_question.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/seeded_random.dart';

/// Şıklı soruları üretir. Rastgelelik dışarıdan verildiği için aynı kod hem
/// serbest oyunda hem de herkese aynı soruyu soran günlük yarışta çalışır.
abstract final class QuestionFactory {
  /// Değerleri bundan yakın olan ülkeler sorulmaz; veri birkaç yıl eskise de
  /// doğru cevap değişmesin.
  static const double minCompareRatio = 1.2;

  /// Bundan uzak çiftler (Çin ile Tuvalu gibi) mecbur kalmadıkça sorulmaz.
  static const double maxCompareRatio = 8;

  /// Komşu olmayan şık, ülkeye en yakın bu kadar aday arasından seçilir.
  static const int _nearbyCandidates = 8;

  /// Verideki sınır listesine göre komşu olmayan ama denizaşırı toprak ya da
  /// tartışmalı sınır yüzünden komşu sayılabilecek çiftler. Şık olmazlar.
  static const Set<String> _disputedPairs = {
    'BRA-FRA', // Fransız Guyanası
    'FRA-SUR', // Fransız Guyanası
    'FRA-NLD', // Saint Martin
    'CYP-GBR', // Ağrotur ve Dikelya
    'ESP-GBR', // Cebelitarık
    'CAN-DNK', // Hans Adası
    'AFG-IND', // Keşmir
    'MAR-MRT', // Batı Sahra
    'ALB-SRB', // Kosova
  };

  static bool isNeighbor(Country a, Country b) =>
      a.borders.contains(b.iso3) ||
      b.borders.contains(a.iso3) ||
      _disputedPairs.contains('${a.iso3}-${b.iso3}') ||
      _disputedPairs.contains('${b.iso3}-${a.iso3}');

  static bool _sameContinent(Country a, Country b) =>
      a.continents.any(b.continents.contains);

  /// İki ülke ve bir ölçüt. [avoid] içindeki ülkeler mümkünse kullanılmaz,
  /// [previous] ikilisi hiç sorulmaz. Uygun çift yoksa null döner.
  static QuizQuestion? compare(
    List<Country> pool,
    NextInt nextInt, {
    CompareMetric? metric,
    Set<String> avoid = const {},
    Set<String> previous = const {},
  }) {
    final asked = metric ??
        CompareMetric.values[nextInt(CompareMetric.values.length)];
    final valid = pool.where((c) => asked.valueOf(c) > 0).toList();
    final fresh = valid.where((c) => !avoid.contains(c.iso3)).toList();

    for (final (candidates, maxRatio) in [
      (fresh, maxCompareRatio),
      (valid, maxCompareRatio),
      (valid, double.infinity),
    ]) {
      for (final first in candidates.shuffledWith(nextInt)) {
        final rivals = candidates.where((c) {
          if (previous.contains(first.iso3) && previous.contains(c.iso3)) {
            return false;
          }
          final ratio = _ratio(asked.valueOf(first), asked.valueOf(c));
          return ratio >= minCompareRatio && ratio <= maxRatio;
        }).toList();
        if (rivals.isEmpty) continue;

        final rival = rivals[nextInt(rivals.length)];
        final options =
            nextInt(2) == 0 ? [first, rival] : [rival, first];
        final correctIndex =
            asked.valueOf(options[0]) > asked.valueOf(options[1]) ? 0 : 1;
        return QuizQuestion(
          type: GameType.higherlower,
          subject: options[correctIndex],
          options: options,
          correctIndex: correctIndex,
          metric: asked,
        );
      }
    }
    return null;
  }

  static double _ratio(num a, num b) => math.max(a, b) / math.min(a, b);

  static List<Country> _neighborsOf(Country country, List<Country> universe) =>
      universe.where((c) => country.borders.contains(c.iso3)).toList();

  /// [pool] içinde komşuları sorulabilecek, en az üç kara komşusu olanlar.
  static List<Country> neighborSubjects(
          List<Country> pool, List<Country> universe) =>
      pool.where((c) => _neighborsOf(c, universe).length >= 3).toList();

  /// Üç kara komşusu ve bir komşu olmayan ülke. Sorulan ülke [pool] içinden,
  /// şıklar [universe] içinden seçilir. Uygun ülke yoksa null döner.
  static QuizQuestion? notNeighbor(
    List<Country> pool,
    List<Country> universe,
    NextInt nextInt, {
    Set<String> avoid = const {},
  }) {
    final eligible = neighborSubjects(pool, universe);
    if (eligible.isEmpty) return null;
    final fresh = eligible.where((c) => !avoid.contains(c.iso3)).toList();
    final candidates = fresh.isNotEmpty ? fresh : eligible;
    final subject = candidates[nextInt(candidates.length)];

    final strangers = universe
        .where((c) => c.iso3 != subject.iso3 && !isNeighbor(subject, c))
        .toList();
    if (strangers.isEmpty) return null;
    final sameContinent =
        strangers.where((c) => _sameContinent(c, subject)).toList();
    final distances = {
      for (final c in strangers)
        c.iso3: GameService.distanceKm(
            subject.latitude, subject.longitude, c.latitude, c.longitude),
    };
    final nearby = sameContinent.isNotEmpty ? sameContinent : strangers;
    nearby.sort((a, b) {
      final byDistance = distances[a.iso3]!.compareTo(distances[b.iso3]!);
      return byDistance != 0 ? byDistance : a.iso3.compareTo(b.iso3);
    });
    final stranger =
        nearby[nextInt(math.min(_nearbyCandidates, nearby.length))];

    final options = [
      stranger,
      ..._neighborsOf(subject, universe).shuffledWith(nextInt).take(3),
    ].shuffledWith(nextInt);
    return QuizQuestion(
      type: GameType.notneighbor,
      subject: subject,
      options: options,
      correctIndex: options.indexOf(stranger),
    );
  }

  /// Bayrak, başkent ya da arma sorusu: hedef ve aynı kıtadan üç çeldirici.
  static QuizQuestion? identify(
    GameType type,
    List<Country> pool,
    NextInt nextInt, {
    Set<String> avoid = const {},
  }) {
    final valid = pool
        .where((c) => switch (type) {
              GameType.capital => c.capital.isNotEmpty,
              GameType.coatofarms => c.coatOfArmsUrl.isNotEmpty,
              _ => true,
            })
        .toList();
    if (valid.length < 4) return null;
    final fresh = valid.where((c) => !avoid.contains(c.iso3)).toList();
    final candidates = fresh.isNotEmpty ? fresh : valid;
    final target = candidates[nextInt(candidates.length)];

    final others =
        valid.where((c) => c.iso3 != target.iso3).shuffledWith(nextInt);
    final options = [
      target,
      ...[
        ...others.where((c) => _sameContinent(c, target)),
        ...others.where((c) => !_sameContinent(c, target)),
      ].take(3),
    ].shuffledWith(nextInt);
    return QuizQuestion(
      type: type,
      subject: target,
      options: options,
      correctIndex: options.indexOf(target),
    );
  }
}
