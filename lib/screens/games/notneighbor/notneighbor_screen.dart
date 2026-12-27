import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/theme/game_palette.dart';
import 'package:geogame/widgets/game_widgets.dart';
import 'package:geogame/widgets/question_widgets.dart';

/// "Hangisi Komşu Değildir?": diğer şıklı oyunlarla aynı akışı kullanır,
/// yalnızca soruyu [GameService] farklı üretir.
class NotNeighborGame extends StatefulWidget {
  const NotNeighborGame({super.key});

  @override
  State<NotNeighborGame> createState() => _NotNeighborGameState();
}

class _NotNeighborGameState extends State<NotNeighborGame> {
  @override
  void initState() {
    super.initState();
    GameService.initializeGame(GameType.notneighbor).then((_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _answer(int index) async {
    await GameService.checkStandardAnswer(
      GameService.buttonAt(index).country.iso3,
      GameType.notneighbor,
      index,
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final palette = GamePalette.of(
      GameType.notneighbor,
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
    final Country subject = GameService.neighborSubject;

    return GameScaffold(
      type: GameType.notneighbor,
      body: Column(
        children: [
          Expanded(
            child: QuestionArea(
              questionKey: ValueKey(subject.iso3),
              child: subject.iso3.isEmpty
                  ? const SizedBox.shrink()
                  : NeighborQuestion(country: subject, palette: palette),
            ),
          ),
          OptionArea(
            child: GameButtonModeUI(palette: palette, onButtonPressed: _answer),
          ),
        ],
      ),
    );
  }
}
