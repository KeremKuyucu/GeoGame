import 'package:flutter/material.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/theme/app_theme.dart';

/// Lobideki oyun kartı. [heroLabel] verilirse büyük, öne çıkan kart çizilir.
class GameCard extends StatelessWidget {
  final GameMetadata metadata;
  final VoidCallback onTap;
  final String? heroLabel;

  const GameCard({
    super.key,
    required this.metadata,
    required this.onTap,
    this.heroLabel,
  });

  bool get _isHero => heroLabel != null;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final radius = BorderRadius.circular(_isHero ? AppRadius.xl : AppRadius.lg);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: metadata.color.withValues(alpha: _isHero ? 0.35 : 0.22),
            blurRadius: _isHero ? 20 : 12,
            offset: Offset(0, _isHero ? 10 : 5),
          ),
        ],
      ),
      child: Material(
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        color: metadata.color,
        child: Ink.image(
          image: AssetImage(metadata.img),
          fit: BoxFit.cover,
          child: InkWell(
            onTap: onTap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.86),
                  ],
                  stops: const [0.38, 1.0],
                ),
              ),
              child: _isHero ? _hero(l10n) : _compact(l10n),
            ),
          ),
        ),
      ),
    );
  }

  Widget _compact(AppLocalizations l10n) {
    return Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          metadata.title(l10n),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: AppFont.md,
            fontWeight: FontWeight.w800,
            height: 1.15,
          ),
        ),
      ),
    );
  }

  Widget _hero(AppLocalizations l10n) {
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  heroLabel!,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: AppFont.sm,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    metadata.title(l10n),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: AppFont.xxl,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  metadata.description(l10n),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: AppFont.sm,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.play_arrow_rounded,
              size: 34,
              color: metadata.color,
            ),
          ),
        ],
      ),
    );
  }
}
