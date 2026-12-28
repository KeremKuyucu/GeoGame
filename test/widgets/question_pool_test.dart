import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/widgets/question_widgets.dart';

import '../helpers/game_harness.dart';

void main() {
  testWidgets('Başkent: başkenti olmayan yer sorulmaz', (t) async {
    await openGame(t, GameType.capital, filter: GameFilter(includeNonUN: true));
    final asked = <String>{};
    for (var i = 0; i < Country.activePool.length; i++) {
      asked.add(Country.targetCountry.capital);
      await GameService.startNewRound();
    }
    expect(asked, isNot(contains('')));
    await settle(t, 2);
    expect(find.byType(CapitalQuestion), findsOneWidget);
  });

  testWidgets('Komşu Değildir: küçük kıtada aynı ülke art arda sorulmaz',
      (t) async {
    // Kuzey Amerika'da en az üç kara komşusu olan yalnız üç ülke var.
    await openGame(
      t,
      GameType.notneighbor,
      filter: GameFilter(
        southAmerica: false,
        asia: false,
        africa: false,
        europe: false,
        oceania: false,
        antarctic: false,
      ),
    );
    for (var i = 0; i < 100; i++) {
      final previous = GameService.neighborSubject.iso3;
      await GameService.startNewRound();
      expect(GameService.neighborSubject.iso3, isNot(previous));
    }
    await settle(t, 2);
  });

  group('Mesafe', () {
    testWidgets('benzer adlı iki ülkeden seçilen sayılır', (t) async {
      // Fransızcada iki Saint-Martin var.
      await openGame(t, GameType.distance,
          buttonMode: false, filter: GameFilter(includeNonUN: true));
      SettingsController.settings.language = 'fr';
      Localization.localeNotifier.value = const Locale('fr');
      Country.targetCountry = byIso('SXM');
      await t.enterText(find.byType(TextField), 'Saint-Martin');
      await settle(t, 2);
      await t.tap(
          find.widgetWithText(ListTile, 'Saint-Martin (partie néerlandaise)'));
      await settle(t, 3);
      expect(GameSession.current.correctCount, 1);
    });

    testWidgets('önceki oyunun tahminleri yeni oyunun kaydına girmez',
        (t) async {
      await openGame(t, GameType.distance, buttonMode: false);
      Country.targetCountry = byIso('TUR');
      await GameService.processDistanceGuess('Brezilya');
      await GameService.initializeGame(GameType.distance);
      Country.targetCountry = byIso('TUR');
      await GameService.processDistanceGuess('Türkiye');
      await t.pump();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('question_logs')!.single,
          contains('"options":["TUR"]'));
      await t.pump(const Duration(seconds: 3));
    });
  });
}
