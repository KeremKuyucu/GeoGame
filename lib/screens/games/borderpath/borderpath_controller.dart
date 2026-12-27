import 'dart:math';
import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/border_path_data.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/geojson_service.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/services/haptic_service.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/theme/game_palette.dart';

class BorderPathGameController {
  final TextEditingController textController = TextEditingController();

  Country? startCountry;
  Country? targetCountry;
  List<Country> currentPath = [];
  List<Country> availableNeighbors = [];
  int movesCount = 0;
  int optimalPathLength = 0;
  bool gameWon = false;

  Map<String, Path> countryPaths = {};
  bool isLoadingMaps = true;

  bool get isDark => SettingsController.settings.darkTheme;
  GamePalette get palette => GamePalette.of(GameType.borderpath, isDark: isDark);

  bool get isButtonMode => SettingsController.gameFilter.isButtonMode;

  Future<void> initializeGame() async {
    isLoadingMaps = true;
    GameService.initializeGame(GameType.borderpath);
    final data = GameService.createBorderPathGame();
    await loadLevel(data);
  }

  Future<void> loadLevel(BorderPathGameData? gameData) async {
    if (gameData == null) {
      debugPrint('⚠️ Game data could not be created!');
      isLoadingMaps = false;
      return;
    }

    isLoadingMaps = true;
    countryPaths = {};
    availableNeighbors = [];

    startCountry = gameData.startCountry;
    targetCountry = gameData.targetCountry;
    optimalPathLength = gameData.optimalPathLength;

    currentPath = [startCountry!];
    movesCount = 0;
    gameWon = false;

    final List<Path?> results = await Future.wait([
      GeoJsonService.loadCountryPathSimplified(startCountry!.iso3),
      GeoJsonService.loadCountryPathSimplified(targetCountry!.iso3),
    ]);

    final newPaths = Map<String, Path>.from(countryPaths);
    if (results[0] != null) newPaths[startCountry!.iso3] = results[0]!;
    if (results[1] != null) newPaths[targetCountry!.iso3] = results[1]!;
    countryPaths = newPaths;

    updateAvailableNeighbors();
    isLoadingMaps = false;
  }

  Future<void> startNextRound({bool passMode = false}) async {
    isLoadingMaps = true;
    if (passMode) GameSession.current.submitPass();
    GameSession.current.startNewQuestion();
    final data = GameService.createBorderPathGame();
    await loadLevel(data);
  }

  Future<void> loadCountryPath(Country country) async {
    if (countryPaths.containsKey(country.iso3)) return;

    final path = await GeoJsonService.loadCountryPathSimplified(country.iso3);
    if (path != null) {
      final newPaths = Map<String, Path>.from(countryPaths);
      newPaths[country.iso3] = path;
      countryPaths = newPaths;
    }
  }

  /// Komşu haritaları sonradan yüklendiğinde ekranı yenilemek için.
  VoidCallback? onMapsLoaded;

  void updateAvailableNeighbors() {
    if (currentPath.isEmpty) return;

    availableNeighbors = GameService.getAvailableNeighbors(currentPath);

    Future.wait(availableNeighbors.map(loadCountryPath))
        .then((_) => onMapsLoaded?.call());
  }

  bool get canUndo => currentPath.length > 1 && !gameWon;

  bool selectCountry(Country country) {
    if (gameWon) return false;

    currentPath = [...currentPath, country];
    movesCount++;

    if (country.iso3 == targetCountry!.iso3) {
      HapticService.correct();
      gameWon = true;
      return true;
    } else {
      HapticService.selection();
      updateAvailableNeighbors();
      textController.clear();
      return false;
    }
  }

  void undoLastMove() {
    if (currentPath.length <= 1 || gameWon) return;
    HapticService.selection();

    final newPath = List<Country>.from(currentPath);
    newPath.removeLast();
    currentPath = newPath;

    movesCount = max(0, movesCount - 1);
    updateAvailableNeighbors();
    textController.clear();
  }

  void completeGame() {
    GameService.completeBorderPathGame(
      movesCount,
      optimalPathLength,
      targetCountry: targetCountry,
    );
  }

  int getScore() {
    final wrongCount = (movesCount - optimalPathLength).clamp(0, 1000);
    return (100 - wrongCount * 10).clamp(20, 100);
  }

  String getPerformanceText() {
    final score = getScore();
    final l10n = Localization.current;
    if (score == 100) return l10n.gameBorderpathPerfPerfect;
    if (score >= 80) return l10n.gameBorderpathPerfGreat;
    if (score >= 60) return l10n.gameBorderpathPerfGood;
    return l10n.gameBorderpathPerfTryHarder;
  }

  Color getPerformanceColor() {
    final score = getScore();
    if (score == 100) return Colors.green;
    if (score >= 80) return Colors.blue;
    if (score >= 60) return Colors.orange;
    return Colors.grey;
  }

  void dispose() {
    onMapsLoaded = null;
    textController.dispose();
  }
}
