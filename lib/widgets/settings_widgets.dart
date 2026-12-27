import 'package:flutter/material.dart';

import 'package:geogame/services/auth_service.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/theme/app_theme.dart';

/// Hesap bölümü - Guest UI
class SettingsGuestCard extends StatelessWidget {
  final SettingsController controller;
  final bool isDark;
  final VoidCallback onAuthComplete;

  const SettingsGuestCard({
    super.key,
    required this.controller,
    required this.isDark,
    required this.onAuthComplete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.accent(isDark).withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.explore_rounded,
                size: 48, color: AppColors.accent(isDark)),
          ),
          const SizedBox(height: 16),
          Text(
            context.l10n.settingsGuest,
            style: TextStyle(
              fontSize: AppFont.lg,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.authLoginDescription,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: AppFont.sm,
                color: isDark ? Colors.grey[400] : Colors.grey[600]),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: () async {
                    await controller.navigateToAuth(context);
                    onAuthComplete();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md)),
                  ),
                  child: Text(
                    context.l10n.authLogin,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Hesap bölümü - Profile UI
class SettingsProfileCard extends StatelessWidget {
  final SettingsController controller;
  final bool isDark;
  final VoidCallback onSignOut;

  const SettingsProfileCard({
    super.key,
    required this.controller,
    required this.isDark,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    final Color accent = AppColors.accent(isDark);
    final Color muted = isDark ? Colors.grey.shade300 : Colors.grey.shade700;
    final bool hasAvatar = AuthService.user.avatarUrl.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Row(
        children: [
          CircleAvatar(
            radius: 35,
            backgroundImage: hasAvatar
                ? ResizeImage(
                    NetworkImage(AuthService.user.avatarUrl),
                    width: 140,
                    height: 140,
                  )
                : null,
            onBackgroundImageError: hasAvatar ? (_, __) {} : null,
            backgroundColor: isDark
                ? AppColors.ink
                : Colors.grey[200],
            child: !hasAvatar
                ? Text(
                    AuthService.user.name.isNotEmpty
                        ? AuthService.user.name.characters.first.toUpperCase()
                        : '?',
                    style: TextStyle(
                      fontSize: AppFont.xxl,
                      fontWeight: FontWeight.bold,
                      color: accent,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AuthService.user.name,
                  style: TextStyle(
                    fontSize: AppFont.lg,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: isDark ? 0.16 : 0.08),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.account_circle_outlined,
                          size: 14, color: accent),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          context.l10n.settingsGoogleAccount,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppFont.xs,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: muted.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: IconButton(
              onPressed: onSignOut,
              icon: Icon(Icons.logout_rounded, color: muted),
              tooltip: context.l10n.authLogout,
            ),
          ),
        ],
      ),
    );
  }
}

/// Ayar satırlarının ikonu. Hepsi aynı renktedir.
class SettingsIcon extends StatelessWidget {
  final IconData icon;
  final bool isDark;

  const SettingsIcon({super.key, required this.icon, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final Color accent = AppColors.accent(isDark);
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Icon(icon, color: accent, size: 20),
    );
  }
}

/// Ayar tile widget'ı
class SettingsTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final bool isDark;
  final bool isSwitch;
  final bool switchValue;
  final ValueChanged<bool>? onSwitchChanged;
  final VoidCallback? onTap;

  const SettingsTile({
    super.key,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.isDark,
    this.isSwitch = false,
    this.switchValue = false,
    this.onSwitchChanged,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: SettingsIcon(icon: icon, isDark: isDark),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: AppFont.md,
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              style: TextStyle(
                fontSize: AppFont.xs,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            )
          : null,
      trailing: isSwitch
          ? Switch.adaptive(
              value: switchValue,
              onChanged: onSwitchChanged,
              activeThumbColor: Colors.white,
              activeTrackColor: isDark ? AppColors.violet : AppColors.primary,
            )
          : const Icon(Icons.arrow_forward_ios_rounded,
              size: 16, color: Colors.grey),
    );
  }
}

/// Bölüm başlığı
class SettingsSectionHeader extends StatelessWidget {
  final String title;

  const SettingsSectionHeader({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(left: 18, bottom: 8, top: 4),
      child: Text(
        title,
        style: TextStyle(
          fontFamily: AppFont.heading,
          fontSize: AppFont.md,
          fontWeight: FontWeight.w800,
          color: isDark ? Colors.white : AppColors.ink,
        ),
      ),
    );
  }
}

/// Ayarlar container'ı
class SettingsContainer extends StatelessWidget {
  final bool isDark;
  final List<Widget> children;

  const SettingsContainer({
    super.key,
    required this.isDark,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      ),
    );
  }
}

