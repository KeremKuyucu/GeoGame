import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/widgets/distance_widgets.dart';
import 'package:geogame/widgets/game_widgets.dart';
import 'package:geogame/models/game_metadata.dart';

import 'package:geogame/screens/games/distance/distance_controller.dart';

class DistanceGame extends StatefulWidget {
  const DistanceGame({super.key});

  @override
  State<DistanceGame> createState() => _DistanceGameState();
}

class _DistanceGameState extends State<DistanceGame> {
  final DistanceGameController _controller = DistanceGameController();

  @override
  void initState() {
    super.initState();
    _initializeGame();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _initializeGame() async {
    await _controller.initializeGame();
  }

  Future<void> _checkAnswer(Country selected) async {
    final result = await _controller.checkAnswer(selected: selected);
    if (!mounted) return;

    if (result == null) {
      _controller.showNotFoundSnackBar(context);
      return;
    }

    setState(() {
      _controller.addGuess(result);
      if (result.isCorrect) {
        _controller.showWinDialog(context, result.countryName);
      }
    });
  }

  Future<void> _handlePass() async {
    final passCountry = await _controller.handlePass();
    if (!mounted) return;
    _controller.showPassDialog(context, passCountry);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = _controller.palette;
    final closest = _controller.closestGuess;
    final others = _controller.otherGuesses;

    return GameScaffold(
      type: GameType.distance,
      body: Column(
        children: [
          DistanceInputDashboard(
            controller: _controller,
            onAnswerSubmit: _checkAnswer,
            onPass: _handlePass,
            onClearGuesses: () => setState(() => _controller.clearGuesses()),
          ),
          if (closest == null)
            Expanded(child: DistanceEmptyState(palette: palette))
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: DistanceGuessCard(
                guess: closest,
                palette: palette,
                isClosest: true,
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: _controller.scrollController,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                itemCount: others.length,
                itemBuilder: (context, index) => DistanceGuessCard(
                  guess: others[index],
                  palette: palette,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
