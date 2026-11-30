import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_service.dart';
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
        baslik: Localization.t('game_common.passed_msg'),
        metin: passCountry,
      ),
    );
  }

  List<Widget> getRules() {
    return [
      _buildRuleItem(
          Icons.save, Localization.t('game_common.save_points_warning')),
      const SizedBox(height: 10),
      _buildRuleItem(Icons.flag, Localization.t('game_flag.rule_welcome')),
      const SizedBox(height: 10),
      _buildRuleItem(Icons.star_border,
          Localization.t('game_common.score_system_generic')),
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
