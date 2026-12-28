import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/widgets/distance_widgets.dart';

import '../helpers/game_harness.dart';

void main() {
  const statusBar = 24.0;
  const types = [
    GameType.flag,
    GameType.capital,
    GameType.coatofarms,
    GameType.borderline,
    GameType.distance,
    GameType.borderpath,
  ];
  const cases = [
    (Size(640, 360), 200.0),
    (Size(640, 360), 220.0),
    (Size(800, 360), 220.0),
    // Testte reklam çizilmez; 360'tan 50 piksellik reklam payı düşülmüştür.
    (Size(640, 310), 200.0),
  ];

  String typed(WidgetTester t) =>
      t.widget<TextField>(find.byType(TextField)).controller!.text;

  for (final type in types) {
    for (final (size, keyboard) in cases) {
      testWidgets(
          '${type.key}: yatayda klavye açılınca taşmaz '
          '(${size.width.round()}x${size.height.round()}, '
          'klavye ${keyboard.round()})', (t) async {
        t.view.padding = const FakeViewPadding(top: statusBar);
        await openGame(t, type, buttonMode: false, size: size);
        expect(t.takeException(), isNull);

        final field = find.byType(TextField);
        await t.showKeyboard(field);
        // Klavye kayarak açılır; aradaki boylarda da taşmamalı.
        for (var inset = 20.0; inset <= keyboard; inset += 20) {
          t.view.viewInsets = FakeViewPadding(bottom: inset);
          await t.pump(const Duration(milliseconds: 16));
          expect(t.takeException(), isNull, reason: 'klavye $inset');
        }
        await settle(t, 3);
        expect(t.takeException(), isNull);
        expect(t.testTextInput.hasAnyClients, isTrue);
        final rect = t.getRect(field);
        expect(rect.top, greaterThanOrEqualTo(statusBar));
        expect(rect.bottom, lessThanOrEqualTo(size.height - keyboard));
        expect(field.hitTestable(), findsOneWidget);

        await t.enterText(field, 'isv');
        await settle(t, 2);
        t.view.viewInsets = FakeViewPadding.zero;
        await settle(t, 3);
        expect(t.takeException(), isNull, reason: 'klavye kapandı');
        expect(t.testTextInput.hasAnyClients, isTrue);
        expect(typed(t), 'isv');
      });
    }

    testWidgets('${type.key}: yazarken telefon yatay çevrilince yazı kalır',
        (t) async {
      await openGame(t, type, buttonMode: false, size: const Size(360, 640));
      await t.showKeyboard(find.byType(TextField));
      t.view.viewInsets = const FakeViewPadding(bottom: 260);
      await settle(t, 2);
      await t.enterText(find.byType(TextField), 'isv');
      await settle(t, 2);
      t.view
        ..physicalSize = const Size(640, 360)
        ..viewInsets = const FakeViewPadding(bottom: 200);
      await settle(t, 3);
      expect(t.takeException(), isNull);
      expect(t.testTextInput.hasAnyClients, isTrue);
      expect(typed(t), 'isv');
    });
  }

  testWidgets('distance: tahminler varken de yatayda taşmaz', (t) async {
    t.view.padding = const FakeViewPadding(top: statusBar);
    await openGame(t, GameType.distance, size: const Size(640, 310));
    Country.targetCountry = byIso('TUR');
    for (final name in ['Brezilya', 'Fransa']) {
      await t.enterText(find.byType(TextField), name);
      await settle(t, 2);
      await t.tap(find.widgetWithText(ListTile, name));
      await settle(t, 2);
      expect(t.takeException(), isNull, reason: name);
    }
    expect(find.byType(DistanceGuessCard), findsNWidgets(2));
    await t.showKeyboard(find.byType(TextField));
    t.view.viewInsets = const FakeViewPadding(bottom: 200);
    await settle(t, 2);
    expect(t.takeException(), isNull);
    expect(find.byType(TextField).hitTestable(), findsOneWidget);
  });
}
