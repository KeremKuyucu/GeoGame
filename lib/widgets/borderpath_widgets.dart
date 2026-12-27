import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/widgets/flag_loader.dart';
import 'package:geogame/screens/games/borderpath/borderpath_controller.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/theme/game_palette.dart';

/// Gidilen yol oyunun renginde, hedef mavidir. Yeşil ve kırmızı bu oyunda
/// kullanılmaz; doğru ve yanlış cevap sanılır.
abstract final class _PathColors {
  /// Üzerine beyaz yazı gelen hedef düğmesi.
  static const Color targetFill = Color(0xFF1565C0);

  static Color target(bool isDark) =>
      isDark ? const Color(0xFF64B5F6) : targetFill;
}

/// Başlangıç, hedef, hamle sayısı ve gidilen yol
class BorderPathHeader extends StatelessWidget {
  final BorderPathGameController controller;
  final VoidCallback onUndo;

  const BorderPathHeader({
    super.key,
    required this.controller,
    required this.onUndo,
  });

  @override
  Widget build(BuildContext context) {
    final palette = controller.palette;
    final l10n = context.l10n;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: palette.cardBorder),
        boxShadow: palette.shadow,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _Endpoint(
                  label: l10n.gameBorderpathLabelStart,
                  country: controller.startCountry!,
                  color: palette.accent,
                  palette: palette,
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: palette.textMuted),
              const SizedBox(width: 12),
              Expanded(
                child: _Endpoint(
                  label: l10n.gameBorderpathLabelTarget,
                  country: controller.targetCountry!,
                  color: _PathColors.target(palette.isDark),
                  palette: palette,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${l10n.gameBorderpathLabelMoves}: ${controller.movesCount}'
                  '   ${l10n.gameBorderpathLabelOptimal}: '
                  '${controller.optimalPathLength}',
                  style: TextStyle(
                    fontSize: AppFont.sm,
                    fontWeight: FontWeight.w600,
                    color: palette.textMuted,
                  ),
                ),
              ),
              IconButton(
                onPressed: controller.canUndo ? onUndo : null,
                tooltip: l10n.gameBorderpathUndoMove,
                color: palette.accent,
                icon: const Icon(Icons.undo_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Endpoint extends StatelessWidget {
  final String label;
  final Country country;
  final Color color;
  final GamePalette palette;

  const _Endpoint({
    required this.label,
    required this.country,
    required this.color,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        FlagWidget(iso2: country.iso2, flagUrl: country.flagUrl, size: 34),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: AppFont.xs,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
              Text(
                country.getLocalizedName(Localization.currentLanguage),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppFont.md,
                  fontWeight: FontWeight.w800,
                  color: palette.text,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Harita alanı; altında gidilen yol şeridi durur
class BorderPathMapArea extends StatelessWidget {
  final BorderPathGameController controller;

  const BorderPathMapArea({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final palette = controller.palette;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.card.withValues(alpha: palette.isDark ? 0.6 : 0.7),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Column(
        children: [
          Expanded(child: _buildMap(context, palette)),
          BorderPathTrail(controller: controller),
        ],
      ),
    );
  }

  Widget _buildMap(BuildContext context, GamePalette palette) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: controller.isLoadingMaps
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    color: controller.isDark
                        ? Colors.white
                        : controller.palette.accent,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    context.l10n.gameBorderpathLoadingMap,
                    style: TextStyle(
                        color: controller.palette.text.withValues(alpha: 0.7)),
                  ),
                ],
              ),
            )
          : InteractiveViewer(
              panEnabled: true,
              boundaryMargin: const EdgeInsets.all(20),
              minScale: 0.5,
              maxScale: 5.0,
              child: RepaintBoundary(
                child: CustomPaint(
                  isComplex: true,
                  willChange: false,
                  painter: PathMapPainter(
                    paths: controller.countryPaths,
                    currentPath: controller.currentPath,
                    availableNeighbors: controller.availableNeighbors,
                    targetCountry: controller.targetCountry!,
                    isDark: controller.isDark,
                    pathColor: palette.accent,
                  ),
                  child: Container(),
                ),
              ),
            ),
    );
  }
}

/// Gidilen yolun yatay kayan şeridi. Son adım hep görünür kalır.
class BorderPathTrail extends StatelessWidget {
  final BorderPathGameController controller;

