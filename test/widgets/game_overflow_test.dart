import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/widgets/borderpath_widgets.dart';

import '../helpers/game_harness.dart';

void main() {
  const langs = ['de', 'en', 'es', 'fr', 'pt', 'ru', 'tr'];
  const cases = [
    (Size(320, 568), 1.0),
    (Size(320, 568), 1.6),
    (Size(360, 640), 1.0),
    (Size(360, 640), 1.6),
  ];

  for (final (size, scale) in cases) {
    final name = '${size.width.round()}x${size.height.round()}, yazı $scale';

    testWidgets('Mesafe: düğmeler ekrandan taşmaz ($name)', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      for (final lang in langs) {
        await openGame(t, GameType.distance, size: size, lang: lang);
        expect(t.takeException(), isNull, reason: lang);
        await t.showKeyboard(find.byType(TextField));
        t.view.viewInsets = const FakeViewPadding(bottom: 260);
        await settle(t, 1);
        expect(t.takeException(), isNull, reason: '$lang, klavye');
        t.view.viewInsets = FakeViewPadding.zero;
      }
    });

    testWidgets('Sınır Yolu: harita ezilmez, içerik taşmaz ($name)', (t) async {
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
      for (final lang in langs) {
        await openGame(t, GameType.borderpath, size: size, lang: lang);
        expect(t.takeException(), isNull, reason: lang);
        if (scale == 1) continue;
        expect(t.getSize(find.byType(BorderPathMapArea)).height,
            greaterThan(150),
            reason: lang);
      }
    });
  }
}
