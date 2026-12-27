import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/widgets/borderline_widgets.dart';
import 'package:geogame/widgets/game_widgets.dart';

import 'package:geogame/screens/games/borderline/borderline_controller.dart';

class BorderLineGame extends StatefulWidget {
  const BorderLineGame({super.key});

  @override
  State<BorderLineGame> createState() => _BorderLineGameState();
}

class _BorderLineGameState extends State<BorderLineGame>
    with SingleTickerProviderStateMixin {
  final BorderLineGameController _controller = BorderLineGameController();

  late AnimationController _animController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _scaleAnimation =
        CurvedAnimation(parent: _animController, curve: Curves.elasticOut);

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
    final bool isCorrect = await _controller.checkAnswer(index, selected: selected);
    if (!mounted) return;
    setState(() {
      if (isCorrect) {
        _animController.forward(from: 0.0);
      }
    });
  }

  Future<void> _handlePass() async {
    final String passCountry = await _controller.handlePass();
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
      type: GameType.borderline,
      body: QuizBody(
        palette: palette,
        isButtonMode: _controller.isButtonMode,
        textController: _controller.textController,
        prefixIcon: Icons.map,
        showFlagInOptions: true,
        onAnswer: _checkAnswer,
        onPass: _handlePass,
        question: ScaleTransition(
          scale: _scaleAnimation,
          child: BorderLineMapContainer(controller: _controller),
        ),
      ),
    );
  }
}
