import 'package:flutter/material.dart';
import 'package:geogame/l10n/generated/app_localizations.dart';

enum GameType {
  flag,
  capital,
  distance,
  borderline,
  borderpath,
  findmap,
  coatofarms;

  String get key => name;

  String profileLabel(AppLocalizations l10n) {
    return switch (this) {
      GameType.flag => l10n.profileFlag,
      GameType.capital => l10n.profileCapital,
      GameType.distance => l10n.profileDistance,
      GameType.borderline => l10n.profileBorderline,
      GameType.borderpath => l10n.profileBorderpath,
      GameType.findmap => l10n.profileFindmap,
      GameType.coatofarms => l10n.profileCoatofarms,
    };
  }
}

typedef L10nSelector = String Function(AppLocalizations l10n);

/// Kuralın tanıtım ekranında nasıl gösterileceği.
enum GameRuleKind { step, score, tip }

/// Oyun kural bilgilerini tutan sınıf
class GameRule {
  final IconData icon;
  final L10nSelector text;

  const GameRule({
    required this.icon,
    required this.text,
    this.kind = GameRuleKind.step,
  });

  final GameRuleKind kind;
}

class GameMetadata {
  final GameType type;
  final L10nSelector title;
  final L10nSelector description;
  final String img;
  final Color color;
  final String route;
  final IconData iconData;
  final List<GameRule> rules;

  const GameMetadata({
    required this.type,
    required this.title,
    required this.description,
    required this.img,
    required this.color,
    required this.route,
    required this.iconData,
    required this.rules,
  });

  static GameMetadata of(GameType type) =>
      gameMetadataList.firstWhere((m) => m.type == type);
}

