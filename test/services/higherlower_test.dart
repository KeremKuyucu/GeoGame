import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/screens/games/higherlower/higherlower_controller.dart';

void main() {
  final all = [
    for (final c
        in jsonDecode(File('assets/countries.json').readAsStringSync()) as List)
      Country.fromJson(c as Map<String, dynamic>),
  ];
  Country byIso(String iso3) => all.firstWhere((c) => c.iso3 == iso3);

  setUp(() => Country.all = all);
  tearDown(() {
    Country.all = [];
    Country.activePool = [];
  });

  Set<String> pairOf(HigherLowerController controller) =>
      {for (final c in controller.question!.options) c.iso3};

  void expectNoRepeat(List<Country> pool, {int rounds = 2000}) {
    Country.activePool = pool;
    final controller = HigherLowerController()..nextQuestion();
    for (var i = 0; i < rounds; i++) {
      final previous = pairOf(controller);
      controller.nextQuestion();
      expect(pairOf(controller), isNot(previous), reason: 'soru $i');
    }
  }

  test('küçük kıtada aynı ikili art arda sorulmaz', () {
    expectNoRepeat(Country.filter(GameFilter(
      northAmerica: false,
      asia: false,
      africa: false,
      europe: false,
      oceania: false,
      antarctic: false,
    )));
  });

  test('üç ülkelik havuzda da aynı ikili art arda sorulmaz', () {
    expectNoRepeat([byIso('TUR'), byIso('DEU'), byIso('GRC')], rounds: 300);
  });

  test('tek ikili varsa yine sorulur', () {
    Country.activePool = [byIso('TUR'), byIso('GRC')];
    final controller = HigherLowerController();
    for (var i = 0; i < 20; i++) {
      controller.nextQuestion();
      expect(pairOf(controller), {'TUR', 'GRC'});
    }
  });
}
