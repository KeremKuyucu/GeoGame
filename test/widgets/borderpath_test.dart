import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/screens/games/borderpath/borderpath_controller.dart';
import 'package:geogame/widgets/borderpath_widgets.dart';

import '../helpers/game_harness.dart';

void main() {
  BorderPathGameController controllerOf(WidgetTester t) =>
      t.widget<BorderPathMapArea>(find.byType(BorderPathMapArea)).controller;

  /// Hedefin bir komşusundan hedefe geçerek turu bitirir.
  Future<void> win(WidgetTester t) async {
    final controller = controllerOf(t);
    controller.currentPath = [byIso('GRC')];
    controller.targetCountry = byIso('TUR');
    controller.optimalPathLength = 1;
    controller.availableNeighbors = [byIso('TUR')];
    t
        .state(find.byWidgetPredicate(
            (w) => '${w.runtimeType}' == 'BorderPathGame'))
        // ignore: invalid_use_of_protected_member
        .setState(() {});
    await t.pump();
    final button = find.widgetWithText(FilledButton, 'Türkiye');
    await t.ensureVisible(button);
    await t.tap(button);
    await settle(t, 3);
    expect(find.byType(BorderPathVictoryDialog), findsOneWidget);
  }

  testWidgets('kara komşusu olmayan kıtada (Antarktika) da soru çıkar', (t) async {
    await openGame(
      t,
      GameType.borderpath,
      filter: GameFilter(
        northAmerica: false,
        southAmerica: false,
        asia: false,
        africa: false,
        europe: false,
        oceania: false,
        includeNonUN: true,
      ),
    );
    expect(Country.activePool.length, greaterThanOrEqualTo(4));
    expect(find.byType(BorderPathMapArea), findsOneWidget);
  });

  testWidgets('kazanma penceresi kazanılan puanı yazar', (t) async {
    await openGame(t, GameType.borderpath);
    await win(t);
    final dialog = t.widget<BorderPathVictoryDialog>(
        find.byType(BorderPathVictoryDialog));
    expect(GameSession.current.totalScore, greaterThan(0));
    expect(dialog.score, GameSession.current.totalScore);
  });

  testWidgets('kazanma penceresinde geri tuşu oyunu kilitlemez', (t) async {
    await openGame(t, GameType.borderpath);
    await win(t);
    await t.binding.handlePopRoute();
    await settle(t, 6);
    // Bitmiş haritada yapılacak bir şey yok; lobiye dönülür.
    expect(find.text('LOBİ'), findsOneWidget);
  });

  testWidgets('klavye açılınca yazı alanı kapanmaz', (t) async {
    await openGame(t, GameType.borderpath, buttonMode: false);
    await t.tap(find.byType(TextField));
    await t.pump();
    expect(t.testTextInput.hasAnyClients, isTrue);
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    await settle(t, 3);
    expect(t.testTextInput.hasAnyClients, isTrue);
  });
}
