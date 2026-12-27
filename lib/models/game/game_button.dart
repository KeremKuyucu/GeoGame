import 'package:geogame/models/countries.dart';
import 'package:geogame/screens/settings/settings_controller.dart';

/// Bir şıkkın o turdaki durumu.
enum AnswerState { idle, correct, wrong }

class GameButton {
  final Country country;
  AnswerState state;

  GameButton({
    required this.country,
    this.state = AnswerState.idle,
  });

  bool get isActive => state == AnswerState.idle;

  static List<GameButton> createButtons(List<Country> options) =>
      [for (final option in options) GameButton(country: option)];

  String get label => country.getLocalizedName(SettingsController.language);
}
