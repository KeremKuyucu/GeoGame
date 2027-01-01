import 'package:flutter_test/flutter_test.dart';
import 'package:geogame/models/countries.dart';

void main() {
  // ===========================================================================
  // COUNTRY MODEL TESTLERİ
  // ===========================================================================

  group('Country', () {
    late Country turkey;

    setUp(() {
      turkey = Country(
        iso3: 'TUR',
        iso2: 'TR',
        englishName: 'Turkey',
        translations: {
          'tur': {'common': 'Türkiye'},
          'deu': {'common': 'Türkei'},
        },
        flagEmoji: '🇹🇷',
        flagUrl: 'https://flagcdn.com/w320/tr.png',
        capital: 'Ankara',
        continents: ['Asia', 'Europe'],
        isUNMember: true,
        latitude: 39.0,
        longitude: 35.0,
        borders: ['ARM', 'AZE', 'BGR', 'GEO', 'GRC', 'IRN', 'IRQ', 'SYR'],
        area: 783562,
      );
    });

    // =========================================================================
    // getLocalizedName
    // =========================================================================

    group('getLocalizedName', () {
      test('Türkçe isim döndürmeli', () {
        expect(turkey.getLocalizedName('tur'), 'Türkiye');
      });

      test('bilinmeyen dilde İngilizce fallback yapmalı', () {
        expect(turkey.getLocalizedName('xyz'), 'Turkey');
      });
    });

    // =========================================================================
    // checkAnswer
    // =========================================================================

    group('checkAnswer', () {
      test('İngilizce isimle doğru dönmeli', () {
        expect(turkey.checkAnswer('Turkey', 'eng'), true);
      });

      test('Türkçe isimle doğru dönmeli', () {
        expect(turkey.checkAnswer('Türkiye', 'tur'), true);
      });

      test('büyük/küçük harf fark etmemeli', () {
        expect(turkey.checkAnswer('turkey', 'eng'), true);
        expect(turkey.checkAnswer('TURKEY', 'eng'), true);
        expect(turkey.checkAnswer('türkiye', 'tur'), true);
      });

      test('baştaki/sondaki boşluk önemsenmemeli', () {
        expect(turkey.checkAnswer('  Turkey  ', 'eng'), true);
        expect(turkey.checkAnswer(' Türkiye ', 'tur'), true);
      });

      test('yanlış cevab ile false dönmeli', () {
        expect(turkey.checkAnswer('Germany', 'eng'), false);
        expect(turkey.checkAnswer('Almanya', 'tur'), false);
      });

      test('farklı dilde İngilizce isim de kabul edilmeli', () {
        // tur dilinde "Turkey" yazılınca da doğru olmalı
        expect(turkey.checkAnswer('Turkey', 'tur'), true);
      });

      test('boş string false dönmeli', () {
        expect(turkey.checkAnswer('', 'eng'), false);
      });
    });

    // =========================================================================
    // Country.fromJson
    // =========================================================================

    group('Country.fromJson', () {
      test('standart JSON parse edilmeli', () {
        final json = {
          'cca2': 'TR',
          'cca3': 'TUR',
          'name': {'common': 'Turkey'},
          'translations': {
            'tur': {'common': 'Türkiye'}
          },
          'flag': '🇹🇷',
          'flags': {'png': 'https://flagcdn.com/w320/tr.png'},
          'capital': ['Ankara'],
          'continents': ['Asia', 'Europe'],
          'unMember': true,
          'detailed_lat': 39.9334,
          'detailed_lng': 32.8597,
          'borders': ['ARM', 'GRC'],
          'area': 783562,
          'coatOfArms': {'png': 'https://mainfacts.com/media/images/coats_of_arms/tr.png'},
          'population': 85000000,
        };

        final country = Country.fromJson(json);

        expect(country.iso3, 'TUR');
        expect(country.iso2, 'TR');
        expect(country.englishName, 'Turkey');
        expect(country.capital, 'Ankara');
        expect(country.continents, contains('Asia'));
        expect(country.continents, contains('Europe'));
        expect(country.isUNMember, true);
        expect(country.latitude, closeTo(39.93, 0.01));
        expect(country.borders, ['ARM', 'GRC']);
        expect(country.coatOfArmsUrl, 'https://mainfacts.com/media/images/coats_of_arms/tr.png');
        expect(country.population, 85000000);
      });

      test('capital String ise direkt almalı', () {
        final json = {
          'cca2': 'DE',
          'cca3': 'DEU',
          'name': {'common': 'Germany'},
          'capital': 'Berlin',
          'continents': ['Europe'],
          'area': 357114,
        };

        final country = Country.fromJson(json);
        expect(country.capital, 'Berlin');
      });

      test('eksik alanlar için varsayılan değerler kullanılmalı', () {
        final json = <String, dynamic>{
          'cca2': null,
          'cca3': null,
          'name': null,
        };

        final country = Country.fromJson(json);

        expect(country.iso3, '');
        expect(country.iso2, '');
        expect(country.englishName, 'Unknown');
        expect(country.capital, '');
        expect(country.continents, isEmpty);
        expect(country.isUNMember, false);
        expect(country.latitude, 0.0);
        expect(country.longitude, 0.0);
      });
    });

    // =========================================================================
    // AREA FIELD
    // =========================================================================

    group('area', () {
      test('fromJson area doğru parse edilmeli', () {
        final json = {
          'cca2': 'JP',
          'cca3': 'JPN',
          'name': {'common': 'Japan'},
          'continents': ['Asia'],
          'area': 377975.0,
        };

        final country = Country.fromJson(json);
        expect(country.area, 377975.0);
      });

      test('fromJson area null ise 0 olmalı', () {
        final json = {
          'cca2': 'XX',
          'cca3': 'XXX',
          'name': {'common': 'Test'},
        };

        final country = Country.fromJson(json);
        expect(country.area, 0.0);
      });
    });

    // =========================================================================
    // checkAnswer — EDGE CASE'LER
    // =========================================================================

    group('checkAnswer (edge cases)', () {
      test('boş translations ile sadece İngilizce fallback çalışmalı', () {
        final noTranslations = Country(
          iso3: 'TST',
          iso2: 'TS',
          englishName: 'TestCountry',
          translations: {},
          flagEmoji: '',
          flagUrl: '',
          capital: '',
          continents: [],
          isUNMember: false,
          latitude: 0,
          longitude: 0,
          borders: [],
          area: 0,
        );

        expect(noTranslations.checkAnswer('TestCountry', 'tur'), true);
        expect(noTranslations.checkAnswer('testcountry', 'xyz'), true);
        expect(noTranslations.checkAnswer('WrongName', 'tur'), false);
      });

      test('sadece boşluk girildiğinde false dönmeli', () {
        expect(turkey.checkAnswer('   ', 'eng'), false);
      });
    });
  });
}

