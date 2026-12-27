import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/widgets/borderpath_widgets.dart';

import '../helpers/game_harness.dart';

void main() {
  String typed(WidgetTester t) =>
      t.widget<TextField>(find.byType(TextField)).controller!.text;

  for (final type in [
    GameType.capital,
    GameType.flag,
    GameType.distance,
    GameType.borderpath,
  ]) {
    testWidgets('${type.key}: klavye kapanınca yazılanlar silinmez', (t) async {
      await openGame(t, type, buttonMode: false);
      await t.showKeyboard(find.byType(TextField));
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await settle(t, 2);
      await t.enterText(find.byType(TextField), 'isv');
      await settle(t, 2);
      expect(typed(t), 'isv');

      t.view.viewInsets = FakeViewPadding.zero;
      await settle(t, 2);
      expect(typed(t), 'isv');
    });
  }

  for (final type in [
    GameType.capital,
    GameType.flag,
    GameType.distance,
    GameType.borderpath,
  ]) {
    testWidgets('${type.key}: ekran dönünce yazılanlar silinmez', (t) async {
      await openGame(t, type, buttonMode: false, size: const Size(600, 900));
      await t.enterText(find.byType(TextField), 'isv');
      await settle(t, 2);
      t.view.physicalSize = const Size(900, 600);
      await settle(t, 2);
      expect(typed(t), 'isv');
    });
  }

  testWidgets('borderpath: hamleden sonra yazı alanı boşalır', (t) async {
    await openGame(t, GameType.borderpath, buttonMode: false);
    final controller = t
        .widget<BorderPathMapArea>(find.byType(BorderPathMapArea))
        .controller;
    final next = controller.availableNeighbors
        .firstWhere((c) => c.iso3 != controller.targetCountry!.iso3);
    await t.enterText(find.byType(TextField), next.getLocalizedName('tr'));
    await settle(t, 2);
    await t.tap(find.descendant(
        of: find.byType(ListTile),
        matching: find.text(next.getLocalizedName('tr'))));
    await settle(t);
    expect(controller.currentPath.last.iso3, next.iso3);
    expect(typed(t), isEmpty);

    // Yarım yazı geri alınca da temizlenir.
    await t.enterText(find.byType(TextField), 'isv');
    await t.tap(find.byIcon(Icons.undo_rounded));
    await settle(t);
    expect(controller.movesCount, 0);
    expect(typed(t), isEmpty);
  });
}
