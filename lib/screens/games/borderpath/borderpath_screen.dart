import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/widgets/borderpath_widgets.dart';
import 'package:geogame/widgets/game_widgets.dart';

import 'package:geogame/screens/games/borderpath/borderpath_controller.dart';

class BorderPathGame extends StatefulWidget {
  const BorderPathGame({super.key});

  @override
  State<BorderPathGame> createState() => _BorderPathGameState();
}

class _BorderPathGameState extends State<BorderPathGame> {
  final BorderPathGameController _controller = BorderPathGameController();

  /// Klavye açılınca düzen değişir; anahtar sayesinde yazı alanı odağını ve
  /// metnini kaybetmeden yeni yerine taşınır.
  final GlobalKey _neighborsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _controller.onMapsLoaded = () {
      if (mounted) setState(() {});
    };
    _initializeGame();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _initializeGame() async {
    await _controller.initializeGame();
    if (mounted) setState(() {});
  }

  void _selectCountry(Country country) {
    final won = _controller.selectCountry(country);
    setState(() {});
    if (won) {
      _showVictoryDialog();
    }
  }

  Future<void> _startNextRound({bool passMode = false}) async {
    await _controller.startNextRound(passMode: passMode);
    if (mounted) setState(() {});
  }

  void _showVictoryDialog() {
    _controller.completeGame();
    final score = _controller.earnedScore;
    final performance = _controller.getPerformanceText();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => BorderPathVictoryDialog(
        score: score,
        performance: performance,
        movesCount: _controller.movesCount,
        optimalPathLength: _controller.optimalPathLength,
        onMainMenu: () {
          Navigator.of(context).pop();
          GameScaffold.handleGameExit(context);
        },
        onNewGame: () {
          Navigator.of(context).pop();
          _startNextRound();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_controller.startCountry == null || _controller.targetCountry == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return GameScaffold(
      type: GameType.borderpath,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final header = BorderPathHeader(
            controller: _controller,
            onUndo: () => setState(_controller.undoLastMove),
          );
          final neighbors = _controller.gameWon
              ? const SizedBox.shrink()
              : BorderPathNeighborsSection(
                  key: _neighborsKey,
                  controller: _controller,
                  onCountrySelected: _selectCountry,
                );

          // Klavye açıkken, çok kısa ekranda veya büyük yazıda harita ezilmesin.
          final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
          if (constraints.maxHeight < 70 + 350 * textScale) {
            return SingleChildScrollView(
              reverse: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                children: [
                  header,
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 180,
                    child: BorderPathMapArea(controller: _controller),
                  ),
                  const SizedBox(height: 12),
                  neighbors,
                ],
              ),
            );
          }

          // Harita kalan yeri alır, komşular her zaman elin altında kalır.
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(
              children: [
                header,
                const SizedBox(height: 12),
                Expanded(child: BorderPathMapArea(controller: _controller)),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints:
                      BoxConstraints(maxHeight: constraints.maxHeight * 0.42),
                  child: neighbors,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
