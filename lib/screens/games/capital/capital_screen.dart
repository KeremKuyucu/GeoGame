import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/widgets/game_widgets.dart';
import 'package:geogame/widgets/question_widgets.dart';

import 'package:geogame/screens/games/capital/capital_controller.dart';

class CapitalGame extends StatefulWidget {
  const CapitalGame({super.key});

  @override
  State<CapitalGame> createState() => _CapitalGameState();
}

class _CapitalGameState extends State<CapitalGame>
    with SingleTickerProviderStateMixin {
  final CapitalGameController _controller = CapitalGameController();

  late AnimationController _animController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnimation =
        CurvedAnimation(parent: _animController, curve: Curves.easeIn);

    _initializeGame();
  }

  @override
  void dispose() {
    _controller.dispose();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _initializeGame() async {
    await _controller.initializeGame();
    if (!mounted) return;
    setState(() {});
    _animController.forward(from: 0.0);
  }

  Future<void> _checkAnswer(int index, {Country? selected}) async {
    final isCorrect = await _controller.checkAnswer(index, selected: selected);
    if (!mounted) return;
    setState(() {
      if (isCorrect) {
        _animController.forward(from: 0.0);
      }
    });
  }

  Future<void> _handlePass() async {
    final passCountry = await _controller.handlePass();
    if (!mounted) return;
    _controller.showPassDialog(context, passCountry);
    setState(() {
      _animController.forward(from: 0.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = _controller.palette;

    return GameScaffold(
      type: GameType.capital,
      body: QuizBody(
        palette: palette,
        isButtonMode: _controller.isButtonMode,
        textController: _controller.textController,
        prefixIcon: Icons.search,
        showFlagInOptions: true,
        onAnswer: _checkAnswer,
        onPass: _handlePass,
        question: FadeTransition(
          opacity: _fadeAnimation,
          child: CapitalQuestion(
            capital: _controller.targetCapital,
            palette: palette,
          ),
        ),
      ),
    );
  }
}
