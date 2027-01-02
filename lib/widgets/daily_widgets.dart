import 'package:flutter/material.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/daily_challenge_service.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/theme/game_palette.dart';
import 'package:geogame/widgets/game_widgets.dart';
import 'package:geogame/widgets/question_widgets.dart';

const Color _streakColor = Color(0xFFFF6D00);

/// Lobideki günlük yarış kartı; bugünün durumunu gösterir.
class DailyCard extends StatefulWidget {
  final VoidCallback onTap;

  const DailyCard({super.key, required this.onTap});

  @override
  State<DailyCard> createState() => _DailyCardState();
}

class _DailyCardState extends State<DailyCard> {
  /// Uygulama arka plandayken gün değişmiş ya da yarış başka cihazda oynanmış
  /// olabilir; öne gelince kart yenilenir.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () {
      setState(() {});
      DailyChallengeService.sync();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final metadata = GameMetadata.of(GameType.daily);
    final radius = BorderRadius.circular(AppRadius.lg);

    return ValueListenableBuilder<int>(
      valueListenable: DailyChallengeService.revision,
      builder: (context, _, __) {
        final l10n = context.l10n;
        final day = DailyChallengeService.today;
        final int total = DailyChallengeService.questionCount;
        final int answered = DailyChallengeService.answersOf(day).length;
        final bool finished = DailyChallengeService.isFinished(day);
        final int streak = DailyChallengeService.streakOn(day);

        final String status = finished
            ? l10n.gameDailyDone(
                DailyChallengeService.correctCountOf(day), total)
            : answered > 0
                ? l10n.gameDailyInProgress(answered, total)
                : l10n.gameDailyReady(total);

        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: [
              BoxShadow(
                color: metadata.color.withValues(alpha: 0.22),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Material(
            color: metadata.color,
            borderRadius: radius,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      child: Icon(
                        finished
                            ? Icons.event_available_rounded
                            : Icons.today_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            metadata.title(l10n),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontFamily: AppFont.heading,
                              fontSize: AppFont.lg,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            status,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: AppFont.sm,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (streak > 0) ...[
                      const SizedBox(width: 10),
                      _StreakBadge(streak: streak),
                    ],
                    const SizedBox(width: 6),
                    const Icon(Icons.chevron_right_rounded,
                        color: Colors.white),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _StreakBadge extends StatelessWidget {
  final int streak;

  const _StreakBadge({required this.streak});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.gameDailyDayStreak(streak),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.local_fire_department_rounded,
                size: 18, color: _streakColor),
            const SizedBox(width: 3),
            Text(
              formatNumber(context, streak),
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: AppFont.sm,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Yarışın üst çubuğu: kaçıncı soru olduğu ve önceki cevaplar.
class DailyProgress extends StatelessWidget {
  final int current;
  final int total;
  final List<bool> answers;
  final GamePalette palette;

  const DailyProgress({
    super.key,
    required this.current,
    required this.total,
    required this.answers,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 600),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 4),
        child: Column(
          children: [
            Text(
              context.l10n.gameDailyProgress(current + 1, total),
              style: TextStyle(
                color: palette.text,
                fontSize: AppFont.md,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < total; i++)
                  Expanded(
                    child: Container(
                      height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: i < answers.length
                            ? (answers[i]
                                ? AppColors.successOn(palette.isDark)
                                : AppColors.dangerOn(palette.isDark))
                            : i == current
                                ? palette.accent
                                : palette.accent.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Biten yarışın sonucu ve gün serisi.
class DailyResult extends StatelessWidget {
  final String day;
  final GamePalette palette;

  const DailyResult({super.key, required this.day, required this.palette});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final answers = DailyChallengeService.answersOf(day);
    final int correct = DailyChallengeService.correctCountOf(day);
    final int score = DailyChallengeService.scoreOf(day);

    return Column(
      children: [
        Expanded(
          child: QuestionArea(
            questionKey: const ValueKey('result'),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
              decoration: BoxDecoration(
                color: palette.card,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: palette.cardBorder),
                boxShadow: palette.shadow,
              ),
              child: Column(
                children: [
                  Text(
                    l10n.gameDailyCompleted,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppFont.heading,
                      fontSize: AppFont.xl,
                      fontWeight: FontWeight.w900,
                      height: 1.2,
                      color: palette.text,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '$correct/${answers.length}',
                    style: TextStyle(
                      fontFamily: AppFont.heading,
                      fontSize: 56,
                      fontWeight: FontWeight.w900,
                      height: 1.1,
                      color: palette.accent,
                    ),
                  ),
                  Text(
                    l10n.profileScoreDisplay(formatNumber(context, score)),
                    style: TextStyle(
                      fontSize: AppFont.md,
                      fontWeight: FontWeight.w700,
                      color: palette.textMuted,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final isCorrect in answers)
                        Icon(
                          isCorrect
                              ? Icons.check_circle_rounded
                              : Icons.cancel_rounded,
                          size: 24,
                          color: isCorrect
                              ? AppColors.successOn(palette.isDark)
                              : AppColors.dangerOn(palette.isDark),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Divider(height: 1, color: palette.cardBorder),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.local_fire_department_rounded,
                          size: 26, color: _streakColor),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          l10n.gameDailyDayStreak(
                              DailyChallengeService.streakOn(day)),
                          style: TextStyle(
                            fontSize: AppFont.lg,
                            fontWeight: FontWeight.w800,
                            color: palette.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.gameCommonBestStreak(DailyChallengeService.bestStreak),
                    style: TextStyle(
                      fontSize: AppFont.sm,
                      color: palette.textMuted,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    l10n.gameDailyComeBack,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppFont.sm,
                      color: palette.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        QuestionFooter(
          palette: palette,
          nextLabel: l10n.gameCommonMainMenu,
          onNext: () => GameScaffold.handleGameExit(context),
        ),
      ],
    );
  }
}
