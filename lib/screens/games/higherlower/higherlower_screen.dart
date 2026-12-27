import 'package:flutter/material.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/screens/games/higherlower/higherlower_controller.dart';
import 'package:geogame/theme/game_palette.dart';
import 'package:geogame/widgets/game_widgets.dart';
import 'package:geogame/widgets/question_widgets.dart';

class HigherLowerGame extends StatefulWidget {
  const HigherLowerGame({super.key});

  @override
  State<HigherLowerGame> createState() => _HigherLowerGameState();
}

class _HigherLowerGameState extends State<HigherLowerGame> {
  final HigherLowerController _controller = HigherLowerController();

  @visibleForTesting
  HigherLowerController get debugController => _controller;

  @override
  void initState() {
    super.initState();
    _controller.initializeGame().then((_) {
      if (mounted) setState(() {});
    });
  }

  void _answer(int index) {
    _controller.answer(index);
    setState(() {});
  }

  void _next() => setState(_controller.nextQuestion);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = GamePalette.of(
      GameType.higherlower,
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
    final question = _controller.question;

    return GameScaffold(
      type: GameType.higherlower,
      body: question == null
          ? const SizedBox.shrink()
          : Column(
              children: [
                Expanded(
                  child: QuestionArea(
                    questionKey: ObjectKey(question),
                    child: CompareQuestion(
                      question: question,
                      selected: _controller.selected,
                      palette: palette,
                      onSelected: _answer,
                    ),
                  ),
                ),
                QuestionFooter(
                  palette: palette,
                  hint: l10n.gameCommonBestStreak(_controller.bestStreak),
                  nextLabel: l10n.gameCommonNextQuestion,
                  onNext: _controller.selected == null ? null : _next,
                ),
              ],
            ),
    );
  }
}
