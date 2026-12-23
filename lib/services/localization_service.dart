import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geogame/l10n/generated/app_localizations.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/preferences_service.dart';

/// Uygulamanın aktif [Locale] durumunu ve desteklenen dillerini yöneten servis.
abstract final class Localization {
  /// Desteklenen diller (ISO 639-1 -> görünen ad).
  static const Map<String, String> languages = {
    'en': 'English',
    'tr': 'Türkçe',
    'de': 'Deutsch',
    'es': 'Español',
    'fr': 'Français',
    'pt': 'Português',
    'ru': 'Русский',
  };

  /// Eski sürümlerde SharedPreferences'a kaydedilen ISO3 kodlarını ISO2'ye taşır.
  static const Map<String, String> _legacyIso3ToIso2 = {
    'eng': 'en',
    'tur': 'tr',
    'deu': 'de',
    'spa': 'es',
    'fra': 'fr',
    'por': 'pt',
    'rus': 'ru',
  };

  /// MaterialApp'i reaktif olarak güncelleyen aktif [Locale] bildiricisi.
  static final ValueNotifier<Locale> localeNotifier =
      ValueNotifier<Locale>(const Locale('en'));

  static Locale get currentLocale => localeNotifier.value;
  static String get currentLanguage => localeNotifier.value.languageCode;
  static List<String> get supportedLanguages => languages.keys.toList();

  /// BuildContext olmayan servisler için senkron [AppLocalizations] erişimi.
  static AppLocalizations get current => lookupAppLocalizations(currentLocale);

  static String getDisplayName(String code) =>
      languages[normalizeCode(code)] ?? code;

  /// Verilen dil kodunu (`tr`, `tur`, `tr_TR` vb.) desteklenen ISO2 koduna
  /// dönüştürür; desteklenmiyorsa `'en'` döner.
  static String normalizeCode(String code) {
    final clean = code.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    if (languages.containsKey(clean)) return clean;
    final mapped = _legacyIso3ToIso2[clean];
    if (mapped != null && languages.containsKey(mapped)) return mapped;
    return 'en';
  }

  /// Kayıtlı veya sistem dilini algılar, eski ISO3 kaydını ISO2'ye taşır.
  static Future<void> init() async {
    final saved = SettingsController.settings.language.trim();
    final resolved = saved.isEmpty
        ? normalizeCode(PlatformDispatcher.instance.locale.languageCode)
        : normalizeCode(saved);

    final needsSave = SettingsController.settings.language != resolved;
    SettingsController.settings.language = resolved;
    localeNotifier.value = Locale(resolved);

    if (needsSave) {
      await PreferencesService.saveConfig();
    }
  }

  /// Aktif uygulama dilini değiştirir ve kaydeder.
  static Future<void> setLocale(String languageCode) async {
    final resolved = normalizeCode(languageCode);
    SettingsController.settings.language = resolved;
    await PreferencesService.saveConfig();
    localeNotifier.value = Locale(resolved);
  }
}
