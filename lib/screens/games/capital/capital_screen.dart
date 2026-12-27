import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/widgets/game_widgets.dart';

import 'package:geogame/screens/games/capital/capital_controller.dart';
import 'package:geogame/theme/app_theme.dart';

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
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
            decoration: BoxDecoration(
              color: palette.card,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              border: Border.all(color: palette.cardBorder),
              boxShadow: palette.shadow,
            ),
            child: Column(
              children: [
                Icon(Icons.location_city_rounded,
                    size: 44, color: palette.accent),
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
                  _controller.targetCapital,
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
          ),
        ),
      ),
    );
  }
}
