import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/geojson_service.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/widgets/custom_notification.dart';
import 'package:geogame/theme/game_palette.dart';

class BorderLineGameController {
  final TextEditingController textController = TextEditingController();
  Future<Path?>? countryShapePathFuture;

  bool get isDark => SettingsController.settings.darkTheme;
  GamePalette get palette => GamePalette.of(GameType.borderline, isDark: isDark);

  bool get isButtonMode => SettingsController.gameFilter.isButtonMode;

  String get targetIso3 => Country.targetCountry.iso3;

  Future<void> initializeGame() async {
    await GameService.initializeGame(GameType.borderline);
    countryShapePathFuture =
        GeoJsonService.loadCountryPath(Country.targetCountry.iso3);
  }

  Future<bool> checkAnswer(int index, {Country? selected}) async {
    String? answer = selected?.iso3;
    if (SettingsController.gameFilter.isButtonMode && index < 4) {
      answer = GameService.buttonAt(index).country.iso3;
    }

    final bool isCorrect = await GameService.checkStandardAnswer(
        answer, GameType.borderline, index);
    _clearInput();

    if (isCorrect) {
      countryShapePathFuture =
          GeoJsonService.loadCountryPath(Country.targetCountry.iso3);
    }

    return isCorrect;
  }

  Future<String> handlePass() async {
    final String passCountry = await GameService.handlePass();
    _clearInput();
    countryShapePathFuture =
        GeoJsonService.loadCountryPath(Country.targetCountry.iso3);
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
