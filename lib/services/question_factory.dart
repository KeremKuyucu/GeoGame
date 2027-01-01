import 'dart:math' as math;

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/quiz_question.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/seeded_random.dart';

/// Şıklı soruları üretir. Rastgelelik dışarıdan verildiği için aynı kod hem
/// serbest oyunda hem de herkese aynı soruyu soran günlük yarışta çalışır.
abstract final class QuestionFactory {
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

  /// Bayrak, başkent ve arma sorusunda çeldiriciler, cevaba en yakın bu kadar
  /// aday arasından seçilir.
  static const int _distractorCandidates = 8;

  /// Benzeyen bayrak ya da armalardan en çok bu kadarı şık olur; kalanı yakın
  /// ülkelerdir.
  static const int _maxSimilar = 2;

  /// Başka ülkenin bayrağını kullanan bölgeler. Bayraktan bilinemeyecekleri
  /// için bayrak sorusunda ne sorulur ne şık olurlar.
  static const Set<String> _borrowedFlags = {
    'SJM', // Norveç
    'BVT', // Norveç
    'MAF', // Fransa
    'HMD', // Avustralya
    'UMI', // ABD
  };

  static bool hasOwnFlag(Country c) => !_borrowedFlags.contains(c.iso3);

  /// Bayrakları gözle ayırt edilemeyen ülkeler. Bayrak sorusunda ikisi birden
  /// şık olmaz.
  static const List<Set<String>> _identicalFlags = [
    {'IDN', 'MCO'},
    {'TCD', 'ROU'},
  ];

  /// Bayrakları birbirine karıştırılabilen ülkeler.
  static const List<Set<String>> _similarFlags = [
    // Mavi zemin, köşede İngiliz bayrağı
    {'AUS', 'NZL', 'COK', 'FLK', 'SGS', 'SHN', 'MSR', 'AIA', 'CYM', 'VGB',
        'TCA', 'PCN'},
    // İskandinav haçı
    {'NOR', 'ISL', 'DNK', 'SWE', 'FIN', 'FRO'},
    // Dikey üç şerit
    {'ROU', 'TCD', 'MDA', 'AND'},
    {'IRL', 'CIV', 'ITA', 'MEX'},
    {'FRA', 'ITA', 'NLD'},
    {'MLI', 'SEN', 'GIN', 'CMR'},
    {'BEL', 'DEU', 'TCD'},
    // Kırmızı ve beyaz
    {'IDN', 'MCO', 'POL', 'SGP'},
    {'AUT', 'LVA', 'PER', 'CAN'},
    {'BHR', 'QAT'},
    {'CHE', 'TON', 'GEO', 'DNK'},
    // Arap renkleri
    {'EGY', 'IRQ', 'YEM', 'SYR', 'SDN'},
    {'JOR', 'PSE', 'ARE', 'KWT', 'SDN', 'ESH'},
    // Yatay şeritler
    {'NLD', 'LUX', 'PRY', 'HRV'},
    {'RUS', 'SVN', 'SVK', 'SRB', 'HRV'},
    {'HUN', 'BGR', 'IRN', 'TJK'},
    {'COL', 'ECU', 'VEN'},
    {'SLV', 'NIC', 'HND', 'ARG', 'GTM'},
    {'IND', 'NER'},
    {'GHA', 'BOL', 'ETH', 'MMR', 'LTU'},
    // Diğerleri
    {'CHN', 'VNM', 'KGZ', 'MAR'},
    {'TUR', 'TUN'},
    {'BGD', 'JPN', 'PLW'},
    {'LBR', 'USA', 'MYS'},
    {'CUB', 'PRI'},
    {'THA', 'CRI'},
  ];

  /// Armaları gözle ayırt edilemeyenler.
  static const List<Set<String>> _identicalArms = [
    {'GGY', 'JEY'},
  ];

  /// Armaları birbirine karıştırılabilen ülkeler.
  static const List<Set<String>> _similarArms = [
    // Arap kartalları
    {'EGY', 'IRQ', 'YEM', 'PSE', 'SYR', 'SDN', 'SSD', 'ARE'},
    // Diğer kartallar
    {'ALB', 'MNE', 'RUS', 'SRB'},
    {'AUT', 'DEU', 'POL'},
    {'ROU', 'MDA', 'MEX'},
    // Aslanlar
    {'DNK', 'EST', 'GGY', 'JEY'},
    {'NOR', 'FIN', 'BGR', 'BEL', 'NLD', 'LUX'},
    // Taçlı pelerin
    {'BEL', 'NLD', 'LUX', 'SWE', 'MCO', 'LIE', 'SRB'},
    // Başak çelenkli armalar
    {'CHN', 'PRK', 'VNM', 'LAO', 'BLR', 'MKD', 'TJK', 'UZB'},
    {'KAZ', 'KGZ', 'TKM', 'UZB', 'AZE', 'TJK'},
    // Hilal
    {'TUR', 'PAK', 'DZA', 'LBY', 'MRT', 'COM'},
    // And akbabası ve bayraklar
    {'COL', 'ECU', 'BOL', 'VEN'},
    // Orta Amerika
    {'SLV', 'NIC', 'HND', 'GTM'},
    // İki yanında hayvan tutan İngiliz tarzı armalar
    {'GBR', 'CAN', 'AUS', 'KEN', 'MWI', 'GUY', 'NAM', 'BWA'},
    {'BHS', 'BRB', 'JAM', 'LCA', 'KNA', 'GRD', 'ATG', 'DMA'},
    // İki yanında insan
    {'FJI', 'JAM', 'SUR', 'BLZ', 'ZMB', 'TZA'},
    {'HKG', 'MAC'},
    {'HUN', 'SVK', 'SVN'},
    {'SAU', 'OMN'},
  ];

