import 'package:flutter/material.dart';

import 'package:geogame/models/game_metadata.dart';

/// Bir oyunun tüm ekranlarda kullanılan renkleri.
/// Tek kaynak `GameMetadata.color`; zemin, kart ve vurgu ondan türetilir.
class GamePalette {
  final Color base;
  final bool isDark;

  const GamePalette._(this.base, this.isDark);

  factory GamePalette.of(GameType type, {required bool isDark}) =>
      GamePalette._(GameMetadata.of(type).color, isDark);

  List<Color> get background => isDark
      ? [
          Color.lerp(const Color(0xFF14141F), base, 0.32)!,
          const Color(0xFF0B0B12),
        ]
      : [
          Color.lerp(Colors.white, base, 0.07)!,
          Color.lerp(Colors.white, base, 0.26)!,
        ];

  Color get card => isDark
      ? Color.lerp(const Color(0xFF1E1E2C), base, 0.14)!
      : Colors.white;

  Color get cardBorder => isDark
      ? Colors.white.withValues(alpha: 0.10)
      : base.withValues(alpha: 0.14);

  Color get text => isDark ? Colors.white : const Color(0xFF1F1F2B);

  Color get textMuted => isDark
      ? Colors.white.withValues(alpha: 0.70)
      : const Color(0xFF1F1F2B).withValues(alpha: 0.68);

  /// Metin ve ikon vurgusu. Koyu zeminde okunması için açılır.
  Color get accent => isDark ? Color.lerp(base, Colors.white, 0.45)! : base;

  List<BoxShadow> get shadow => [
        BoxShadow(
          color: isDark
              ? Colors.black.withValues(alpha: 0.30)
              : base.withValues(alpha: 0.14),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ];
}
