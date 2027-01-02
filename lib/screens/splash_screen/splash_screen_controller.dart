import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/ad_service.dart';
import 'package:geogame/services/auth_service.dart';
import 'package:geogame/services/bonus_service.dart';
import 'package:geogame/services/daily_challenge_service.dart';
import 'package:geogame/services/daily_reminder_service.dart';
import 'package:geogame/services/game_log_service.dart';
import 'package:geogame/services/last_game_service.dart';
import 'package:geogame/services/telemetry_service.dart';

class SplashScreenController {
  Future<void> initialize() async {
    try {
      await Country.loadCountries(SettingsController.gameFilter);
      await LastGameService.load();
      await DailyChallengeService.load();
      DailyReminderService.start();
      AdService.initialize();
      TelemetryService.appOpened();
      AuthService.initAuthStateListener();
      AuthService.restoreSessionSync();
      await BonusService.loadBonus();
      GameLogService.syncPendingLogs();
    } catch (e) {
      debugPrint('❌ SplashScreenController initialize error: $e');
    }
  }

  /// Ana sayfaya yönlendirir
  void navigateToHome(BuildContext context, Widget destination) {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (context) => destination),
    );
  }
}
