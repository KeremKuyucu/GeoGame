import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/widgets/game_cover.dart';

void main() {
  Future<Rect> imageRect(WidgetTester t, Size box) async {
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: box,
          child: GameCover(metadata: gameMetadataList.first),
        ),
      ),
    ));
    return t.getRect(find.byType(Image));
  }

  testWidgets('telefon kartında kapak bütün alanı doldurur', (t) async {
    expect(await imageRect(t, const Size(360, 200)),
        const Rect.fromLTWH(0, 0, 360, 200));
  });

  testWidgets('yassı kartta kapak kırpılmadan sağda durur', (t) async {
    for (final box in const [Size(780, 280), Size(660, 180)]) {
      final rect = await imageRect(t, box);
      expect(rect.height, box.height);
      expect(rect.width / rect.height, closeTo(GameCover.aspectRatio, 0.01));
      expect(rect.center.dx, greaterThan(box.width / 2));
      expect(rect.right, lessThanOrEqualTo(box.width));
    }
  });
}
