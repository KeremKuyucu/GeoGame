import 'dart:ui';
import 'package:flutter/material.dart';

/// Uygulama genel ayarlarını (tema, dil, telemetri) temsil eden model
class AppSettings {
  String themeMode; // 'system', 'light', 'dark'
  String language;
  bool telemetryEnabled;
  bool dailyReminder;

  /// MaterialApp'in doğrudan kullanacağı ThemeMode karşılığı
  ThemeMode get flutterThemeMode {
    switch (themeMode) {
      case 'dark':
        return ThemeMode.dark;
      case 'light':
        return ThemeMode.light;
      default:
        return ThemeMode.system;
    }
  }

  /// Geriye dönük uyumluluk ve anlık kontrol için darkTheme:
  bool get darkTheme {
    if (themeMode == 'dark') return true;
    if (themeMode == 'light') return false;
    // 'system' varsayılanında cihazın parlaklığına bakar:
    return PlatformDispatcher.instance.platformBrightness == Brightness.dark;
  }

  set darkTheme(bool value) {
    themeMode = value ? 'dark' : 'light';
  }

  AppSettings({
    String themeMode = 'system',
    bool? darkTheme,
    this.language = '',
    this.telemetryEnabled = true,
    this.dailyReminder = true,
  }) : themeMode = normalizeThemeMode(
          darkTheme != null ? (darkTheme ? 'dark' : 'light') : themeMode,
        );

  static String normalizeThemeMode(String raw) {
    switch (raw.toLowerCase().trim()) {
      case 'dark':
        return 'dark';
      case 'light':
        return 'light';
      default:
        return 'system';
    }
  }

  factory AppSettings.fromMap(Map<String, dynamic> map) {
    String mode = 'system';
    if (map['themeMode'] != null && map['themeMode'].toString().isNotEmpty) {
      mode = map['themeMode'].toString();
    } else if (map['theme'] != null && map['theme'].toString().isNotEmpty) {
      mode = map['theme'].toString();
    } else if (map['darkTheme'] != null) {
      mode = map['darkTheme'] == true ? 'dark' : 'light';
    }

    return AppSettings(
      themeMode: normalizeThemeMode(mode),
      language: map['language']?.toString() ?? '',
      telemetryEnabled: map['telemetryEnabled'] is bool
          ? map['telemetryEnabled'] as bool
          : true,
      dailyReminder:
          map['dailyReminder'] is bool ? map['dailyReminder'] as bool : true,
    );
  }

  Map<String, dynamic> toMap() => {
        'themeMode': themeMode,
        'language': language,
        'telemetryEnabled': telemetryEnabled,
        'dailyReminder': dailyReminder,
      };
}
