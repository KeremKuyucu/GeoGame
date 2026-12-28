import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/countries.dart';

void main() {
  final all = [
    for (final c
        in jsonDecode(File('assets/countries.json').readAsStringSync()) as List)
      Country.fromJson(c as Map<String, dynamic>),
  ];

  for (final locale in AppLocalizations.supportedLocales) {
    final lang = locale.languageCode;

    test('$lang: iki ülke aynı adı taşımaz', () {
      final byName = <String, List<String>>{};
      for (final c in all) {
        (byName[c.getLocalizedName(lang).trim().toLowerCase()] ??= [])
            .add(c.iso3);
      }
      byName.removeWhere((_, isos) => isos.length == 1);
      expect(byName, isEmpty);
    });
  }

  test('iki Saint-Martin eski adıyla da bulunur', () {
    for (final (lang, name) in [('fr', 'Saint-Martin'), ('pt', 'São Martinho')]) {
      expect(
        all.where((c) => c.matchesSearch(name, lang)).map((c) => c.iso3),
        unorderedEquals(['MAF', 'SXM']),
        reason: lang,
      );
    }
  });
}