  static bool _inSameGroup(List<Set<String>> groups, Country a, Country b) =>
      groups.any((g) => g.contains(a.iso3) && g.contains(b.iso3));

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
    final valid = pool.where(asked.canAsk).toList();
    final fresh = valid.where((c) => !avoid.contains(c.iso3)).toList();

    for (final (candidates, relaxed) in [
      (fresh, false),
      (valid, false),
      (valid, true),
    ]) {
      for (final first in candidates.shuffledWith(nextInt)) {
        final rivals = candidates.where((c) {
          if (previous.contains(first.iso3) && previous.contains(c.iso3)) {
            return false;
          }
          return asked.isFairPair(asked.valueOf(first), asked.valueOf(c),
              relaxed: relaxed);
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

  /// Bayrak, başkent ya da arma sorusunun üç yanlış şıkkı: aynı kıtadaki en
  /// yakın adaylar arasından; bayrak ve arma sorusunda ayrıca benzeyenlerden.
  /// [avoid] içindekiler ancak başka aday kalmazsa seçilir.
  static List<Country> distractors(
    GameType type,
    Country target,
    List<Country> pool,
    NextInt nextInt, {
    Set<String> avoid = const {},
  }) {
    final isFlag = type == GameType.flag;
    final (identical, similar) = switch (type) {
      GameType.flag => (_identicalFlags, _similarFlags),
      GameType.coatofarms => (_identicalArms, _similarArms),
      _ => (const <Set<String>>[], const <Set<String>>[]),
    };
    final others = pool.where((c) => c.iso3 != target.iso3).toList();
    final chosen = <Country>[];

    bool usable(Country c) =>
        !chosen.contains(c) &&
        (!isFlag || hasOwnFlag(c)) &&
        ![target, ...chosen].any((o) => _inSameGroup(identical, o, c));

    void pick(Iterable<Country> candidates, int limit) {
      final shuffled = candidates.toList().shuffledWith(nextInt);
      for (final c in [
        ...shuffled.where((c) => !avoid.contains(c.iso3)),
        ...shuffled.where((c) => avoid.contains(c.iso3)),
      ]) {
        if (chosen.length >= limit) return;
        if (usable(c)) chosen.add(c);
      }
    }

    pick(others.where((c) => _inSameGroup(similar, target, c)), _maxSimilar);

    // Önce aynı kıta, kendi içinde yakından uzağa.
    final distances = {
      for (final c in others)
        c.iso3: GameService.distanceKm(
            target.latitude, target.longitude, c.latitude, c.longitude),
    };
    int rank(Country c) => _sameContinent(c, target) ? 0 : 1;
    others.sort((a, b) {
      var order = rank(a).compareTo(rank(b));
      if (order == 0) order = distances[a.iso3]!.compareTo(distances[b.iso3]!);
      return order != 0 ? order : a.iso3.compareTo(b.iso3);
    });
    pick(others.where(usable).take(_distractorCandidates).toList(), 3);

    // Aynı görünenler elenince yakın aday yetmediyse sıradakiler.
    for (final c in others) {
      if (chosen.length >= 3) break;
      if (usable(c)) chosen.add(c);
    }
    return chosen;
  }

  /// Bayrak, başkent ya da arma sorusu: hedef ve [distractors].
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
              GameType.flag => hasOwnFlag(c),
              _ => true,
            })
        .toList();
    if (valid.length < 4) return null;
    final fresh = valid.where((c) => !avoid.contains(c.iso3)).toList();
    final candidates = fresh.isNotEmpty ? fresh : valid;
    final target = candidates[nextInt(candidates.length)];

    final options = [
      target,
      ...distractors(type, target, valid, nextInt),
    ].shuffledWith(nextInt);
    return QuizQuestion(
      type: type,
      subject: target,
      options: options,
      correctIndex: options.indexOf(target),
    );
  }
}
