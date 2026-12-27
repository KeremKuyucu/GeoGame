import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/app.dart';
import 'package:geogame/app_routes.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/game_button.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/game_log_service.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/widgets/borderpath_widgets.dart';
import 'package:geogame/widgets/game_intro_screen.dart';
import 'package:geogame/widgets/game_widgets.dart';

void main() {
  Future<void> settle(WidgetTester t, [int rounds = 8]) async {
    for (var i = 0; i < rounds; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> open(WidgetTester t, Widget home,
      {Size size = const Size(360, 640)}) async {
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    GameLogService.debugResetLock();
    t.binding.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('com.llfbandit.app_links/events'),
      MockStreamHandler.inline(onListen: (_, __) {}),
    );
    await t.runAsync(() async {
      try {
        Supabase.instance;
      } catch (_) {
        await Supabase.initialize(
            url: 'http://localhost', publishableKey: 'test');
      }
      SettingsController.gameFilter.isButtonMode = true;
      await Country.loadCountries(SettingsController.gameFilter);
    });
    await t.pumpWidget(MaterialApp(
      scaffoldMessengerKey: Geogame.messengerKey,
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('tr'),
      home: home,
    ));
    await settle(t);
  }

  Widget game(GameType type) =>
      Builder(builder: AppRoutes.routes[GameMetadata.of(type).route]!);

  Finder option({required bool correct}) => find
      .byWidgetPredicate((w) =>
          w is GameOptionButton &&
          (w.button.country.iso3 == Country.targetCountry.iso3) == correct)
      .first;

  for (final type in [
    GameType.flag,
    GameType.capital,
    GameType.coatofarms,
    GameType.borderline,
    GameType.notneighbor,
  ]) {
    testWidgets('${type.key}: yanlış, doğru ve yeni soru', (t) async {
      await open(t, game(type));

      await t.tap(option(correct: false));
      await settle(t, 2);
      expect(GameSession.current.wrongCount, 1);
      expect(find.byIcon(Icons.cancel_rounded), findsNWidgets(2));

      await t.tap(option(correct: true));
      await settle(t, 40);
      expect(GameSession.current.correctCount, 1);
      expect(
        [for (var i = 0; i < 4; i++) GameService.buttonAt(i).state],
        everyElement(AnswerState.idle),
      );
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('yeşil şık beklerken ekran kapanırsa hata oluşmaz', (t) async {
    await open(t, game(GameType.flag));
    await t.tap(option(correct: true));
    await t.pump();
    await t.pumpWidget(const SizedBox());
    await settle(t, 40);
    expect(t.takeException(), isNull);
  });

  testWidgets('Sınır Yolu: hamle geri alınır', (t) async {
    await open(t, game(GameType.borderpath), size: const Size(360, 760));
    final controller =
        t.widget<BorderPathMapArea>(find.byType(BorderPathMapArea)).controller;
    final start = controller.startCountry!;
    expect(controller.canUndo, isFalse);
    // Kanada, Rusya gibi büyük haritaların yüklenmesi uzun sürebilir.
    for (var i = 0; i < 20 && controller.availableNeighbors.isEmpty; i++) {
      await settle(t, 2);
    }

    controller.selectCountry(controller.availableNeighbors
        .firstWhere((c) => c.iso3 != controller.targetCountry!.iso3));
    t
        .state(find
            .byWidgetPredicate((w) => '${w.runtimeType}' == 'BorderPathGame'))
        // ignore: invalid_use_of_protected_member
        .setState(() {});
    await settle(t, 2);
    expect(controller.currentPath.length, 2);

    await t.tap(find.byIcon(Icons.undo_rounded));
    await settle(t, 2);
    expect(controller.currentPath, [start]);
    expect(controller.movesCount, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('kurallar ekranı küçük telefonda ve büyük yazıda taşmaz',
      (t) async {
    for (final metadata in gameMetadataList) {
      var started = false;
      await open(
        t,
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            textScaler: TextScaler.linear(1.5),
          ),
          child: GameIntroScreen(
            metadata: metadata,
            onStart: () => started = true,
          ),
        ),
        size: const Size(320, 568),
      );
      expect(t.takeException(), isNull, reason: metadata.type.key);
      await t.tap(find.byIcon(Icons.play_arrow_rounded));
      expect(started, isTrue);
    }
  });
}
