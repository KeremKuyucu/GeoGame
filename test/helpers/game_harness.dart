import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/app.dart';
import 'package:geogame/app_routes.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/bonus_service.dart';
import 'package:geogame/services/game_log_service.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/theme/app_theme.dart';

/// Dosya okuma gibi gerçek zamanlı işlerin bitmesini de bekler.
Future<void> settle(WidgetTester t, [int rounds = 6]) async {
  for (var i = 0; i < rounds; i++) {
    await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)));
    await t.pump(const Duration(milliseconds: 150));
  }
}

bool _fontsLoaded = false;

/// Test yazı tipi gerçeğinden çok geniştir ve olmayan taşmalar gösterir.
Future<void> loadRealFonts() async {
  if (_fontsLoaded) return;
  _fontsLoaded = true;
  final flutter = Platform.environment['FLUTTER_ROOT'];
  Future<ByteData> read(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  final roboto = FontLoader('Roboto');
  for (final w in ['regular', 'medium', 'bold', 'black']) {
    roboto.addFont(
        read('$flutter/bin/cache/artifacts/material_fonts/roboto-$w.ttf'));
  }
  await roboto.load();
  await (FontLoader('Nunito')..addFont(read('assets/fonts/Nunito.ttf'))).load();
}

/// [type] oyununu telefon boyutunda açar, dil verilmezse Türkçe. Sunucuya istek gitmez.
Future<void> openGame(
  WidgetTester t,
  GameType type, {
  bool buttonMode = true,
  GameFilter? filter,
  Size size = const Size(360, 760),
  String lang = 'tr',
}) async {
  t.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues({});
  GameLogService.debugResetLock();
  BonusService.resetForTesting();
  t.binding.defaultBinaryMessenger.setMockStreamHandler(
    const EventChannel('com.llfbandit.app_links/events'),
    MockStreamHandler.inline(onListen: (_, __) {}),
  );
  SettingsController.gameFilter = filter ?? GameFilter();
  SettingsController.gameFilter.isButtonMode = buttonMode;
  SettingsController.settings
    ..telemetryEnabled = false
    ..language = lang;
  Localization.localeNotifier.value = Locale(lang);
  addTearDown(() {
    SettingsController.gameFilter = GameFilter();
    SettingsController.settings.language = '';
    Localization.localeNotifier.value = const Locale('en');
  });
  await t.runAsync(() async {
    await loadRealFonts();
    try {
      Supabase.instance;
    } catch (_) {
      await Supabase.initialize(
          url: 'http://localhost', publishableKey: 'test');
    }
    await Country.loadCountries(SettingsController.gameFilter);
  });
  await t.pumpWidget(MaterialApp(
    key: UniqueKey(),
    scaffoldMessengerKey: Geogame.messengerKey,
    theme: AppTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: Locale(lang),
    routes: {'/home': (_) => const Scaffold(body: Text('LOBİ'))},
    home: Builder(builder: AppRoutes.routes[GameMetadata.of(type).route]!),
  ));
  await settle(t);
}

Country byIso(String iso) => Country.all.firstWhere((c) => c.iso3 == iso);
