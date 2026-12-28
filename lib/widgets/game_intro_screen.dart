import 'package:flutter/material.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/theme/game_palette.dart';
import 'package:geogame/widgets/game_cover.dart';

/// Oyuna girmeden önce kuralları gösteren tanıtım ekranı.
class GameIntroScreen extends StatefulWidget {
  final GameMetadata metadata;
  final VoidCallback onStart;

  const GameIntroScreen({
    super.key,
    required this.metadata,
    required this.onStart,
  });

  @override
  State<GameIntroScreen> createState() => _GameIntroScreenState();
}

class _GameIntroScreenState extends State<GameIntroScreen> {
  static const double _maxContentWidth = 600;

  /// Mesafe hep yazarak, Haritada Bul ve şıklı modlar hep dokunarak oynanır.
  bool get _hasAnswerModes => widget.metadata.type.hasTypingMode;

  /// Günlük yarışın soruları ve puanı ayarlardan etkilenmez.
  bool get _isScoreReduced =>
      widget.metadata.type != GameType.daily && GameService.scorePercent < 100;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = GamePalette.of(
      widget.metadata.type,
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
    final steps = widget.metadata.rules
        .where((r) => r.kind == GameRuleKind.step)
        .toList();
    final notes = widget.metadata.rules
        .where((r) => r.kind != GameRuleKind.step)
        .toList();

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: palette.background,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _IntroHeader(metadata: widget.metadata),
                    ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxWidth: _maxContentWidth),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_hasAnswerModes) ...[
                              _buildModeSwitch(l10n, palette),
                              const SizedBox(height: 24),
                            ],
                            Text(
                              l10n.gameCommonHowToPlay,
                              style: TextStyle(
                                fontFamily: AppFont.heading,
                                fontSize: AppFont.lg,
                                fontWeight: FontWeight.w800,
                                color: palette.text,
                              ),
                            ),
                            const SizedBox(height: 14),
                            for (final (index, rule) in steps.indexed)
                              _RuleStep(
                                number: index + 1,
                                text: rule.text(l10n),
                                isLast: index == steps.length - 1,
                                palette: palette,
                              ),
                            const SizedBox(height: 18),
                            for (final rule in notes)
                              _NoteBox(
                                icon: rule.kind == GameRuleKind.score
                                    ? Icons.star_rounded
                                    : Icons.lightbulb_rounded,
                                iconColor: rule.kind == GameRuleKind.score
                                    ? AppColors.gold
                                    : palette.accent,
                                text: rule.text(l10n),
                                palette: palette,
                              ),
                            if (_isScoreReduced)
                              _NoteBox(
                                icon: Icons.info_rounded,
                                iconColor: palette.accent,
                                text: l10n.gameIntroScorePercent(
                                    GameService.scorePercent),
                                palette: palette,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _buildStartButton(l10n, palette),
          ],
        ),
      ),
    );
  }

  Widget _buildModeSwitch(AppLocalizations l10n, GamePalette palette) {
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<bool>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          backgroundColor: palette.card,
          foregroundColor: palette.textMuted,
          selectedBackgroundColor: palette.base,
          selectedForegroundColor: Colors.white,
          side: BorderSide(color: palette.cardBorder),
          minimumSize: const Size(0, 48),
          textStyle: Theme.of(context).textTheme.labelLarge!.copyWith(
                fontSize: AppFont.sm,
                fontWeight: FontWeight.w700,
              ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
        segments: [
          ButtonSegment(
            value: true,
            icon: const Icon(Icons.grid_view_rounded, size: 18),
            label: Text(l10n.gameCommonModeChoice),
          ),
          ButtonSegment(
            value: false,
            icon: const Icon(Icons.keyboard_rounded, size: 18),
            label: Text(l10n.gameCommonModeTyping),
          ),
        ],
        selected: {SettingsController.gameFilter.isButtonMode},
        onSelectionChanged: (selection) => setState(
          () => SettingsController().setButtonMode(selection.first),
        ),
      ),
    );
  }

  Widget _buildStartButton(AppLocalizations l10n, GamePalette palette) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxContentWidth),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: SizedBox(
            width: double.infinity,
            height: 58,
            child: FilledButton.icon(
              onPressed: widget.onStart,
              style: FilledButton.styleFrom(
                backgroundColor: palette.base,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
                textStyle: Theme.of(context).textTheme.labelLarge!.copyWith(
                      fontSize: AppFont.lg,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 28),
              label: Text(l10n.gameIntroStartGame),
            ),
          ),
        ),
      ),
    );
  }
}

/// Oyunun kapak görseli, adı ve tek cümlelik açıklaması.
class _IntroHeader extends StatelessWidget {
  final GameMetadata metadata;

  const _IntroHeader({required this.metadata});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final double height =
        (MediaQuery.sizeOf(context).height * 0.38).clamp(220.0, 380.0);

    return SizedBox(
      height: height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(AppRadius.xl)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            GameCover(metadata: metadata),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.30),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.82),
                  ],
                  stops: const [0.0, 0.35, 1.0],
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    metadata.title(l10n),
                    style: const TextStyle(
                      fontFamily: AppFont.heading,
                      fontSize: AppFont.display,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    metadata.description(l10n),
                    style: TextStyle(
                      fontSize: AppFont.md,
                      color: Colors.white.withValues(alpha: 0.92),
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: IconButton.filled(
                    onPressed: () => Navigator.pop(context),
                    tooltip: l10n.commonClose,
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withValues(alpha: 0.45),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Numaralı oynanış adımı; adımlar ince bir çizgiyle bağlanır.
class _RuleStep extends StatelessWidget {
  final int number;
  final String text;
  final bool isLast;
  final GamePalette palette;

  const _RuleStep({
    required this.number,
    required this.text,
    required this.isLast,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: palette.base,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$number',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: AppFont.sm,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    color: palette.accent.withValues(alpha: 0.25),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 4, bottom: isLast ? 0 : 18),
              child: Text(
                text,
                style: TextStyle(
                  fontSize: AppFont.md,
                  height: 1.4,
                  color: palette.text,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Puanlama, ipucu ve bilgi kutusu.
class _NoteBox extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String text;
  final GamePalette palette;

  const _NoteBox({
    required this.icon,
    required this.iconColor,
    required this.text,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: palette.cardBorder),
      ),
      child: Row(
        children: [
          Icon(icon, size: 26, color: iconColor),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: AppFont.sm,
                height: 1.4,
                color: palette.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
