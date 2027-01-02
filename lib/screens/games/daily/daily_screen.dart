import 'package:flutter/material.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/screens/games/daily/daily_controller.dart';
import 'package:geogame/services/daily_challenge_service.dart';
import 'package:geogame/services/daily_reminder_service.dart';
import 'package:geogame/theme/game_palette.dart';
import 'package:geogame/widgets/daily_widgets.dart';
import 'package:geogame/widgets/game_widgets.dart';
import 'package:geogame/widgets/question_widgets.dart';

class DailyGame extends StatefulWidget {
  /// Verilmezse bugünün yarışı açılır.
  final String? day;

  const DailyGame({super.key, this.day});

  @override
  State<DailyGame> createState() => _DailyGameState();
}

class _DailyGameState extends State<DailyGame> {
  late final DailyController _controller = DailyController(day: widget.day);
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _controller.initializeGame().then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    // Yarım bırakılan yarış başka cihazda kaldığı yerden sürsün.
    DailyChallengeService.sync();
    super.dispose();
  }

  void _answer(int option) {
    _controller.answer(option);
    setState(() {});
  }

  void _next() {
    setState(_controller.next);
    if (_controller.showResult) DailyReminderService.askOnce();
  }

  @override
  Widget build(BuildContext context) {
    final palette = GamePalette.of(
      GameType.daily,
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
    final bool showResult = _ready && _controller.showResult;

    return GameScaffold(
      type: GameType.daily,
      showBonus: false,
      header: !_ready || showResult
          ? const SizedBox.shrink()
          : DailyProgress(
              current: _controller.index,
              total: _controller.total,
              answers: _controller.answers,
              palette: palette,
            ),
      body: !_ready
          ? const SizedBox.shrink()
          : showResult
              ? DailyResult(day: _controller.day, palette: palette)
              : _buildQuestion(context, palette),
    );
  }

  Widget _buildQuestion(BuildContext context, GamePalette palette) {
    final l10n = context.l10n;
    final question = _controller.question;
    final bool isCompare = question.type == GameType.higherlower;

    return Column(
      children: [
        Expanded(
          child: QuestionArea(
            questionKey: ValueKey(_controller.index),
            child: switch (question.type) {
              GameType.higherlower => CompareQuestion(
                  question: question,
                  selected: _controller.selected,
                  palette: palette,
                  onSelected: _answer,
                ),
              GameType.notneighbor => NeighborQuestion(
                  country: question.subject,
                  palette: palette,
                ),
              GameType.capital => CapitalQuestion(
                  capital: question.subject.capital,
                  palette: palette,
                ),
              GameType.coatofarms => CoatOfArmsQuestion(
                  country: question.subject,
                  palette: palette,
                  height: 200,
                ),
              _ => FlagQuestion(
                  country: question.subject,
                  palette: palette,
                  height: 200,
                ),
            },
          ),
        ),
        if (!isCompare)
          OptionArea(
            bottom: 0,
            child: GameOptionGrid(
              buttons: _controller.buttons,
              palette: palette,
              onPressed: _controller.selected == null ? _answer : null,
            ),
          ),
        QuestionFooter(
          palette: palette,
          nextLabel: _controller.isLast
              ? l10n.gameDailySeeResult
              : l10n.gameCommonNextQuestion,
          onNext: _controller.selected == null ? null : _next,
        ),
      ],
    );
  }
}
