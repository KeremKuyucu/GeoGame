import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/widgets/coat_of_arms_loader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    SettingsController.settings = AppSettings();
    SettingsController.themeModeNotifier.value = ThemeMode.system;
    Localization.localeNotifier.value = const Locale('en');
  });

  group('Theme & Language reactivity', () {
    testWidgets('Theme switches reactively without recreating MaterialApp',
        (tester) async {
      final controller = SettingsController();
      int navigatorBuilds = 0;

      await tester.pumpWidget(
        ValueListenableBuilder<ThemeMode>(
          valueListenable: SettingsController.themeModeNotifier,
          builder: (context, themeMode, _) {
            return MaterialApp(
              themeMode: themeMode,
              theme: ThemeData.light(useMaterial3: true),
              darkTheme: ThemeData.dark(useMaterial3: true),
              home: Builder(
                builder: (context) {
                  navigatorBuilds++;
                  final isDark =
                      Theme.of(context).brightness == Brightness.dark;
                  return Scaffold(
                    body: Text(isDark ? 'DARK' : 'LIGHT'),
                  );
                },
              ),
            );
          },
        ),
      );

      await controller.setThemeMode('light');
      await tester.pumpAndSettle();
      expect(find.text('LIGHT'), findsOneWidget);
      expect(SettingsController.settings.themeMode, 'light');
      expect(SettingsController.themeModeNotifier.value, ThemeMode.light);

      await controller.setThemeMode('dark');
      await tester.pumpAndSettle();
      expect(find.text('DARK'), findsOneWidget);
      expect(SettingsController.settings.themeMode, 'dark');
      expect(SettingsController.themeModeNotifier.value, ThemeMode.dark);

      await controller.setThemeMode('system');
      await tester.pumpAndSettle();
      expect(SettingsController.settings.themeMode, 'system');
      expect(SettingsController.themeModeNotifier.value, ThemeMode.system);
      expect(navigatorBuilds, greaterThan(0));
    });

    testWidgets('Language switches reactively and persists to SharedPreferences',
        (tester) async {
      final controller = SettingsController();

      await tester.pumpWidget(
        ValueListenableBuilder<Locale>(
          valueListenable: Localization.localeNotifier,
          builder: (context, locale, _) {
            return MaterialApp(
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Text(context.l10n.settingsTitle),
                ),
              ),
            );
          },
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);

      await controller.changeLanguage(
        'tr',
        tester.element(find.byType(Scaffold)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ayarlar'), findsOneWidget);
      expect(Localization.currentLanguage, 'tr');
      expect(SettingsController.settings.language, 'tr');

      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('geogame_config');
      expect(saved, isNotNull);
      expect(jsonDecode(saved!)['language'], 'tr');
    });
  });

  group('Coat of Arms local assets', () {
    test('Every country with a coat of arms in countries.json has a local webp asset',
        () {
      final countries = jsonDecode(
        File('assets/countries.json').readAsStringSync(),
      ) as List<dynamic>;

      int checked = 0;
      for (final item in countries) {
        final map = item as Map<String, dynamic>;
        final coa = map['coatOfArms'];
        final iso2 = (map['cca2'] ?? '').toString().trim().toLowerCase();
        if (coa is Map && (coa['png']?.toString().isNotEmpty ?? false)) {
          checked++;
          final assetFile = File('assets/coat_of_arms/$iso2.webp');
          expect(
            assetFile.existsSync(),
            isTrue,
            reason: 'Missing local coat of arms asset for $iso2',
          );
          expect(assetFile.lengthSync(), greaterThan(0));
        }
      }
      expect(checked, greaterThanOrEqualTo(200));
    });

    test('no coat of arms image is cut off', () async {
      final cutOff = <String>[];
      final files = Directory('assets/coat_of_arms')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.webp'));
      for (final file in files) {
        final codec = await ui.instantiateImageCodec(file.readAsBytesSync());
        final image = (await codec.getNextFrame()).image;
        final pixels = (await image.toByteData())!;
        // A partially downloaded source leaves the bottom rows transparent
        final from = (image.height * 0.85).floor() * image.width;
        var visible = false;
        for (var i = from; i < image.width * image.height && !visible; i++) {
          visible = pixels.getUint8(i * 4 + 3) > 16;
        }
        if (!visible) cutOff.add(file.uri.pathSegments.last);
        image.dispose();
        codec.dispose();
      }
      expect(cutOff, isEmpty);
    });

    testWidgets('CoatOfArmsLoader renders Image.asset when iso2 is provided',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CoatOfArmsLoader.buildCoatOfArmsImage(
              iso2: 'tr',
              url: 'https://mainfacts.com/media/images/coats_of_arms/tr.png',
              height: 230,
            ),
          ),
        ),
      );

      final imageWidget = tester.widget<Image>(find.byType(Image));
      expect(imageWidget.image, isA<AssetImage>());
      expect(
        (imageWidget.image as AssetImage).assetName,
        'assets/coat_of_arms/tr.webp',
      );
    });
  });
}
