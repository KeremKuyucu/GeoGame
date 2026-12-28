import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game_metadata.dart';

import '../helpers/game_harness.dart';

/// Yazma [gate] açılana kadar bitmez.
class _SlowStore extends InMemorySharedPreferencesStore {
  _SlowStore() : super.empty();
  final gate = Completer<void>();
  final saved = <Object>[];

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    await gate.future;
    saved.add(value);
    return super.setValue(valueType, key, value);
  }
}

void main() {
  for (final type in [GameType.flag, GameType.distance]) {
    testWidgets('${type.key}: doğru cevap kaydedilirken basılan Pas soru atlatmaz',
        (t) async {
      await openGame(t, type, buttonMode: false, lang: 'en');
      SharedPreferences.resetStatic();
      final store = _SlowStore();
      SharedPreferencesStorePlatform.instance = store;

      Country.targetCountry = byIso('TUR');
      await t.enterText(find.byType(TextField), 'Turkey');
      await settle(t, 2);
      await t.tap(find.widgetWithText(ListTile, 'Turkey'));
      await t.pump();
      expect(GameSession.current.correctCount, 1);

      if (find.text('OK').evaluate().isNotEmpty) {
        await t.tap(find.text('OK'));
        await settle(t, 2);
      }
      await t.tap(find.text('Pass'));
      await t.pump();
      final current = Country.targetCountry.iso3;
      store.gate.complete();
      await settle(t, 3);
      expect(Country.targetCountry.iso3, current);
      expect(store.saved, hasLength(1));
      await t.pump(const Duration(seconds: 3));
    });
  }
}
