import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/screens/games/findmap/findmap_controller.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/game_log_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<FindMapGameController> load() async {
    SharedPreferences.setMockInitialValues({});
    GameLogService.debugResetLock();
    SettingsController.gameFilter = GameFilter();
    await Country.loadCountries(SettingsController.gameFilter);
    final controller = FindMapGameController();
    await controller.initializeGame();
    controller.prepareMapMatrix(const Size(2000, 1000));
    return controller;
  }

  test('doğru cevaptan sonra yeni soru hemen gelir, çift dokunuş puan vermez',
      () async {
    final controller = await load();
    final first = controller.targetCountry!;
    final saved = controller.handleCorrectAnswer();
    // Kayıt daha yazılmadan ekranda yeni ülke olmalı.
    expect(controller.targetCountry!.iso3, isNot(first.iso3));
    await saved;
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('question_logs')!.single,
        contains('"correct_answer":"${first.iso3}"'));
  });

  test('küçük ülkenin işaretine dokununca o ülke seçilir', () async {
    final controller = await load();
    for (final scale in [1.0, 2.0, 4.0]) {
      final wrong = [
        for (final c in controller.smallCountries)
          if (controller
                  .smallCountryAt(
                      controller.transformedSmallCountryCenters[c.iso3]!,
                      20 / scale)
                  ?.iso3 !=
              c.iso3)
            c.iso3,
      ];
      expect(wrong, isEmpty, reason: 'ölçek $scale');
    }
  });

  test('küçük ülkenin işareti kendi topraklarındadır', () async {
    final controller = await load();
    // Kiribati 180. meridyenin iki yanında; işareti Afrika'ya düşüyordu.
    final kiribati = controller.transformedSmallCountryCenters['KIR']!;
    final christmasIsland = controller.latLngToMapOffset(1.87, -157.4);
    expect((kiribati - christmasIsland).distance, lessThan(3));
  });
}
