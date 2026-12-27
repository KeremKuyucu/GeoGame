import 'package:flutter/material.dart';

import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/widgets/daily_widgets.dart';
import 'package:geogame/widgets/game_card.dart';
import 'package:geogame/screens/mainscreen/main_screen_controller.dart';
import 'package:geogame/screens/profiles/profiles_controller.dart';
import 'package:geogame/services/auth_service.dart';
import 'package:geogame/services/last_game_service.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/theme/app_theme.dart';

/// Lobi içeriği: üstte öne çıkan oyun, altında diğer modlar.
class MainScreenGames extends StatelessWidget {
  final MainScreenController controller;
  final double topPadding;
  final Widget? banner;

  const MainScreenGames({
    super.key,
    required this.controller,
    required this.topPadding,
    this.banner,
  });

  static const double _maxContentWidth = 1100;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: Listenable.merge([
        LastGameService.notifier,
        ProfilesController.statsRevision,
        AuthService.userNotifier,
      ]),
      builder: (context, _) {
        final lastPlayed = LastGameService.notifier.value;
        final featured = lastPlayed ?? LastGameService.modeOfTheDay();
        final others =
            gameMetadataList
                .where((m) => m.type != featured && m.type != GameType.daily)
                .toList();

        return LayoutBuilder(
          builder: (context, constraints) {
            final double width = constraints.maxWidth;
            final bool isWide = width > 700;
            final double side = width > _maxContentWidth + 40
                ? (width - _maxContentWidth) / 2
                : 20;

            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: SizedBox(height: topPadding)),
                if (banner != null) SliverToBoxAdapter(child: banner),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: side),
                  sliver: SliverToBoxAdapter(
                    child: SizedBox(
                      height: isWide ? 280 : 200,
                      child: GameCard(
                        metadata: GameMetadata.of(featured),
                        accuracy: ProfilesController.accuracyOf(featured),
                        heroLabel: lastPlayed != null
                            ? l10n.homeContinue
                            : l10n.homeModeOfTheDay,
                        onTap: () =>
                            controller.startGame(GameMetadata.of(featured)),
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side, 14, side, 0),
                  sliver: SliverToBoxAdapter(
                    child: DailyCard(onTap: controller.startDaily),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(side + 2, 24, side, 12),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      l10n.homeAllModes,
                      style: TextStyle(
                        fontFamily: AppFont.heading,
                        fontSize: AppFont.lg,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : AppColors.ink,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  // Alt boşluk yüzen gezinme çubuğu için.
                  padding: EdgeInsets.fromLTRB(side, 0, side, 110),
                  sliver: SliverGrid.builder(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: isWide ? 3 : 2,
                      crossAxisSpacing: 14,
                      mainAxisSpacing: 14,
                      mainAxisExtent: isWide ? 190 : 124,
                    ),
                    itemCount: others.length,
                    itemBuilder: (context, index) => GameCard(
                      metadata: others[index],
                      accuracy:
                          ProfilesController.accuracyOf(others[index].type),
                      onTap: () => controller.startGame(others[index]),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

/// Giriş yapmamış kullanıcılar için uyarı banner'ı
class LoginWarningBanner extends StatelessWidget {
  final VoidCallback onLoginPressed;

  const LoginWarningBanner({
    super.key,
    required this.onLoginPressed,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? Colors.black45 : Colors.white70,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: Colors.orange.shade300.withValues(alpha: 0.5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: Colors.orange,
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              context.l10n.authWarningNoAccount,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: AppFont.sm,
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
            ),
            onPressed: onLoginPressed,
            child: Text(
              context.l10n.authLogin,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
