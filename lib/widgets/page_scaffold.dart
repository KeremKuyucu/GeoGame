import 'package:flutter/material.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/theme/app_theme.dart';

/// Lobi, sıralama, profil ve ayarlar sayfalarının ortak iskeleti:
/// aynı başlık, aynı zemin.
class PageScaffold extends StatelessWidget {
  final IconData icon;
  final String title;
  final VoidCallback? onRefresh;
  final Widget body;

  const PageScaffold({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final List<Color> background = AppColors.page(isDark);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(icon, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                title,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppFont.heading,
                  fontWeight: FontWeight.w900,
                  fontSize: AppFont.xl,
                  color: isDark ? Colors.white : AppColors.ink,
                ),
              ),
            ),
          ],
        ),
        // İçerik kayarken başlık okunur kalsın.
        flexibleSpace: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                background.first,
                background.first.withValues(alpha: 0),
              ],
              stops: const [0.85, 1.0],
            ),
          ),
          child: const SizedBox.expand(),
        ),
        actions: [
          if (onRefresh != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: IconButton(
                icon: const Icon(Icons.refresh_rounded, size: 22),
                tooltip: context.l10n.commonRefresh,
                onPressed: onRefresh,
              ),
            ),
        ],
      ),
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: background,
          ),
        ),
        child: SizedBox.expand(child: body),
      ),
    );
  }
}