  const BorderPathTrail({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final palette = controller.palette;
    final path = controller.currentPath;

    return Semantics(
      label: context.l10n.gameBorderpathCurrentPath,
      child: SizedBox(
        height: 48,
        width: double.infinity,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          reverse: true,
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Row(
            children: [
              for (final (index, country) in path.indexed) ...[
                if (index > 0)
                  Icon(Icons.chevron_right_rounded, color: palette.textMuted),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: palette.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Text(
                    country.getLocalizedName(Localization.currentLanguage),
                    style: TextStyle(
                      color: palette.text,
                      fontSize: AppFont.sm,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Komşular bölümü
class BorderPathNeighborsSection extends StatelessWidget {
  final BorderPathGameController controller;
  final Function(Country) onCountrySelected;

  const BorderPathNeighborsSection({
    super.key,
    required this.controller,
    required this.onCountrySelected,
  });

  @override
  Widget build(BuildContext context) {
    if (!controller.isButtonMode) return _buildKeyboardModeUI(context);

    final palette = controller.palette;
    final neighbors = controller.availableNeighbors;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: palette.cardBorder),
        boxShadow: palette.shadow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${context.l10n.gameBorderpathNeighborsLabel} (${neighbors.length})',
            style: TextStyle(
              fontSize: AppFont.md,
              fontWeight: FontWeight.w800,
              color: palette.text,
            ),
          ),
          const SizedBox(height: 10),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 14),
              child: neighbors.isEmpty
                  ? Text(
                      context.l10n.gameBorderpathNoNeighborsLeft,
                      style: TextStyle(
                        color: palette.isDark
                            ? AppColors.dangerBright
                            : AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final country in neighbors)
                          _NeighborButton(
                            country: country,
                            isTarget:
                                country.iso3 == controller.targetCountry!.iso3,
                            palette: palette,
                            onPressed: () => onCountrySelected(country),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeyboardModeUI(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return Autocomplete<Country>(
          // Alan ekranın altında; liste yukarı açılmalı.
          optionsViewOpenDirection: OptionsViewOpenDirection.up,
          displayStringForOption: (Country option) =>
              option.getLocalizedName(Localization.currentLanguage),
          optionsBuilder: (TextEditingValue textEditingValue) {
            if (textEditingValue.text.isEmpty) {
              return const Iterable<Country>.empty();
            }
            return controller.availableNeighbors.where((country) =>
                country.matchesSearch(
                    textEditingValue.text, Localization.currentLanguage));
          },
          onSelected: (Country selected) {
            controller.textController.text =
                selected.getLocalizedName(Localization.currentLanguage);
            FocusScope.of(context).unfocus();
            onCountrySelected(selected);
          },
          fieldViewBuilder:
              (context, fieldController, focusNode, onFieldSubmitted) {
            if (controller.textController.text.isEmpty &&
                fieldController.text.isNotEmpty) {
              WidgetsBinding.instance
                  .addPostFrameCallback((_) => fieldController.clear());
            }
            return Container(
              decoration: BoxDecoration(
                color: controller.palette.card,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                boxShadow: const [
                  BoxShadow(
                      color: Colors.black12,
                      blurRadius: 10,
                      offset: Offset(0, 4))
                ],
              ),
              child: TextField(
                controller: fieldController,
                focusNode: focusNode,
                // Boş kalırsa ekran yeniden çizilince yazılanlar silinir.
                onChanged: (text) => controller.textController.text = text,
                style: TextStyle(
                    color: controller.palette.text,
                    fontSize: AppFont.lg,
                    fontWeight: FontWeight.w500),
                cursorColor: controller.palette.accent,
                decoration: InputDecoration(
                  hintText: context.l10n.gameCommonInputHint,
                  hintStyle: TextStyle(
                      color: controller.isDark
                          ? Colors.grey
                          : Colors.grey.shade400),
                  prefixIcon:
                      Icon(Icons.search, color: controller.palette.accent),
                  filled: true,
                  fillColor: Colors.transparent,
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
              ),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            return Align(
              alignment: Alignment.bottomLeft,
              child: Material(
                elevation: 8.0,
                color: controller.palette.card,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: Container(
                  width: constraints.maxWidth,
                  constraints: const BoxConstraints(maxHeight: 250),
                  child: ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: options.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      color: Colors.grey.withValues(alpha: 0.1),
                    ),
                    itemBuilder: (context, index) {
                      final Country option = options.elementAt(index);
                      final bool isTarget =
                          option.iso3 == controller.targetCountry!.iso3;
                      return ListTile(
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                  blurRadius: 2,
                                  color: Colors.black.withValues(alpha: 0.1))
                            ],
                          ),
                          child: FlagWidget(
                              iso2: option.iso2,
                              flagUrl: option.flagUrl,
                              size: 40),
                        ),
                        title: Text(
                          option.getLocalizedName(Localization.currentLanguage),
                          style: TextStyle(
                            color: isTarget
                                ? _PathColors.target(controller.isDark)
                                : controller.palette.text,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        trailing: isTarget
                            ? Icon(Icons.flag,
                                color: _PathColors.target(controller.isDark),
                                size: 20)
                            : null,
                        onTap: () => onSelected(option),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _NeighborButton extends StatelessWidget {
  final Country country;
  final bool isTarget;
  final GamePalette palette;
  final VoidCallback onPressed;

  const _NeighborButton({
    required this.country,
    required this.isTarget,
    required this.palette,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: isTarget
            ? _PathColors.targetFill
            : palette.text.withValues(alpha: palette.isDark ? 0.08 : 0.03),
        foregroundColor: isTarget ? Colors.white : palette.text,
        side: isTarget
            ? null
            : BorderSide(color: palette.text.withValues(alpha: 0.22)),
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.fromLTRB(10, 0, 16, 0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      icon: FlagWidget(iso2: country.iso2, flagUrl: country.flagUrl, size: 24),
      label: Text(
        country.getLocalizedName(Localization.currentLanguage),
        style: const TextStyle(
          fontSize: AppFont.sm,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Harita çizen painter
class PathMapPainter extends CustomPainter {
  final Map<String, Path> paths;
  final List<Country> currentPath;
  final List<Country> availableNeighbors;
  final Country targetCountry;
  final bool isDark;
  final Color pathColor;

  PathMapPainter({
    required this.paths,
    required this.currentPath,
    required this.availableNeighbors,
    required this.targetCountry,
    required this.isDark,
    required this.pathColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (paths.isEmpty) return;

    // Sadece gösterilmesi gereken ülkelerin listesi
    final relevantIsos = {
      ...currentPath.map((c) => c.iso3),
      ...availableNeighbors.map((c) => c.iso3),
      targetCountry.iso3,
    };

    Rect? combinedBounds;
    for (final entry in paths.entries) {
      if (!relevantIsos.contains(entry.key)) continue;

      final bounds = entry.value.getBounds();
      if (bounds.isEmpty) continue;
      combinedBounds = combinedBounds == null
          ? bounds
          : combinedBounds.expandToInclude(bounds);
    }

    if (combinedBounds == null || combinedBounds.isEmpty) return;

    final double scaleX = size.width / combinedBounds.width;
    final double scaleY = size.height / combinedBounds.height;
    final double scale = (scaleX < scaleY ? scaleX : scaleY) * 0.9;

    final double offsetX = (size.width - (combinedBounds.width * scale)) / 2;
    final double offsetY = (size.height - (combinedBounds.height * scale)) / 2;

    final Matrix4 matrix = Matrix4.identity();
    matrix.translateByDouble(offsetX, offsetY, 0.0, 1.0);
    matrix.scaleByDouble(scale, scale, 1.0, 1.0);
    matrix.translateByDouble(
        -combinedBounds.left, -combinedBounds.top, 0.0, 1.0);

    for (final entry in paths.entries) {
      if (!relevantIsos.contains(entry.key)) continue;

      final iso3 = entry.key;
      final path = entry.value;
      final transformedPath = path.transform(matrix.storage);

      Color fillColor;
      Color strokeColor;

      if (currentPath.isNotEmpty && iso3 == currentPath.first.iso3) {
        // Yolun çıkış noktası: aynı renk, daha dolu.
        fillColor = pathColor.withValues(alpha: 0.9);
        strokeColor = pathColor;
      } else if (iso3 == targetCountry.iso3) {
        strokeColor = _PathColors.target(isDark);
        fillColor = strokeColor.withValues(alpha: 0.75);
      } else if (currentPath.any((c) => c.iso3 == iso3)) {
        fillColor = pathColor.withValues(alpha: 0.45);
        strokeColor = pathColor;
      } else {
        // Komşular (ama henüz seçilmemiş)
        fillColor = isDark ? Colors.grey.shade700 : Colors.grey.shade300;
        strokeColor = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
      }

      final fillPaint = Paint()
        ..color = fillColor
        ..style = PaintingStyle.fill;

      final strokePaint = Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeJoin = StrokeJoin.round;

      canvas.drawPath(transformedPath, fillPaint);
      canvas.drawPath(transformedPath, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant PathMapPainter oldDelegate) {
    return oldDelegate.paths != paths ||
        oldDelegate.currentPath != currentPath ||
        oldDelegate.availableNeighbors != availableNeighbors ||
        oldDelegate.targetCountry != targetCountry;
  }
}

/// Hedefe ulaşınca açılan tebrik penceresi. Renkleri oyunun paletinden gelir.
class BorderPathVictoryDialog extends StatelessWidget {
  final int score;
  final String performance;
  final int movesCount;
  final int optimalPathLength;
  final VoidCallback onMainMenu;
  final VoidCallback onNewGame;

  const BorderPathVictoryDialog({
    super.key,
    required this.score,
    required this.performance,
    required this.movesCount,
    required this.optimalPathLength,
    required this.onMainMenu,
    required this.onNewGame,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = GamePalette.of(
      GameType.borderpath,
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
    );

    // Geri tuşu yalnızca pencereyi kapatırsa bitmiş haritada kalınır.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onMainMenu();
      },
      child: Dialog(
        backgroundColor: palette.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.emoji_events_rounded,
                    color: AppColors.gold,
                    size: 52,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  l10n.gameCommonCongratulations,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppFont.heading,
                    fontSize: AppFont.xxl,
                    fontWeight: FontWeight.w900,
                    color: palette.text,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.gameBorderpathVictoryMsg,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: AppFont.md,
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    color: palette.accent
                        .withValues(alpha: palette.isDark ? 0.12 : 0.06),
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                  ),
                  child: Column(
                    children: [
                      _stat(
                        palette,
                        Icons.directions_walk_rounded,
                        l10n.gameBorderpathStatMoves,
                        '$movesCount',
                      ),
                      Divider(height: 1, color: palette.cardBorder),
                      _stat(
                        palette,
                        Icons.map_rounded,
                        l10n.gameBorderpathStatOptimal,
                        '$optimalPathLength',
                      ),
                      Divider(height: 1, color: palette.cardBorder),
                      _stat(
                        palette,
                        Icons.star_rounded,
                        l10n.gameCommonScore,
                        '$score',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  performance,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: AppFont.md,
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          side: BorderSide(
                            color: palette.text.withValues(alpha: 0.22),
                          ),
                          shape: buttonShape,
                          foregroundColor: palette.text,
                        ),
                        onPressed: onMainMenu,
                        child: Text(
                          l10n.gameCommonMainMenu,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 50),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          backgroundColor: palette.base,
                          foregroundColor: Colors.white,
                          shape: buttonShape,
                        ),
                        onPressed: onNewGame,
                        child: Text(
                          l10n.gameCommonNewGame,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stat(
      GamePalette palette, IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: palette.accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: palette.textMuted,
                fontSize: AppFont.sm,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: palette.text,
              fontWeight: FontWeight.w800,
              fontSize: AppFont.lg,
            ),
          ),
        ],
      ),
    );
  }
}
