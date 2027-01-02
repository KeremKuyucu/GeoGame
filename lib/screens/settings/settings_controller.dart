import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:geogame/models/app_settings.dart';
import 'package:geogame/models/countries.dart';
import 'package:geogame/screens/main_scaffold/main_scaffold_controller.dart';
import 'package:geogame/services/ad_service.dart';
import 'package:geogame/services/auth_service.dart';
import 'package:geogame/services/daily_reminder_service.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/services/preferences_service.dart';
import 'package:geogame/widgets/feedback_dialog.dart';
import 'package:geogame/widgets/restart_widget.dart';
import 'package:geogame/theme/app_theme.dart';

export 'package:geogame/models/app_settings.dart';
export 'package:geogame/models/countries.dart' show GameFilter;

class SettingsController {
  static AppSettings settings = AppSettings();
  static GameFilter gameFilter = GameFilter();
  static final ValueNotifier<ThemeMode> themeModeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.system);
  static String get language => settings.language;
  static List<Country> get filteredCountries => Country.filter(gameFilter);

  bool get isAuthenticated => AuthService.isAuthenticated;
  String get userName => AuthService.user.name;
  String get userAvatar => AuthService.user.avatarUrl;
  String get themeMode => settings.themeMode;
  bool get isDarkTheme => settings.darkTheme;
  bool get isButtonMode => gameFilter.isButtonMode;
  String get currentLanguage => language;
  bool get isTelemetryEnabled => settings.telemetryEnabled;

  bool get europeEnabled => gameFilter.europe;
  bool get asiaEnabled => gameFilter.asia;
  bool get africaEnabled => gameFilter.africa;
  bool get northAmericaEnabled => gameFilter.northAmerica;
  bool get southAmericaEnabled => gameFilter.southAmerica;
  bool get oceaniaEnabled => gameFilter.oceania;
  bool get antarcticaEnabled => gameFilter.antarctic;
  bool get includeNonUN => gameFilter.includeNonUN;

  Future<void> signOut() => AuthService.signOut();
  Future<void> navigateToAuth(BuildContext context) =>
      Navigator.pushNamed(context, '/auth');
  void showSnackBar(BuildContext context, String message, Color color) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(message,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.bold)),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          elevation: 4,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
          margin: const EdgeInsets.all(16)));
  Future<void> restartApp(BuildContext context) async {
    MainScaffoldController.selectedIndex = 0;
    await Localization.init();
    if (context.mounted) RestartWidget.restartApp(context);
  }

  void setButtonMode(bool value) =>
      _save(() => gameFilter.isButtonMode = value);


  static Future<void> applyTheme([String? mode]) async {
    final normalized = AppSettings.normalizeThemeMode(mode ?? settings.themeMode);
    settings.themeMode = normalized;
    switch (normalized) {
      case 'dark':
        themeModeNotifier.value = ThemeMode.dark;
        break;
      case 'light':
        themeModeNotifier.value = ThemeMode.light;
        break;
      case 'system':
      default:
        themeModeNotifier.value = ThemeMode.system;
        break;
    }
  }

  Future<void> setThemeMode(String value) async {
    final normalized = AppSettings.normalizeThemeMode(value);
    settings.themeMode = normalized;
    await applyTheme(normalized);
    await PreferencesService.saveConfig();
  }

  void setDarkTheme(bool value) {
    setThemeMode(value ? 'dark' : 'light');
  }

  void setTelemetryEnabled(bool value) =>
      _save(() => settings.telemetryEnabled = value);

  Future<void> changeLanguage(String code, BuildContext context) async {
    final normalized = Localization.normalizeCode(code);
    if (normalized == Localization.currentLanguage) return;
    await Localization.setLocale(normalized);
  }

  void setEuropeFilter(bool value) => _updatePool(() => gameFilter.europe = value);
  void setAsiaFilter(bool value) => _updatePool(() => gameFilter.asia = value);
  void setAfricaFilter(bool value) => _updatePool(() => gameFilter.africa = value);
  void setNorthAmericaFilter(bool value) => _updatePool(() => gameFilter.northAmerica = value);
  void setSouthAmericaFilter(bool value) => _updatePool(() => gameFilter.southAmerica = value);
  void setOceaniaFilter(bool value) => _updatePool(() => gameFilter.oceania = value);
  void setAntarcticaFilter(bool value) => _updatePool(() => gameFilter.antarctic = value);
  void setIncludeNonUN(bool value) => _updatePool(() => gameFilter.includeNonUN = value);

  static void _save(void Function() update) {
    update();
    PreferencesService.saveConfig();
  }

  static void _updatePool(void Function() update) {
    update();
    Country.updateActivePool(gameFilter);
    PreferencesService.saveConfig();
  }

  // --- Sürüm ve Gizlilik Bilgileri ---
  String appVersion = '';
  bool isPrivacyOptionsRequired = false;

  Future<String> loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      appVersion = 'GeoGame v${info.version}';
    } catch (e) {
      debugPrint('Error loading app version: $e');
      appVersion = 'GeoGame';
    }
    return appVersion;
  }

  Future<bool> checkPrivacyOptionsRequired() async {
    isPrivacyOptionsRequired = await AdService.isPrivacyOptionsRequired();
    return isPrivacyOptionsRequired;
  }

  void showAdPreferences(BuildContext context) {
    AdService.showPrivacyOptionsForm(context);
  }

  // --- Seri Hatırlatıcısı ---
  /// Ayar açık olsa da izin yoksa bildirim gelmez; düğme kapalı görünür.
  bool isReminderOn = false;

  Future<void> loadReminder() async => isReminderOn =
      settings.dailyReminder && await DailyReminderService.hasPermission();

  Future<void> setReminder(bool value) async {
    _save(() => settings.dailyReminder = value);
    if (value) await DailyReminderService.requestPermission();
    await DailyReminderService.refresh();
    await loadReminder();
  }

  // --- Oturum Yönetimi ---
  Future<void> handleSignOut(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final successMessage = context.l10n.authLogoutSuccess;
    await signOut();
    messenger.showSnackBar(
      SnackBar(
        content: Text(successMessage),
        backgroundColor: Colors.green,
      ),
    );
  }

  // --- Harici Bağlantılar ---
  Future<void> launchPlayStore() async {
    final Uri marketUri =
        Uri.parse('market://details?id=com.keremkuyucu.geogame');
    final Uri webUri = Uri.parse(
        'https://play.google.com/store/apps/details?id=com.keremkuyucu.geogame');

    try {
      if (await canLaunchUrl(marketUri)) {
        await launchUrl(marketUri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(webUri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('Play Store linki açılamadı: $e');
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> launchURL(String urlString) async {
    final Uri uri = Uri.parse(urlString);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      debugPrint('Link açılamadı: $urlString');
    }
  }

  Future<void> openWebsite() => launchURL('https://geogame.kuyucu.dev');
  Future<void> openGitHub() => launchURL('https://github.com/KeremKuyucu/GeoGame');

  /// Bildirim göndermek oturum ister. Kullanıcı boşuna yazmasın diye giriş,
  /// form açılmadan önce kontrol edilir.
  void showFeedbackDialog(BuildContext context) {
    if (!isAuthenticated) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(context.l10n.authLoginRequired),
            behavior: SnackBarBehavior.floating,
            persist: false,
            action: SnackBarAction(
              label: context.l10n.authLogin,
              onPressed: () {
                if (context.mounted) navigateToAuth(context);
              },
            ),
          ),
        );
      return;
    }

    showDialog(
      context: context,
      // Yanlışlıkla dışarı dokununca yazılanlar silinmesin.
      barrierDismissible: false,
      builder: (BuildContext context) => const FeedbackDialog(),
    );
  }

  // --- Telemetri İşlemleri ---
  Future<bool?> showTelemetryConfirmDialog(BuildContext context, bool isDark) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF2C2C2E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
        title: Text(
          ctx.l10n.settingsTelemetryDialogTitle,
          style: TextStyle(
            color: isDark ? Colors.white : Colors.black87,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          ctx.l10n.settingsTelemetryDialogMessage,
          style: TextStyle(
            color: isDark ? Colors.grey[300] : Colors.grey[700],
            fontSize: AppFont.sm,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              ctx.l10n.settingsTelemetryCancel,
              style: TextStyle(
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.l10n.settingsTelemetryDisable),
          ),
        ],
      ),
    );
  }

  Future<void> handleTelemetryChange(
      BuildContext context, bool targetValue, bool isDark) async {
    if (!targetValue) {
      final shouldDisable = await showTelemetryConfirmDialog(context, isDark);
      if (shouldDisable != true) return;
    }
    setTelemetryEnabled(targetValue);
  }
}
