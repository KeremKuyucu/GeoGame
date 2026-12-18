import 'package:material_ui/material_ui.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/geojson_service.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/widgets/custom_notification.dart';

class BorderLineGameController {
  final TextEditingController textController = TextEditingController();
  Future<Path?>? countryShapePathFuture;

  List<Color> getBackgroundColors() {
    return SettingsController.settings.darkTheme
        ? [const Color(0xFF1A237E), const Color(0xFF000000)]
        : [const Color(0xFFE8EAF6), const Color(0xFF9FA8DA)];
  }

  Color get cardBg => SettingsController.settings.darkTheme
      ? const Color(0xFF283593).withValues(alpha: 0.5)
      : Colors.white;

  Color get textColor =>
      SettingsController.settings.darkTheme ? Colors.white : Colors.black87;

  Color get accentColor => const Color(0xFF536DFE);

  bool get isButtonMode => SettingsController.gameFilter.isButtonMode;
  bool get isDark => SettingsController.settings.darkTheme;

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
    textController.clear();

    if (isCorrect) {
      countryShapePathFuture =
          GeoJsonService.loadCountryPath(Country.targetCountry.iso3);
    }

    return isCorrect;
  }

  Future<String> handlePass() async {
    final String passCountry = await GameService.handlePass();
    textController.clear();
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

  List<Widget> getRules() {
    final l10n = Localization.current;
    return [
      _buildRuleItem(Icons.public, l10n.gameBorderlineRuleWelcome),
      const SizedBox(height: 10),
      _buildRuleItem(Icons.zoom_in, l10n.gameBorderlineHintScale),
      const SizedBox(height: 10),
      _buildRuleItem(Icons.star_border, l10n.gameCommonScoreSystemGeneric),
    ];
  }

  Widget _buildRuleItem(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.indigo),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
      ],
    );
  }

  void dispose() {
    textController.dispose();
  }
}
