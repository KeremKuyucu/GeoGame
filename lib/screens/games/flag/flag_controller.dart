import 'package:material_ui/material_ui.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/widgets/custom_notification.dart';

class FlagGameController {
  final TextEditingController textController = TextEditingController();

  List<Color> getBackgroundColors() {
    return SettingsController.settings.darkTheme
        ? [const Color(0xFF004D40), const Color(0xFF00251A)]
        : [const Color(0xFFE0F2F1), const Color(0xFF80CBC4)];
  }

  Color get cardBg => SettingsController.settings.darkTheme
      ? const Color(0xFF263238)
      : Colors.white;

  Color get textColor =>
      SettingsController.settings.darkTheme ? Colors.white : Colors.black87;

  Color get accentColor => const Color(0xFF009688);

  String get targetIso2 => Country.targetCountry.iso2;
  String get targetFlagUrl => Country.targetCountry.flagUrl;

  bool get isButtonMode => SettingsController.gameFilter.isButtonMode;

  Future<void> initializeGame() async {
    await GameService.initializeGame(GameType.flag);
  }

  Future<bool> checkAnswer(int index, {Country? selected}) async {
    String? answer = selected?.iso3;
    if (SettingsController.gameFilter.isButtonMode && index < 4) {
      answer = GameService.buttonAt(index).country.iso3;
    }

    final isCorrect =
        await GameService.checkStandardAnswer(answer, GameType.flag, index);
    textController.clear();
    return isCorrect;
  }

  Future<String> handlePass() async {
    final passCountry = await GameService.handlePass();
    textController.clear();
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
      _buildRuleItem(Icons.save, l10n.gameCommonSavePointsWarning),
      const SizedBox(height: 10),
      _buildRuleItem(Icons.flag, l10n.gameFlagRuleWelcome),
      const SizedBox(height: 10),
      _buildRuleItem(Icons.star_border, l10n.gameCommonScoreSystemGeneric),
    ];
  }

  Widget _buildRuleItem(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: Colors.teal),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
      ],
    );
  }

  void dispose() {
    textController.dispose();
  }
}
