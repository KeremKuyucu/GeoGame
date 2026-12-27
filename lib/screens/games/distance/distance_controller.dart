import 'package:flutter/material.dart';

import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/guess_result.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/widgets/custom_notification.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/theme/game_palette.dart';

class DistanceGameController {
  final TextEditingController textController = TextEditingController();
  final ScrollController scrollController = ScrollController();
  final List<GuessResultModel> guesses = [];

  bool get isDark => SettingsController.settings.darkTheme;
  GamePalette get palette => GamePalette.of(GameType.distance, isDark: isDark);


  Future<void> initializeGame() async {
    await GameService.initializeGame(GameType.distance);
  }

  Future<GuessResultModel?> checkAnswer({Country? selected}) async {
    final inputText = textController.text.trim();
    if (inputText.isEmpty) return null;

    final result =
        await GameService.processDistanceGuess(inputText, selected: selected);
    textController.clear();
    return result;
  }

  void addGuess(GuessResultModel result) {
    if (result.isCorrect) {
      guesses.clear();
    } else {
      guesses.insert(0, result);
    }
  }

  /// Hedefe en yakın tahmin; listenin üstüne sabitlenir.
  GuessResultModel? get closestGuess => guesses.isEmpty
      ? null
      : guesses.reduce((a, b) => b.distanceKm < a.distanceKm ? b : a);

  List<GuessResultModel> get otherGuesses {
    final closest = closestGuess;
    return guesses.where((g) => !identical(g, closest)).toList();
  }

  void clearGuesses() {
    guesses.clear();
  }

  Future<String> handlePass() async {
    final passCountry = await GameService.handlePass();
    textController.clear();
    guesses.clear();
    return passCountry;
  }

  void showPassDialog(BuildContext context, String passCountry) {
    showDialog(
      context: context,
      builder: (context) => CustomNotification(
        baslik: context.l10n.gameCommonPassedMsg,
        metin: passCountry,
      ),
    );
  }

  void showWinDialog(BuildContext context, String countryName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.xl)),
        title: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 28),
            const SizedBox(width: 10),
            Text(context.l10n.gameCommonCongratulations),
          ],
        ),
        content: Text(context.l10n.gameCommonCorrectMsg(countryName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              context.l10n.commonOk,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          )
        ],
      ),
    );
  }

  void showNotFoundSnackBar(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.gameCommonNotFound),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void dispose() {
    textController.dispose();
    scrollController.dispose();
  }
}
