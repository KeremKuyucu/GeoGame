import 'package:flutter/material.dart';

import 'package:geogame/services/auth_service.dart';
import 'package:geogame/services/ad_service.dart';
import 'package:geogame/services/daily_reminder_service.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/widgets/settings_widgets.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/widgets/page_scaffold.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final SettingsController _controller = SettingsController();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    AuthService.userNotifier.addListener(_onUserChanged);
    // Bildirim izni telefonun ayarlarından değiştirilip dönülmüş olabilir.
    _lifecycle = AppLifecycleListener(onResume: _loadReminder);
    _initSettingsData();
  }

  Future<void> _initSettingsData() async {
    await Future.wait([
      _controller.loadAppVersion(),
      _controller.checkPrivacyOptionsRequired(),
      _controller.loadReminder(),
    ]);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    AuthService.userNotifier.removeListener(_onUserChanged);
    _lifecycle.dispose();
    super.dispose();
  }

  void _onUserChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadReminder() async {
    await _controller.loadReminder();
    if (mounted) setState(() {});
  }

  Future<void> _changeReminder(bool enabled) async {
    await _controller.setReminder(enabled);
    if (mounted) setState(() {});
  }

  Future<void> _changeTelemetry(bool enabled) async {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    await _controller.handleTelemetryChange(context, enabled, isDark);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return PageScaffold(
      icon: Icons.tune_rounded,
      title: context.l10n.settingsTitle,
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16.0,
          kToolbarHeight + MediaQuery.of(context).padding.top + 8,
          16.0,
          95.0,
        ),
        children: [
          // Hesap bölümü
          Container(
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.surfaceDark.withValues(alpha: 0.85)
                  : Colors.white.withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : Colors.white.withValues(alpha: 0.8),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: !_controller.isAuthenticated
                ? SettingsGuestCard(
                    controller: _controller,
                    isDark: isDark,
                    onAuthComplete: () => setState(() {}),
                  )
                : SettingsProfileCard(
                    controller: _controller,
                    isDark: isDark,
                    onSignOut: () async {
                      await _controller.handleSignOut(context);
                      if (mounted) setState(() {});
                    },
                  ),
          ),
          const SizedBox(height: 25),

          // Genel ayarlar
          SettingsSectionHeader(title: context.l10n.settingsGeneralTitle),
          SettingsContainer(
            isDark: isDark,
            children: [
              SettingsTile(
                title: context.l10n.settingsMultipleChoiceMode,
                icon: Icons.grid_view_rounded,
                isDark: isDark,
                isSwitch: true,
                switchValue: _controller.isButtonMode,
                onSwitchChanged: (v) =>
                    setState(() => _controller.setButtonMode(v)),
              ),
              SettingsDivider(isDark: isDark),
              SettingsThemeTile(
                controller: _controller,
                isDark: isDark,
                onThemeChanged: () {
                  if (mounted) setState(() {});
                },
              ),
              SettingsDivider(isDark: isDark),
              SettingsTile(
                title: context.l10n.settingsUseAnonymousData,
                icon: Icons.security_rounded,
                isDark: isDark,
                isSwitch: true,
                switchValue: _controller.isTelemetryEnabled,
                onSwitchChanged: _changeTelemetry,
                onTap: () => _changeTelemetry(!_controller.isTelemetryEnabled),
              ),
              if (DailyReminderService.isSupported) ...[
                SettingsDivider(isDark: isDark),
                SettingsTile(
                  title: context.l10n.settingsDailyReminder,
                  subtitle: context.l10n.settingsDailyReminderDesc,
                  icon: Icons.notifications_rounded,
                  isDark: isDark,
                  isSwitch: true,
                  switchValue: _controller.isReminderOn,
                  onSwitchChanged: _changeReminder,
                  onTap: () => _changeReminder(!_controller.isReminderOn),
                ),
              ],
              SettingsDivider(isDark: isDark),
              SettingsLanguageTile(
                controller: _controller,
                isDark: isDark,
                onLanguageChanged: () {
                  if (mounted) setState(() {});
                },
              ),
              if (AdService.isSupported &&
                  _controller.isPrivacyOptionsRequired) ...[
                SettingsDivider(isDark: isDark),
                SettingsTile(
                  title: context.l10n.settingsAdPreferences,
                  subtitle: context.l10n.settingsAdPreferencesDesc,
                  icon: Icons.ads_click_rounded,
                  isDark: isDark,
                  onTap: () => _controller.showAdPreferences(context),
                ),
              ],
            ],
          ),
          const SizedBox(height: 25),

          // Kıta filtreleri
          SettingsSectionHeader(title: context.l10n.settingsContinentTitle),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
            child: Text(
              GameService.scorePercent < 100
                  ? context.l10n.settingsScorePercent(GameService.scorePercent)
                  : context.l10n.settingsScoreFull,
              style: TextStyle(
                fontSize: AppFont.sm,
                color: isDark ? Colors.grey[300] : Colors.grey[800],
              ),
            ),
          ),
          SettingsContainer(
            isDark: isDark,
            children: [
              SettingsTile(
                title: context.l10n.settingsContinentsEurope,
                icon: Icons.castle_rounded,
                isDark: isDark,
                isSwitch: true,
                switchValue: _controller.europeEnabled,
                onSwitchChanged: (v) =>
                    setState(() => _controller.setEuropeFilter(v)),
              ),
              SettingsDivider(isDark: isDark),
              SettingsTile(
                title: context.l10n.settingsContinentsAsia,
                icon: Icons.temple_buddhist,
                isDark: isDark,
                isSwitch: true,
                switchValue: _controller.asiaEnabled,
                onSwitchChanged: (v) =>
                    setState(() => _controller.setAsiaFilter(v)),
              ),
              SettingsDivider(isDark: isDark),
              SettingsTile(
                title: context.l10n.settingsContinentsAfrica,
                icon: Icons.landscape_rounded,
                isDark: isDark,
                isSwitch: true,
                switchValue: _controller.africaEnabled,
                onSwitchChanged: (v) =>
                    setState(() => _controller.setAfricaFilter(v)),
              ),
              SettingsDivider(isDark: isDark),
              SettingsTile(
                title: context.l10n.settingsContinentsNorthAmerica,
                icon: Icons.location_city_rounded,
                isDark: isDark,
                isSwitch: true,
                switchValue: _controller.northAmericaEnabled,
                onSwitchChanged: (v) =>
                    setState(() => _controller.setNorthAmericaFilter(v)),
              ),
              SettingsDivider(isDark: isDark),
              SettingsTile(
                title: context.l10n.settingsContinentsSouthAmerica,
                icon: Icons.forest_rounded,
                isDark: isDark,
                isSwitch: true,
                switchValue: _controller.southAmericaEnabled,
                onSwitchChanged: (v) =>
                    setState(() => _controller.setSouthAmericaFilter(v)),
              ),
              SettingsDivider(isDark: isDark),
              SettingsTile(
                title: context.l10n.settingsContinentsOceania,
                icon: Icons.surfing_rounded,
                isDark: isDark,
                isSwitch: true,
                switchValue: _controller.oceaniaEnabled,
                onSwitchChanged: (v) =>
                    setState(() => _controller.setOceaniaFilter(v)),
              ),
              SettingsDivider(isDark: isDark),
              SettingsTile(
                title: context.l10n.settingsContinentsAntarctica,
                icon: Icons.ac_unit_rounded,
                isDark: isDark,
                isSwitch: true,
                switchValue: _controller.antarcticaEnabled,
                onSwitchChanged: (v) =>
                    setState(() => _controller.setAntarcticaFilter(v)),
              ),
              SettingsDivider(isDark: isDark),
              SettingsTile(
                title: context.l10n.settingsUnMembers,
                subtitle: context.l10n.settingsUnMembersDesc,
                icon: Icons.flag_circle_rounded,
                isDark: isDark,
                isSwitch: true,
                switchValue: _controller.includeNonUN,
                onSwitchChanged: (v) =>
                    setState(() => _controller.setIncludeNonUN(v)),
              ),
            ],
          ),
          const SizedBox(height: 25),

          // Destek ve Hakkında Bölümü
          SettingsSectionHeader(
            title: context.l10n.settingsSupportTitle,
          ),
          SettingsContainer(
            isDark: isDark,
            children: [
              SettingsTile(
                title: context.l10n.settingsRatePlayStore,
                icon: Icons.star_rate_rounded,
                isDark: isDark,
                onTap: _controller.launchPlayStore,
              ),
              SettingsDivider(isDark: isDark),
              SettingsTile(
                title: context.l10n.settingsReportBug,
                icon: Icons.bug_report_rounded,
                isDark: isDark,
                onTap: () => _controller.showFeedbackDialog(context),
              ),
              SettingsDivider(isDark: isDark),
              SettingsTile(
                title: context.l10n.settingsGeogameWebsite,
                icon: Icons.public_rounded,
                isDark: isDark,
                onTap: _controller.openWebsite,
              ),
              SettingsDivider(isDark: isDark),
              SettingsTile(
                title: context.l10n.settingsGeogameGithub,
                icon: Icons.code_rounded,
                isDark: isDark,
                onTap: _controller.openGitHub,
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Footer
          Center(
            child: Column(
              children: [
                Text(
                  _controller.appVersion.isNotEmpty
                      ? _controller.appVersion
                      : 'GeoGame',
                  style: TextStyle(
                    color: isDark ? Colors.grey[400] : Colors.grey[700],
                    fontSize: AppFont.sm,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  context.l10n.settingsCreator,
                  style: TextStyle(
                    color: isDark ? Colors.grey[600] : Colors.grey[500],
                    fontSize: AppFont.xs,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}