/// Ayarlar divider'ı
class SettingsDivider extends StatelessWidget {
  final bool isDark;

  const SettingsDivider({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 0.8,
      indent: 56,
      color: isDark
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.black.withValues(alpha: 0.06),
    );
  }
}

/// Dil seçici widget'ı
class SettingsLanguageTile extends StatelessWidget {
  final SettingsController controller;
  final bool isDark;
  final VoidCallback onLanguageChanged;

  const SettingsLanguageTile({
    super.key,
    required this.controller,
    required this.isDark,
    required this.onLanguageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final String currentValue =
        Localization.normalizeCode(controller.currentLanguage);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: SettingsIcon(icon: Icons.language_rounded, isDark: isDark),
      title: Text(
        context.l10n.settingsLang,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: AppFont.md,
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 130),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.08),
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: Localization.supportedLanguages.contains(currentValue)
                  ? currentValue
                  : 'en',
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
              dropdownColor: isDark ? AppColors.surfaceDark : Colors.white,
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: isDark ? Colors.white : Colors.black87,
                    fontWeight: FontWeight.w500,
                  ),
              items: Localization.supportedLanguages
                  .map((String code) => DropdownMenuItem(
                        value: code,
                        child: Text(
                          Localization.getDisplayName(code),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ))
                  .toList(),
              onChanged: (String? newValue) async {
                if (newValue != null) {
                  await controller.changeLanguage(newValue, context);
                  onLanguageChanged();
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Tema seçici widget'ı
class SettingsThemeTile extends StatelessWidget {
  final SettingsController controller;
  final bool isDark;
  final VoidCallback onThemeChanged;

  const SettingsThemeTile({
    super.key,
    required this.controller,
    required this.isDark,
    required this.onThemeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final String currentTheme = controller.themeMode;

    IconData themeIcon;
    if (currentTheme == 'dark') {
      themeIcon = Icons.dark_mode_rounded;
    } else if (currentTheme == 'light') {
      themeIcon = Icons.light_mode_rounded;
    } else {
      themeIcon = Icons.brightness_auto_rounded;
    }

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: SettingsIcon(icon: themeIcon, isDark: isDark),
      title: Text(
        context.l10n.settingsTheme,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: AppFont.md,
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
      trailing: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 130),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.black.withValues(alpha: 0.08),
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: ['system', 'light', 'dark'].contains(currentTheme)
                  ? currentTheme
                  : 'system',
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
              dropdownColor: isDark ? AppColors.surfaceDark : Colors.white,
              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                    color: isDark ? Colors.white : Colors.black87,
                    fontWeight: FontWeight.w500,
                  ),
              items: [
                DropdownMenuItem(
                  value: 'system',
                  child: Text(
                    context.l10n.settingsThemeSystem,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                DropdownMenuItem(
                  value: 'light',
                  child: Text(
                    context.l10n.settingsThemeLight,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                DropdownMenuItem(
                  value: 'dark',
                  child: Text(
                    context.l10n.settingsThemeDark,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              onChanged: (String? newValue) async {
                if (newValue != null) {
                  await controller.setThemeMode(newValue);
                  onThemeChanged();
                }
              },
            ),
          ),
        ),
      ),
    );
  }
}
