import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show NumberFormat;

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/guess_result.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/widgets/flag_loader.dart';
import 'package:geogame/screens/games/distance/distance_controller.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/theme/game_palette.dart';

/// Distance oyunu input dashboard'u
class DistanceInputDashboard extends StatelessWidget {
  final DistanceGameController controller;
  final ValueChanged<Country> onAnswerSubmit;
  final VoidCallback onClearGuesses;
  final VoidCallback onPass;

  const DistanceInputDashboard({
    super.key,
    required this.controller,
    required this.onAnswerSubmit,
    required this.onClearGuesses,
    required this.onPass,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      decoration: BoxDecoration(
        color: controller.palette.card,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        children: [
          // Autocomplete input
          Autocomplete<Country>(
            displayStringForOption: (Country option) =>
                option.getLocalizedName(Localization.currentLanguage),
            optionsBuilder: (TextEditingValue textEditingValue) {
              if (textEditingValue.text.isEmpty) {
                return const Iterable<Country>.empty();
              }
              return Country.all.where((country) => country.matchesSearch(
                  textEditingValue.text, Localization.currentLanguage));
            },
            onSelected: (Country selected) {
              controller.textController.text =
                  selected.getLocalizedName(Localization.currentLanguage);
              FocusScope.of(context).unfocus();
              onAnswerSubmit(selected);
            },
            fieldViewBuilder:
                (context, fieldController, focusNode, onFieldSubmitted) {
              if (controller.textController.text.isEmpty &&
                  fieldController.text.isNotEmpty) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  fieldController.clear();
                });
              }
              return Container(
                decoration: BoxDecoration(
                  color:
                      controller.isDark ? Colors.black26 : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: TextField(
                  controller: fieldController,
                  focusNode: focusNode,
                  // Boş kalırsa ekran yeniden çizilince yazılanlar silinir.
                  onChanged: (text) => controller.textController.text = text,
                  style: TextStyle(
                    color: controller.palette.text,
                    fontSize: AppFont.md,
                    fontWeight: FontWeight.w500,
                  ),
                  cursorColor: controller.palette.accent,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: context.l10n.gameCommonInputHint,
                    hintStyle: TextStyle(
                      color: controller.isDark
                          ? Colors.grey
                          : Colors.grey.shade600,
                    ),
                    prefixIcon:
                        Icon(Icons.search, color: controller.palette.accent),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                  ),
                ),
              );
            },
            optionsViewBuilder: (context, onSelected, options) {
              return Align(
                alignment: Alignment.topLeft,
                child: Material(
                  elevation: 8.0,
                  color: controller.palette.card,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Container(
                    width: MediaQuery.of(context).size.width - 72,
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
                        return ListTile(
                          leading: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  blurRadius: 2,
                                  color: Colors.black.withValues(alpha: 0.1),
                                ),
                              ],
                            ),
                            child: FlagWidget(
                              iso2: option.iso2,
                              flagUrl: option.flagUrl,
                              size: 40,
                            ),
                          ),
                          title: Text(
                            option
                                .getLocalizedName(Localization.currentLanguage),
                            style: TextStyle(
                              color: controller.palette.text,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          onTap: () => onSelected(option),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 6),
          Row(
            children: [
              // Uzun çeviride ve büyük yazıda kısalır, Pas dışarı taşmaz.
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed:
                        controller.guesses.isEmpty ? null : onClearGuesses,
                    icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                    label: Text(
                      context.l10n.gameCommonClearGuesses,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: controller.palette.textMuted,
                    ),
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onPass,
                icon: const Icon(Icons.skip_next_rounded, size: 20),
                label: Text(context.l10n.commonPass),
                style: TextButton.styleFrom(
                  foregroundColor: controller.palette.accent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Boş durum widget'ı
class DistanceEmptyState extends StatelessWidget {
  final GamePalette palette;

  const DistanceEmptyState({super.key, required this.palette});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          children: [
            Icon(
              Icons.explore_outlined,
              size: 96,
              color: palette.accent.withValues(alpha: 0.55),
            ),
            const SizedBox(height: 12),
            Text(
              context.l10n.gameCommonFirstGuess,
              style: TextStyle(
                color: palette.textMuted,
                fontSize: AppFont.lg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tahmin kartı
class DistanceGuessCard extends StatelessWidget {
  final GuessResultModel guess;
  final GamePalette palette;
  final bool isClosest;

  const DistanceGuessCard({
    super.key,
    required this.guess,
    required this.palette,
    this.isClosest = false,
  });

  /// Yakın yeşil, orta turuncu, uzak kırmızı.
  static Color colorFor(double km, bool isDark) {
    final double ratio = (km / 12000).clamp(0.0, 1.0);
    final near = isDark ? const Color(0xFF69F0AE) : const Color(0xFF2E7D32);
    final mid = isDark ? const Color(0xFFFFB74D) : const Color(0xFFB45309);
    final far = isDark ? const Color(0xFFFF8A80) : const Color(0xFFC62828);
    return ratio < 0.5
        ? Color.lerp(near, mid, ratio * 2)!
        : Color.lerp(mid, far, (ratio - 0.5) * 2)!;
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFor(guess.distanceKm, palette.isDark);
    final km = NumberFormat.decimalPattern(Localization.currentLanguage)
        .format(guess.distanceKm.round());

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: isClosest ? color : palette.cardBorder,
          width: isClosest ? 2 : 1,
        ),
        boxShadow: isClosest ? palette.shadow : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isClosest) ...[
                  Text(
                    context.l10n.gameDistanceClosest,
                    style: TextStyle(
                      fontSize: AppFont.xs,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  guess.countryName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: isClosest ? AppFont.xl : AppFont.md,
                    color: palette.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$km km',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: isClosest ? AppFont.lg : AppFont.md,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            children: [
              Container(
                width: isClosest ? 52 : 42,
                height: isClosest ? 52 : 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Transform.rotate(
                  angle: guess.bearing * (math.pi / 180),
                  child: Icon(
                    Icons.navigation_rounded,
                    size: isClosest ? 30 : 24,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                guess.directionText,
                style: TextStyle(
                  fontSize: AppFont.xs,
                  color: palette.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
