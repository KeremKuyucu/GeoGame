import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/widgets/borderpath_widgets.dart';

import '../helpers/game_harness.dart';

void main() {
  Future<void> expectSuggestion(
      WidgetTester t, String typed, String name) async {
    await t.enterText(find.byType(TextField), typed);
    await settle(t, 2);
    expect(find.widgetWithText(ListTile, name), findsOneWidget,
        reason: '"$typed" yazınca $name çıkmalı');
  }

  for (final type in [GameType.capital, GameType.distance]) {
    testWidgets('${type.key}: Türkçe İ ve ı harfleri eşleşir', (t) async {
      await openGame(t, type, buttonMode: false);
      await expectSuggestion(t, 'isveç', 'İsveç');
      await expectSuggestion(t, 'İSVEÇ', 'İsveç');
      await expectSuggestion(t, 'ırak', 'Irak');
      await expectSuggestion(t, 'Irak', 'Irak');
    });
  }

  testWidgets('Sınır Yolu: Türkçe İ eşleşir', (t) async {
    await openGame(t, GameType.borderpath, buttonMode: false);
    final controller = t
        .widget<BorderPathMapArea>(find.byType(BorderPathMapArea))
        .controller;
    controller.availableNeighbors = [byIso('ITA')];
    await expectSuggestion(t, 'ita', 'İtalya');
  });
}
