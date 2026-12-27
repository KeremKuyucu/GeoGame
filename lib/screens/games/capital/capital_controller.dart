import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/widgets/custom_notification.dart';
import 'package:geogame/theme/game_palette.dart';

class CapitalGameController {
  final TextEditingController textController = TextEditingController();

  bool get isDark => SettingsController.settings.darkTheme;
  GamePalette get palette => GamePalette.of(GameType.capital, isDark: isDark);

  String get targetCapital => Country.targetCountry.capital;

  bool get isButtonMode => SettingsController.gameFilter.isButtonMode;

  Future<void> initializeGame() async {
    await GameService.initializeGame(GameType.capital);
  }

  Future<bool> checkAnswer(int index, {Country? selected}) async {
    String? answer = selected?.iso3;
    if (SettingsController.gameFilter.isButtonMode && index < 4) {
      answer = GameService.buttonAt(index).country.iso3;
    }

    final isCorrect =
        await GameService.checkStandardAnswer(answer, GameType.capital, index);
    _clearInput();
    return isCorrect;
  }

  Future<String> handlePass() async {
    final passCountry = await GameService.handlePass();
    _clearInput();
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

  bool _disposed = false;

  /// Doğru şık gösterilirken oyundan çıkılmış olabilir.
  void _clearInput() {
    if (!_disposed) textController.clear();
  }

  void dispose() {
    _disposed = true;
    textController.dispose();
  }
}