final List<GameMetadata> gameMetadataList = [
  GameMetadata(
    type: GameType.capital,
    title: (l10n) => l10n.gameCapitalTitle,
    description: (l10n) => l10n.gameCapitalDescription,
    img: 'assets/images/capital.webp',
    color: const Color(0xFF6A1B9A),
    route: '/game/capital',
    iconData: Icons.location_city,
    rules: [
      GameRule(
          icon: Icons.info_outline, text: (l10n) => l10n.gameCapitalRuleWelcome),
      GameRule(
          icon: Icons.videogame_asset,
          text: (l10n) => l10n.gameCapitalRuleHowToPlay),
      GameRule(
          kind: GameRuleKind.score,
          icon: Icons.star_border,
          text: (l10n) => l10n.gameCommonScoreSystemGeneric),
      GameRule(
          kind: GameRuleKind.tip,
          icon: Icons.lightbulb_outline,
          text: (l10n) => l10n.gameCapitalRuleTip),
    ],
  ),
  GameMetadata(
    type: GameType.flag,
    title: (l10n) => l10n.gameFlagTitle,
    description: (l10n) => l10n.gameFlagDescription,
    img: 'assets/images/flag.webp',
    color: const Color(0xFF2E7D32),
    route: '/game/flag',
    iconData: Icons.flag,
    rules: [
      GameRule(icon: Icons.flag, text: (l10n) => l10n.gameFlagRuleWelcome),
      GameRule(
          icon: Icons.videogame_asset,
          text: (l10n) => l10n.gameFlagRuleHowToPlay),
      GameRule(
          kind: GameRuleKind.score,
          icon: Icons.star_border,
          text: (l10n) => l10n.gameCommonScoreSystemGeneric),
      GameRule(
          kind: GameRuleKind.tip, icon: Icons.lightbulb_outline, text: (l10n) => l10n.gameFlagRuleTip),
    ],
  ),
  GameMetadata(
    type: GameType.distance,
    title: (l10n) => l10n.gameDistanceTitle,
    description: (l10n) => l10n.gameDistanceDescription,
    img: 'assets/images/distance.webp',
    color: const Color(0xFF1565C0),
    route: '/game/distance',
    iconData: Icons.straighten,
    rules: [
      GameRule(icon: Icons.map, text: (l10n) => l10n.gameDistanceRuleWelcome),
      GameRule(
          icon: Icons.videogame_asset,
          text: (l10n) => l10n.gameDistanceRuleHowToPlay),
      GameRule(
          kind: GameRuleKind.score, icon: Icons.star_border, text: (l10n) => l10n.gameDistanceRuleScore),
      GameRule(
          kind: GameRuleKind.tip,
          icon: Icons.lightbulb_outline,
          text: (l10n) => l10n.gameDistanceRuleTip),
    ],
  ),
  GameMetadata(
    type: GameType.borderline,
    title: (l10n) => l10n.gameBorderlineTitle,
    description: (l10n) => l10n.gameBorderlineDescription,
    img: 'assets/images/borderline.webp',
    color: const Color(0xFF283593),
    route: '/game/borderline',
    iconData: Icons.public,
    rules: [
      GameRule(
          icon: Icons.public, text: (l10n) => l10n.gameBorderlineRuleWelcome),
      GameRule(
          icon: Icons.videogame_asset,
          text: (l10n) => l10n.gameBorderlineRuleHowToPlay),
      GameRule(
          kind: GameRuleKind.score,
          icon: Icons.star_border,
          text: (l10n) => l10n.gameCommonScoreSystemGeneric),
      GameRule(
          kind: GameRuleKind.tip,
          icon: Icons.lightbulb_outline,
          text: (l10n) => l10n.gameBorderlineRuleTip),
    ],
  ),
  GameMetadata(
    type: GameType.borderpath,
    title: (l10n) => l10n.gameBorderpathTitle,
    description: (l10n) => l10n.gameBorderpathDescription,
    img: 'assets/images/borderpath.webp',
    color: const Color(0xFFBF360C),
    route: '/game/borderpath',
    iconData: Icons.route,
    rules: [
      GameRule(icon: Icons.flag, text: (l10n) => l10n.gameBorderpathRule1),
      GameRule(
          icon: Icons.swap_horiz, text: (l10n) => l10n.gameBorderpathRule2),
      GameRule(
          kind: GameRuleKind.score, icon: Icons.star_border, text: (l10n) => l10n.gameBorderpathRule3),
      GameRule(icon: Icons.map, text: (l10n) => l10n.gameBorderpathRule4),
    ],
  ),
  GameMetadata(
    type: GameType.findmap,
    title: (l10n) => l10n.gameFindmapTitle,
    description: (l10n) => l10n.gameFindmapDescription,
    img: 'assets/images/findmap.webp',
    color: const Color(0xFF00838F),
    route: '/game/findmap',
    iconData: Icons.explore,
    rules: [
      GameRule(icon: Icons.public, text: (l10n) => l10n.gameFindmapRuleWelcome),
      GameRule(
          icon: Icons.touch_app, text: (l10n) => l10n.gameFindmapRuleHowToPlay),
      GameRule(
          kind: GameRuleKind.score,
          icon: Icons.star_border,
          text: (l10n) => l10n.gameCommonScoreSystemGeneric),
    ],
  ),
  GameMetadata(
    type: GameType.coatofarms,
    title: (l10n) => l10n.gameCoatofarmsTitle,
    description: (l10n) => l10n.gameCoatofarmsDescription,
    img: 'assets/images/coatofarms.webp',
    color: const Color(0xFF8D6200),
    route: '/game/coatofarms',
    iconData: Icons.shield,
    rules: [
      GameRule(
          icon: Icons.shield, text: (l10n) => l10n.gameCoatofarmsRuleWelcome),
      GameRule(
          icon: Icons.videogame_asset,
          text: (l10n) => l10n.gameCoatofarmsRuleHowToPlay),
      GameRule(
          kind: GameRuleKind.score,
          icon: Icons.star_border,
          text: (l10n) => l10n.gameCommonScoreSystemGeneric),
      GameRule(
          kind: GameRuleKind.tip,
          icon: Icons.lightbulb_outline,
          text: (l10n) => l10n.gameCoatofarmsRuleTip),
    ],
  ),
];
