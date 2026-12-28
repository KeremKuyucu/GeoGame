import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/screens/settings/settings_screen.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/widgets/game_intro_screen.dart';

import '../helpers/game_harness.dart';

/// Ülke seçimi puanı düşürür; oyuncu bunu ayarlarda ve oyun öncesinde görür.
void main() {
  Future<void> show(
    WidgetTester t,
    Widget home, {
    GameFilter? filter,
    String lang = 'tr',
    Size size = const Size(360, 1600),
    double textScale = 1,
  }) async {
    await openGame(t, GameType.flag, filter: filter, lang: lang, size: size);
    await t.pumpWidget(MaterialApp(
      key: UniqueKey(),
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(lang),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ));
    await settle(t);
  }

  Widget intro(GameType type) =>
      GameIntroScreen(metadata: GameMetadata.of(type), onStart: () {});

  testWidgets('ayarlar puan oranını gösterir, seçim değişince günceller',
      (t) async {
    await show(t, const SettingsPage());
    expect(find.textContaining('%84'), findsOneWidget);

    final nonUN = find.ancestor(
        of: find.text('BM Üyeliği Olmayan Ülkeler'),
        matching: find.byType(ListTile));
    await t.tap(find.descendant(of: nonUN, matching: find.byType(Switch)));
    await settle(t);
    expect(SettingsController.gameFilter.includeNonUN, isTrue);
    expect(find.textContaining('%84'), findsNothing);
    expect(find.text('Bütün ülkeler açık, sorular tam puan veriyor.'),
        findsOneWidget);
  });

  testWidgets('oyun öncesinde yalnız puan düşükken bilgi çıkar', (t) async {
    await show(t, intro(GameType.flag));
    expect(find.textContaining('%84'), findsOneWidget);
    await show(t, intro(GameType.daily));
    expect(find.textContaining('%84'), findsNothing);
    await show(t, intro(GameType.flag), filter: GameFilter(includeNonUN: true));
    expect(find.byIcon(Icons.info_rounded), findsNothing);
  });

  testWidgets('bilgi 7 dilde küçük telefonda ve büyük yazıda taşmaz',
      (t) async {
    for (final locale in AppLocalizations.supportedLocales) {
      for (final home in [const SettingsPage(), intro(GameType.borderpath)]) {
        await show(t, home,
            lang: locale.languageCode,
            size: const Size(320, 2600),
            textScale: 1.5);
        expect(t.takeException(), isNull, reason: '$locale');
        expect(find.textContaining('84'), findsOneWidget, reason: '$locale');
      }
    }
  });
}
