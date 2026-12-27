import 'package:flutter/material.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/game_log_service.dart';
import 'package:geogame/screens/profiles/profiles_controller.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/widgets/page_scaffold.dart';

/// Gezgin (oturum açmamış) profil görünümü
class ProfilesGuestView extends StatelessWidget {
  final ProfilesController controller;

  const ProfilesGuestView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final Color accent = AppColors.accent(isDark);

    return PageScaffold(
      icon: Icons.person_rounded,
      title: context.l10n.profileTitle,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24.0, 24.0, 24.0, 95.0),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Gezgin İkonu / Rozeti
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: isDark ? 0.2 : 0.1),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: accent.withValues(alpha: 0.35),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    Icons.explore_rounded,
                    size: 64,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  context.l10n.settingsGuest,
                  style: TextStyle(
                    fontFamily: AppFont.heading,
                    fontSize: AppFont.xl,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                    color: isDark ? Colors.white : AppColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.authWarningNoAccount,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppFont.sm,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 24),

                // Cihazda Biriken Yerel Puan Kartı
                FutureBuilder<int>(
                  future: GameLogService.getPendingScore(),
                  builder: (context, snapshot) {
                    final int pendingScore = snapshot.data ?? 0;
                    return Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.surfaceDark : Colors.white,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(
                          color: accent.withValues(alpha: isDark ? 0.35 : 0.45),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: accent.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.military_tech_rounded,
                              color: accent,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${formatNumber(context, pendingScore)} ${context.l10n.leaderboardScore}',
                                  style: TextStyle(
                                    fontSize: AppFont.lg,
                                    fontWeight: FontWeight.bold,
                                    color: accent,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  pendingScore > 0
                                      ? context.l10n.profileGuestScoreReady
                                      : context.l10n.profileGuestScoreInfo,
                                  style: TextStyle(
                                    fontSize: AppFont.xs,
                                    color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),

                // Giriş / Hesap Aç Butonu
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.login_rounded),
                    label: Text(
                      context.l10n.authLogin,
                      style: const TextStyle(fontSize: AppFont.md, fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      elevation: 3,
                    ),
                    onPressed: () => controller.navigateToAuth(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
