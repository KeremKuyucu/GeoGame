import 'package:flutter/material.dart';

import 'package:geogame/models/game_metadata.dart';

/// Oyunun kapak görseli; bulunduğu alanı doldurur.
///
/// Alan görselden belirgin biçimde yassıysa (geniş ekran, yatay telefon)
/// görsel kırpılmaz: bütün hâlinde sağa yaslanır ve kenarları oyunun rengine
/// karışır. Yazılar solda kaldığı için üst üste binmezler.
class GameCover extends StatelessWidget {
  final GameMetadata metadata;

  const GameCover({super.key, required this.metadata});

  /// Kapak dosyalarının en-boy oranı (tool/build_covers.py).
  static const double aspectRatio = 1376 / 768;

  /// Bu oranın üstünde kırpma, kapaktaki asıl nesneyi kesmeye başlar.
  static const double _maxCroppedRatio = 2.3;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      metadata.img,
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        if (size.width <= size.height * _maxCroppedRatio) {
          return SizedBox.expand(child: image);
        }
        return ColoredBox(
          color: metadata.color,
          child: Align(
            alignment: const Alignment(0.72, 0),
            child: AspectRatio(
              aspectRatio: aspectRatio,
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (bounds) => const LinearGradient(
                  colors: [
                    Colors.transparent,
                    Colors.black,
                    Colors.black,
                    Colors.transparent,
                  ],
                  stops: [0.0, 0.22, 0.78, 1.0],
                ).createShader(bounds),
                child: image,
              ),
            ),
          ),
        );
      },
    );
  }
}
