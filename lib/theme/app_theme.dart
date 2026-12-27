import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Uygulamanın ortak renkleri. Oyunlara özel renkler `GameMetadata.color`
/// üzerinden gelir, buraya oyun rengi eklenmez.
abstract final class AppColors {
  static const Color primary = Color(0xFF6200EE);
  static const Color primaryLight = Color(0xFFBB86FC);
  static const Color violet = Color(0xFF7C4DFF);
  static const Color pink = Color(0xFFFF2A6D);
  static const Color gold = Color(0xFFFFB300);

  /// Yeşil ve kırmızı yalnızca cevap sonucu için kullanılır.
  /// Üzerlerine beyaz yazı gelebilecek kadar koyudurlar (kontrast >= 4,5).
  static const Color success = Color(0xFF2E7D32);
  static const Color danger = Color(0xFFC62828);

  /// Koyu zemindeki veya ince ikonlardaki sonuç renkleri.
  static const Color successBright = Color(0xFF00C853);
  static const Color dangerBright = Color(0xFFFF5252);

  /// Yazı ve ince ikonlarda, zemine göre okunan sonuç renkleri.
  static Color successOn(bool isDark) => isDark ? successBright : success;
  static Color dangerOn(bool isDark) => isDark ? dangerBright : danger;

  /// Menü sayfalarının tek vurgu rengi.
  static Color accent(bool isDark) => isDark ? primaryLight : primary;

  static const Color ink = Color(0xFF2C2C3E);
  static const Color surfaceDark = Color(0xFF1E1E2C);

  static const List<Color> _pageLight = [Color(0xFFF5F7FA), Color(0xFFC3CFE2)];
  static const List<Color> _pageDark = [Color(0xFF1C1633), Color(0xFF0B0B12)];

  /// Lobi, sıralama, profil ve ayarlar ekranlarının ortak zemini.
  static List<Color> page(bool isDark) => isDark ? _pageDark : _pageLight;
}

/// Yazı boyutu ölçeği.
abstract final class AppFont {
  /// Başlıkların yazı tipi. Gövde metni varsayılan yazı tipinde kalır.
  static const String heading = 'Nunito';

  static const double xs = 12;
  static const double sm = 14;
  static const double md = 16;
  static const double lg = 18;
  static const double xl = 22;
  static const double xxl = 28;
  static const double display = 36;
}

/// Köşe yarıçapı ölçeği.
abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
}

abstract final class AppTheme {
  static final ThemeData light = _build(Brightness.light);
  static final ThemeData dark = _build(Brightness.dark);

  /// Durum çubuğu ikonları: açık temada koyu, koyu temada beyaz.
  static SystemUiOverlayStyle overlayStyle(bool isDark) =>
      (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent);

  static ThemeData _build(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;
    final Color foreground = isDark ? Colors.white : AppColors.ink;

    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        brightness: brightness,
        seedColor: AppColors.primary,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: foreground,
        systemOverlayStyle: overlayStyle(isDark),
      ),
    );
  }
}
