import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/app.dart';
import 'package:geogame/app_routes.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/screens/games/daily/daily_screen.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/bonus_service.dart';
import 'package:geogame/services/daily_challenge_service.dart';
import 'package:geogame/services/game_log_service.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/widgets/daily_widgets.dart';
import 'package:geogame/widgets/game_widgets.dart';
import 'package:geogame/widgets/question_widgets.dart';

void main() {
  Future<void> settle(WidgetTester t, [int rounds = 6]) async {
    for (var i = 0; i < rounds; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> show(WidgetTester t, Widget home,
      {String lang = 'tr', double textScale = 1}) async {
    await t.pumpWidget(MaterialApp(
      key: UniqueKey(),
      scaffoldMessengerKey: Geogame.messengerKey,
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(lang),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ));
    await settle(t);
  }

  Future<void> prepare(WidgetTester t,
      {Size size = const Size(360, 640), bool buttonMode = true}) async {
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
    await t.runAsync(() async {
      try {
        Supabase.instance;
      } catch (_) {
        await Supabase.initialize(
            url: 'http://localhost', publishableKey: 'test');
      }
      SettingsController.settings.telemetryEnabled = false;
      SettingsController.gameFilter.isButtonMode = buttonMode;
      await Country.loadCountries(SettingsController.gameFilter);
      await DailyChallengeService.load();
    });
    addTearDown(() => SettingsController.gameFilter.isButtonMode = true);
  }

  Widget game(GameType type) =>
      Builder(builder: AppRoutes.routes[GameMetadata.of(type).route]!);

  group('Büyük mü Küçük mü?', () {
    CompareQuestion current(WidgetTester t) =>
        t.widget<CompareQuestion>(find.byType(CompareQuestion));

    Future<void> answer(WidgetTester t, {required bool correct}) async {
      final question = current(t).question;
      final index =
          correct ? question.correctIndex : 1 - question.correctIndex;
      await t.tap(find.byType(CompareCard).at(index));
      await settle(t, 3);
    }

    testWidgets('cevapla değerler görünür, seri uzar ve sıfırlanır', (t) async {
      await prepare(t);
      await show(t, game(GameType.higherlower));
      expect(find.text('?'), findsNWidgets(2));
      expect(find.text('Sonraki soru'), findsNothing);

      for (var i = 1; i <= 3; i++) {
        final before = t.getRect(find.byType(CompareCard).first);
        await answer(t, correct: true);
        expect(find.text('?'), findsNothing);
        expect(t.getRect(find.byType(CompareCard).first), before);
        expect(GameSession.current.streak, i);
        // Cevaplanan soruya yeniden dokunmak puan vermez.
        await t.tap(find.byType(CompareCard).first, warnIfMissed: false);
        await t.tap(find.byType(CompareCard).last, warnIfMissed: false);
        expect(GameSession.current.correctCount, i);
        await t.tap(find.text('Sonraki soru'));
        await settle(t, 3);
      }
      final score = GameSession.current.totalScore;
      expect(
          score,
          [0, 1, 2]
              .map(GameService.higherLowerScore)
              .reduce((a, b) => a + b));

      await answer(t, correct: false);
      expect(GameSession.current.streak, 0);
      expect(GameSession.current.totalScore, score);
      await t.tap(find.text('Sonraki soru'));
      await settle(t, 3);
      expect(find.text('En iyi seri: 3'), findsOneWidget);

      // Yanlış cevap ayrı kayıt açmaz, sonraki doğru cevapla gider.
      await answer(t, correct: true);
      final prefs = await SharedPreferences.getInstance();
      final logs = prefs.getStringList('question_logs')!;
      expect(logs.length, 4);
      expect(logs.last, contains('"wrong_count":1'));
      expect(logs.first, contains('"game_type":"higherlower"'));
      expect(prefs.getInt('higherlower_best_streak'), 3);
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('Komşu Değildir: yazma ayarı açıkken de şıklar çıkar',
      (t) async {
    await prepare(t, buttonMode: false);
    await show(t, game(GameType.notneighbor));
    expect(find.byType(GameOptionButton), findsNWidgets(4));
    final wrong = find
        .byWidgetPredicate((w) =>
            w is GameOptionButton &&
            GameService.neighborSubject.borders.contains(w.button.country.iso3))
        .first;
    await t.tap(wrong);
    await settle(t, 2);
    expect(GameSession.current.wrongCount, 1);
    expect(find.byIcon(Icons.cancel_rounded), findsNWidgets(2));
  });

  group('Günlük yarış', () {
    const day = '2027-01-01';

    /// Ekrandaki soruyu cevaplar.
    Future<void> answer(WidgetTester t, {required bool correct}) async {
      final index = DailyChallengeService.answersOf(day).length;
      final question = DailyChallengeService.questionsFor(day)[index];
      final option = correct
          ? question.correctIndex
          : (question.correctIndex + 1) % question.options.length;
      final options = question.type == GameType.higherlower
          ? find.byType(CompareCard)
          : find.byType(GameOptionButton);
      await t.ensureVisible(options.at(option));
      await t.tap(options.at(option));
      await settle(t, 2);
    }

    Future<void> next(WidgetTester t) async {
      await t.tap(find.byType(FilledButton));
      await settle(t, 3);
    }

    testWidgets('baştan sona oynanır, yarıda kalınca sürer, ikinci kez '
        'puan vermez', (t) async {
      await prepare(t);
      // 2x bonus açıkken de günlük yarış puanı değişmez.
      BonusService.resetForTesting(
          customEndTime: DateTime.now().add(const Duration(minutes: 5)));
      await show(t, const DailyGame(day: day));
      expect(find.text('Soru 1/10'), findsOneWidget);

      for (var i = 0; i < 4; i++) {
        await answer(t, correct: i != 1);
        // Soru başına tek hak var.
        for (final e in find.byType(GameOptionButton).evaluate()) {
          expect((e.widget as GameOptionButton).onPressed, isNull);
        }
        if (i < 3) await next(t);
      }

      // Cevap görülürken çıkılırsa sıradaki sorudan devam edilir.
      await show(t, const DailyGame(day: day));
      expect(find.text('Soru 5/10'), findsOneWidget);
      for (var i = 4; i < 10; i++) {
        await answer(t, correct: i != 6);
        await next(t);
        expect(t.takeException(), isNull);
      }
      expect(find.byType(DailyResult), findsOneWidget);
      expect(find.text('8/10'), findsOneWidget);
      expect(find.text('400 Puan'), findsOneWidget);
      expect(find.text('Gün serisi: 1'), findsOneWidget);

      await show(t, const DailyGame(day: day));
      expect(find.byType(DailyResult), findsOneWidget);
      expect(find.byType(GameOptionButton), findsNothing);

      final prefs = await SharedPreferences.getInstance();
      final logs = prefs.getStringList('question_logs')!;
      expect(logs.length, 8);
      expect(logs, everyElement(contains('"score_earned":50')));
      expect(logs.where((l) => l.contains('"wrong_count":1')).length, 2);
      BonusService.resetForTesting();
    });

    testWidgets('lobi kartı bugünün durumunu gösterir', (t) async {
      await prepare(t);
      await show(t, Scaffold(body: DailyCard(onTap: () {})));
      expect(find.text('Bugünün 10 sorusu hazır'), findsOneWidget);
      final today = DailyChallengeService.today;
      await DailyChallengeService.recordAnswer(today, 0, true);
      await t.pump();
      expect(find.text('Devam et: 1/10'), findsOneWidget);
      for (var i = 1; i < 10; i++) {
        await DailyChallengeService.recordAnswer(today, i, false);
      }
      await t.pump();
      expect(find.text('Bugün: 1/10 doğru'), findsOneWidget);
      expect(find.byIcon(Icons.local_fire_department_rounded), findsOneWidget);
    });
  });

  testWidgets('lobi kartı ertesi gün uygulamaya dönünce yenilenir', (t) async {
    await prepare(t);
    DailyChallengeService.clock = () => DateTime(2027, 3, 1, 22);
    addTearDown(() => DailyChallengeService.clock = DateTime.now);
    for (var i = 0; i < 10; i++) {
      await DailyChallengeService.recordAnswer('2027-03-01', i, true);
    }
    await show(t, Scaffold(body: DailyCard(onTap: () {})));
    expect(find.text('Bugün: 10/10 doğru'), findsOneWidget);

    // Uygulama arka planda kaldı, sabah yeniden açıldı.
    DailyChallengeService.clock = () => DateTime(2027, 3, 2, 8);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await t.pump();
    expect(find.text('Bugünün 10 sorusu hazır'), findsOneWidget);
    // Supabase'in öne gelince başlattığı sayaçlar testte kalmasın.
    Supabase.instance.client.auth.stopAutoRefresh();
    await t.pump(const Duration(milliseconds: 1));
  });

  testWidgets('küçük telefonda, büyük yazıda ve her dilde taşma olmaz',
      (t) async {
    await prepare(t, size: const Size(320, 568));
    await DailyChallengeService.recordAnswer('2027-01-02', 0, true);
    for (var i = 1; i < 10; i++) {
      await DailyChallengeService.recordAnswer('2027-01-02', i, i.isEven);
    }
    for (final lang in ['de', 'en', 'es', 'fr', 'pt', 'ru', 'tr']) {
      SettingsController.settings.language = lang;
      for (final (name, screen) in [
        ('higherlower', game(GameType.higherlower)),
        ('notneighbor', game(GameType.notneighbor)),
        ('daily', game(GameType.daily)),
        ('result', const DailyGame(day: '2027-01-02')),
        ('card', Scaffold(body: Center(child: DailyCard(onTap: () {})))),
      ]) {
        await show(t, screen, lang: lang, textScale: 1.4);
        if (name == 'higherlower') {
          await t.ensureVisible(find.byType(CompareCard).last);
          await t.tap(find.byType(CompareCard).last);
          await settle(t, 2);
        }
        expect(t.takeException(), isNull, reason: '$name $lang');
      }
    }
    SettingsController.settings.language = 'tr';
  });
}
