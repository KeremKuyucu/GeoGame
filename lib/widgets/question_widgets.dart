import 'package:flutter/material.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/game_button.dart';
import 'package:geogame/models/game/quiz_question.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/theme/game_palette.dart';
import 'package:geogame/widgets/coat_of_arms_loader.dart';
import 'package:geogame/widgets/flag_loader.dart';

// Soruların görünümü. Hem kendi modlarında hem günlük yarışta kullanılır.

BoxDecoration _cardDecoration(GamePalette palette) => BoxDecoration(
      color: palette.card,
      borderRadius: BorderRadius.circular(AppRadius.xl),
      border: Border.all(color: palette.cardBorder),
      boxShadow: palette.shadow,
    );

class FlagQuestion extends StatelessWidget {
  final Country country;
  final GamePalette palette;
  final double height;

  const FlagQuestion({
    super.key,
    required this.country,
    required this.palette,
    this.height = 230,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: FlagLoader.checkFlagAsset(country.iso2),
      // Liste bellekteyse ilk karede bile bekleme göstergesi çıkmaz.
      initialData: FlagLoader.hasCachedManifest
          ? FlagLoader.isFlagCachedSync(country.iso2)
          : null,
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return SizedBox(
            height: height,
            child: const Center(child: CircularProgressIndicator()),
          );
        }
        // FittedBox sayesinde köşe ve gölge, farklı oranlardaki
        // (Nepal, İsviçre) bayrakların kendi kenarına oturur.
        return SizedBox(
          width: double.infinity,
          height: height,
          child: FittedBox(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.md),
                boxShadow: palette.shadow,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: FlagLoader.buildNaturalFlagImage(
                  existsLocally: snapshot.data!,
                  iso2: country.iso2,
                  url: country.flagUrl,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class CapitalQuestion extends StatelessWidget {
  final String capital;
  final GamePalette palette;

  const CapitalQuestion({
    super.key,
    required this.capital,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
      decoration: _cardDecoration(palette),
      child: Column(
        children: [
          Icon(Icons.location_city_rounded, size: 44, color: palette.accent),
          const SizedBox(height: 16),
          Text(
            context.l10n.gameCapitalContent,
            style: TextStyle(
              fontSize: AppFont.sm,
              fontWeight: FontWeight.w500,
              color: palette.textMuted,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            capital,
            style: TextStyle(
              fontFamily: AppFont.heading,
              fontSize: AppFont.display,
              fontWeight: FontWeight.w900,
              color: palette.text,
              height: 1.1,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class CoatOfArmsQuestion extends StatelessWidget {
  final Country country;
  final GamePalette palette;
  final double height;

  const CoatOfArmsQuestion({
    super.key,
    required this.country,
    required this.palette,
    this.height = 250,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(palette),
      child: CoatOfArmsLoader.buildCoatOfArmsImage(
        iso2: country.iso2,
        url: country.coatOfArmsUrl,
        height: height,
      ),
    );
  }
}

/// Komşuları sorulan ülke: bayrağı, adı ve soru cümlesi.
class NeighborQuestion extends StatelessWidget {
  final Country country;
  final GamePalette palette;

  const NeighborQuestion({
    super.key,
    required this.country,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      decoration: _cardDecoration(palette),
      child: Column(
        children: [
          FlagWidget(
            iso2: country.iso2,
            flagUrl: country.flagUrl,
            size: 76,
          ),
          const SizedBox(height: 14),
          Text(
            country.getLocalizedName(SettingsController.language),
            style: TextStyle(
              fontFamily: AppFont.heading,
              fontSize: AppFont.xxl,
              fontWeight: FontWeight.w900,
              color: palette.text,
              height: 1.15,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.gameNotneighborAsk,
            style: TextStyle(
              fontSize: AppFont.md,
              fontWeight: FontWeight.w500,
              color: palette.textMuted,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// "Büyük mü Küçük mü?" sorusu: ölçüt ve alt alta iki ülke.
/// [selected] doluysa cevap verilmiştir ve değerler görünür.
class CompareQuestion extends StatelessWidget {
  final QuizQuestion question;
  final int? selected;
  final GamePalette palette;
  final ValueChanged<int> onSelected;

  const CompareQuestion({
    super.key,
    required this.question,
    required this.selected,
    required this.palette,
    required this.onSelected,
  });

  IconData get _metricIcon => switch (question.metric!) {
        CompareMetric.population => Icons.groups_rounded,
        CompareMetric.area => Icons.square_foot_rounded,
        CompareMetric.neighbors => Icons.hub_rounded,
        CompareMetric.density => Icons.apartment_rounded,
        CompareMetric.north => Icons.north_rounded,
      };

  String _ask(AppLocalizations l10n) => switch (question.metric!) {
        CompareMetric.population => l10n.gameHigherlowerAskPopulation,
        CompareMetric.area => l10n.gameHigherlowerAskArea,
        CompareMetric.neighbors => l10n.gameHigherlowerAskNeighbors,
        CompareMetric.density => l10n.gameHigherlowerAskDensity,
        CompareMetric.north => l10n.gameHigherlowerAskNorth,
      };

  String _value(BuildContext context, Country country) {
    final l10n = context.l10n;
    final value = question.metric!.valueOf(country);
    String number(num n) => formatNumber(context, n);
    return switch (question.metric!) {
      CompareMetric.population => number(value),
      CompareMetric.area => '${number(value)} km²',
      CompareMetric.neighbors =>
        l10n.gameHigherlowerValueNeighbors(value.toInt()),
      // Seyrek yerlerde tam sayıya yuvarlamak iki değeri aynı gösterirdi.
      CompareMetric.density => l10n.gameHigherlowerValueDensity(number(
          value >= 10
              ? value.round()
              : double.parse(value.toStringAsFixed(value >= 1 ? 1 : 2)))),
      CompareMetric.north => value >= 0
          ? l10n.gameHigherlowerValueNorth(number(value.round()))
          : l10n.gameHigherlowerValueSouth(number(-value.round())),
    };
  }

  AnswerState _stateOf(int index) {
    if (selected == null) return AnswerState.idle;
    if (index == question.correctIndex) return AnswerState.correct;
    return index == selected ? AnswerState.wrong : AnswerState.idle;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return Column(
      children: [
        Icon(_metricIcon, size: 40, color: palette.accent),
        const SizedBox(height: 6),
        Text(
          _ask(l10n),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppFont.heading,
            fontSize: AppFont.xl,
            fontWeight: FontWeight.w900,
            height: 1.2,
            color: palette.text,
          ),
        ),
        const SizedBox(height: 18),
        for (final (index, country) in question.options.indexed) ...[
          if (index > 0) const SizedBox(height: 12),
          CompareCard(
            country: country,
            value: selected == null ? null : _value(context, country),
            state: _stateOf(index),
            palette: palette,
            onPressed: selected == null ? () => onSelected(index) : null,
          ),
        ],
      ],
    );
  }
}

/// Karşılaştırılan ülke. [value] null iken değer yerine soru işareti durur;
/// böylece cevapla birlikte kart boyu değişmez.
class CompareCard extends StatelessWidget {
  final Country country;
  final String? value;
  final AnswerState state;
  final GamePalette palette;
  final VoidCallback? onPressed;

  const CompareCard({
    super.key,
    required this.country,
    required this.value,
    required this.state,
    required this.palette,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final (Color background, Color foreground, Color border, IconData? icon) =
        switch (state) {
      AnswerState.idle => (
          palette.card,
          palette.text,
          palette.cardBorder,
          null
        ),
      AnswerState.correct => (
          AppColors.success,
          Colors.white,
          AppColors.success,
          Icons.check_circle_rounded
        ),
      AnswerState.wrong => (
          AppColors.danger,
          Colors.white,
          AppColors.danger,
          Icons.cancel_rounded
        ),
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      constraints: const BoxConstraints(minHeight: 96),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: border, width: 1.5),
        boxShadow: state == AnswerState.idle ? palette.shadow : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                FlagWidget(
                  iso2: country.iso2,
                  flagUrl: country.flagUrl,
                  size: 56,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        country.getLocalizedName(SettingsController.language),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: foreground,
                          fontSize: AppFont.lg,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 4),
                      // Uzun sayı alt satıra inmek yerine küçülür.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          value ?? '?',
                          style: TextStyle(
                            color: state == AnswerState.idle
                                ? palette.textMuted
                                : foreground,
                            fontSize: AppFont.md,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 26,
                  child: icon == null
                      ? null
                      : Icon(icon, size: 26, color: foreground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sorunun altındaki sabit yükseklikli alan: cevaptan önce [hint], cevaptan
/// sonra ilerleme düğmesi. Düğme çıkınca şıklar yerinden oynamaz.
class QuestionFooter extends StatelessWidget {
  final GamePalette palette;
  final String? hint;
  final String nextLabel;
  final VoidCallback? onNext;

  const QuestionFooter({
    super.key,
    required this.palette,
    required this.nextLabel,
    required this.onNext,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 600),
      child: Padding(
        // Alttaki reklamla düğme arasında boşluk kalsın.
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: SizedBox(
          width: double.infinity,
          height: 54,
          child: onNext == null
              ? Center(
                  child: hint == null
                      ? null
                      : Text(
                          hint!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: palette.textMuted,
                            fontSize: AppFont.sm,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                )
              : FilledButton(
                  onPressed: onNext,
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.base,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                    ),
                    textStyle:
                        Theme.of(context).textTheme.labelLarge!.copyWith(
                              fontSize: AppFont.md,
                              fontWeight: FontWeight.w800,
                            ),
                  ),
                  child: Text(nextLabel),
                ),
        ),
      ),
    );
  }
}
