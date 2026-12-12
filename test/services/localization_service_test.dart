import 'dart:convert';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/localization_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Official Flutter Localization (gen-l10n & ARB)', () {
    const expectedLocales = ['en', 'tr', 'de', 'es', 'fr', 'pt', 'ru'];

    test('Localization.languages ve AppLocalizations.supportedLocales uyumlu olmalı',
        () {
      for (final code in expectedLocales) {
        expect(Localization.languages.containsKey(code), isTrue,
            reason: '$code Localization.languages içinde bulunamadı');
        expect(
          AppLocalizations.supportedLocales.any((l) => l.languageCode == code),
          isTrue,
          reason: '$code AppLocalizations.supportedLocales içinde bulunamadı',
        );
      }
      expect(Localization.supportedLanguages, containsAll(expectedLocales));
      expect(AppLocalizations.supportedLocales.length, expectedLocales.length);
    });

    test('Dil görünen adları hem ISO2 hem geriye dönük ISO3 için doğru olmalı',
        () {
      expect(Localization.getDisplayName('en'), 'English');
      expect(Localization.getDisplayName('tr'), 'Türkçe');
      expect(Localization.getDisplayName('de'), 'Deutsch');
      expect(Localization.getDisplayName('es'), 'Español');
      expect(Localization.getDisplayName('fr'), 'Français');
      expect(Localization.getDisplayName('pt'), 'Português');
      expect(Localization.getDisplayName('ru'), 'Русский');

      // Eski SharedPreferences ISO3 kodlarıyla geriye dönük uyumluluk
      expect(Localization.getDisplayName('eng'), 'English');
      expect(Localization.getDisplayName('tur'), 'Türkçe');
      expect(Localization.getDisplayName('deu'), 'Deutsch');
      expect(Localization.getDisplayName('spa'), 'Español');
      expect(Localization.getDisplayName('fra'), 'Français');
      expect(Localization.getDisplayName('por'), 'Português');
      expect(Localization.getDisplayName('rus'), 'Русский');
    });

    test('normalizeCode ve Country.toTranslationKey dönüşümleri doğru çalışmalı',
        () {
      expect(Localization.normalizeCode('tr'), 'tr');
      expect(Localization.normalizeCode('tur'), 'tr');
      expect(Localization.normalizeCode('tr_TR'), 'tr');
      expect(Localization.normalizeCode('pt-BR'), 'pt');
      expect(Localization.normalizeCode('por'), 'pt');
      expect(Localization.normalizeCode('unknown'), 'en');
      expect(Localization.normalizeCode(''), 'en');

      expect(Country.toTranslationKey('tr'), 'tur');
      expect(Country.toTranslationKey('en'), 'eng');
      expect(Country.toTranslationKey('de'), 'deu');
      expect(Country.toTranslationKey('tur'), 'tur');
    });

    test(
        'Tüm ARB dosyaları mevcut, geçerli JSON, app_en.arb ile aynı anahtarlara sahip ve boş değer yok',
        () {
      final enFile = File('lib/l10n/app_en.arb');
      expect(enFile.existsSync(), isTrue);

      final Map<String, dynamic> enMap = json.decode(enFile.readAsStringSync());
      final Set<String> enKeys =
          enMap.keys.where((k) => !k.startsWith('@')).toSet();

      for (final code in expectedLocales) {
        final arbFile = File('lib/l10n/app_$code.arb');
        expect(arbFile.existsSync(), isTrue,
            reason: 'app_$code.arb dosyası mevcut değil');

        final Map<String, dynamic> arbMap =
            json.decode(arbFile.readAsStringSync());
        expect(arbMap['@@locale'], code,
            reason: 'app_$code.arb içinde @@locale "$code" olmalı');

        final Set<String> arbKeys =
            arbMap.keys.where((k) => !k.startsWith('@')).toSet();

        final missingKeys = enKeys.difference(arbKeys);
        expect(missingKeys, isEmpty,
            reason: 'app_$code.arb içinde eksik anahtarlar var: $missingKeys');

        final extraKeys = arbKeys.difference(enKeys);
        expect(extraKeys, isEmpty,
            reason: 'app_$code.arb içinde fazla anahtarlar var: $extraKeys');

        for (final key in arbKeys) {
          final value = arbMap[key];
          expect(value, isA<String>());
          expect((value as String).trim(), isNotEmpty,
              reason: 'app_$code.arb dosyasında $key boş olamaz');
        }
      }
    });

    test('lookupAppLocalizations ve oyun/yön yardımcıları tüm 7 dilde çalışmalı',
        () {
      const sectors = [
        'north',
        'north_east',
        'east',
        'south_east',
        'south',
        'south_west',
        'west',
        'north_west',
      ];

      for (final code in expectedLocales) {
        final l10n = lookupAppLocalizations(Locale(code));
        expect(l10n.commonOk, isNotEmpty);
        expect(l10n.gameCommonCorrectMsg('Turkey'), contains('Turkey'));
        expect(l10n.profileCorrectLabel(5), contains('5'));

        for (final sector in sectors) {
          expect(l10n.directionName(sector), isNotEmpty);
        }

        for (final meta in gameMetadataList) {
          expect(meta.title(l10n), isNotEmpty);
          expect(meta.description(l10n), isNotEmpty);
          expect(meta.type.profileLabel(l10n), isNotEmpty);
          for (final rule in meta.rules) {
            expect(rule.text(l10n), isNotEmpty);
          }
        }
      }
    });
  });
}
