import 'package:flutter/material.dart';
import 'package:geogame/screens/main_scaffold/main_scaffold_controller.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/daily_challenge_service.dart';
import 'package:geogame/services/last_game_service.dart';
import 'package:geogame/widgets/game_intro_screen.dart';
import 'package:geogame/theme/app_theme.dart';

/// MainScreen için controller sınıfı
/// Tüm iş mantığı (business logic) burada tutulur
class MainScreenController {
  final BuildContext context;

  MainScreenController(this.context);

  /// Oyun başlatma işlemi
  /// Önce intro ekranını gösterir, ardından oyun sayfasına yönlendirir
  void startGame(GameMetadata metadata) {
    final available = SettingsController.filteredCountries;
    if (available.length < 4) {
      debugPrint(
          '⚠️ [MainScreenController] Yetersiz ülke sayısı (${available.length} < 4). Uyarı gösteriliyor.');
      showNoContinentWarning();
      return;
    }
    _openIntro(metadata);
  }

  /// Günlük yarış kıta ayarından etkilenmez. Bugünün yarışı başladıysa ya da
  /// bittiyse kurallar atlanır.
  void startDaily() {
    final metadata = GameMetadata.of(GameType.daily);
    if (DailyChallengeService.answersOf(DailyChallengeService.today)
        .isNotEmpty) {
      Navigator.pushNamed(context, metadata.route);
    } else {
      _openIntro(metadata);
    }
  }

  void _openIntro(GameMetadata metadata) {
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) {
          return GameIntroScreen(
            metadata: metadata,
            onStart: () {
              // Intro ekranını kapat ve oyun sayfasına git
              LastGameService.remember(metadata.type);
              Navigator.pop(context);
              Navigator.pushNamed(context, metadata.route);
            },
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.1),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              )),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 400),
      ),
    );
  }

  /// Kıta seçilmediğinde uyarı SnackBar'ı gösterir
  void showNoContinentWarning() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        backgroundColor: Colors.orange.shade800,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        content: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                context.l10n.settingsNoContinentsActive,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: context.l10n.settingsTitle.toUpperCase(),
          textColor: Colors.white,
          onPressed: () => navigateToSettings(),
        ),
      ),
    );
  }

  /// Ayarlar sayfasına yönlendirir
  void navigateToSettings() {
    MainScaffoldController.selectedIndex = 3;
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/home',
      (route) => false,
    );
  }
}
