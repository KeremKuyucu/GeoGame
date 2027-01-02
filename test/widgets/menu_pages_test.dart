import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/screens/auth/auth_screen.dart';
import 'package:geogame/screens/leaderboard/leaderboard.dart';
import 'package:geogame/screens/leaderboard/leaderboard_controller.dart';
import 'package:geogame/screens/mainscreen/main_screen.dart';
import 'package:geogame/screens/profiles/profiles_controller.dart';
import 'package:geogame/screens/settings/settings_screen.dart';
import 'package:geogame/services/game_log_service.dart';
import 'package:geogame/services/last_game_service.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/widgets/borderpath_widgets.dart';
import 'package:geogame/widgets/leaderboard_widgets.dart';
import 'package:geogame/widgets/profile_view_widget.dart';

void main() {
  Future<void> settle(WidgetTester t, [int rounds = 5]) async {
    for (var i = 0; i < rounds; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> signIn(String uid) {
    String part(Map<String, Object> m) =>
        base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
    final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400;
    return Supabase.instance.client.auth.recoverSession(jsonEncode({
      'access_token':
          '${part({'alg': 'none'})}.${part({'exp': exp, 'sub': uid})}.x',
      'token_type': 'bearer',
      'refresh_token': 'x',
      'expires_at': exp,
      'user': {
        'id': uid,
        'aud': 'authenticated',
        'created_at': '2024-01-01T00:00:00Z',
        'app_metadata': <String, Object>{},
        'user_metadata': <String, Object>{},
      },
    }));
  }

  Future<void> open(WidgetTester t, Widget home, {double textScale = 1}) async {
    t.view
      ..physicalSize = const Size(360, 640)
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
      await signIn('me');
    });
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('tr'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ));
    await settle(t);
  }

  Map<String, dynamic> player(int rank, String uid) => {
        'rank': rank,
        'uid': uid,
        'name': 'Oyuncu $rank',
        'avatar_url': '',
        'total_score': 10000 - rank,
      };

  Finder inBar(String text) => find.descendant(
      of: find.byType(LeaderboardOwnRankBar), matching: find.text(text));

  group('Sıralama: kendi sıran', () {
    tearDown(() {
      LeaderboardController.debugUsers = null;
      LeaderboardController.debugOwnEntry = null;
    });

    testWidgets('ilk 100 içindeyken listedeki sıra gösterilir', (t) async {
      LeaderboardController.debugUsers = [
        for (var i = 1; i <= 50; i++) player(i, i == 37 ? 'me' : '$i'),
      ];
      await open(t, const Leaderboard());
      expect(inBar('#37'), findsOneWidget);
      expect(inBar('9.963 Puan'), findsOneWidget);
      // Puan satırın sağ ucunda durur.
      expect(
        t.getRect(find.byType(LeaderboardOwnRankBar)).right -
            t.getRect(inBar('9.963 Puan')).right,
        lessThan(40),
      );
    });

    testWidgets('ilk 100 dışındayken ayrıca çekilen sıra gösterilir',
        (t) async {
      LeaderboardController.debugUsers = [
        for (var i = 1; i <= 100; i++) player(i, '$i'),
      ];
      LeaderboardController.debugOwnEntry = player(1342, 'me');
      await open(t, const Leaderboard());
      expect(inBar('#1342'), findsOneWidget);
    });

    testWidgets('sırası olmayana veya başka hesaba ait satır gösterilmez',
        (t) async {
      LeaderboardController.debugUsers = [
        for (var i = 1; i <= 10; i++) player(i, '$i'),
      ];
      LeaderboardController.debugOwnEntry = player(200, 'baskasi');
      await open(t, const Leaderboard());
      expect(find.byType(LeaderboardOwnRankBar), findsNothing);
    });

    testWidgets('son oyuncu sabit satırın altında kalmaz', (t) async {
      LeaderboardController.debugUsers = [
        for (var i = 1; i <= 20; i++) player(i, i == 5 ? 'me' : '$i'),
      ];
      await open(t, const Leaderboard());
      await t.drag(find.byType(CustomScrollView), const Offset(0, -5000));
      await settle(t);
      final last = t.getRect(find.byType(LeaderboardUserCard).last);
      final bar = t.getRect(find.byType(LeaderboardOwnRankBar));
      expect(last.bottom, lessThanOrEqualTo(bar.top));
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('Sıralama: emojiyle başlayan adın baş harfi bozulmaz', (t) async {
    addTearDown(() => LeaderboardController.debugUsers = null);
    LeaderboardController.debugUsers = [
      for (var i = 1; i <= 5; i++) {...player(i, '$i'), 'name': '🦊 Tilki'},
    ];
    await open(t, const Leaderboard());
    expect(t.takeException(), isNull);
    expect(find.text('🦊'), findsNWidgets(5));
  });

  testWidgets('Profil: doğru ve yanlış sayıları dokununca açılır', (t) async {
    await open(
      t,
      const Scaffold(
        body: ProfileViewWidget(
          name: 'GeoGame',
          avatarUrl: '',
          totalScore: 2100,
          stats: {'score_flag': 2100, 'flag_correct': 58, 'flag_wrong': 9},
          isOwnProfile: false,
        ),
      ),
    );
    expect(find.text('Doğru: 58'), findsNothing);
    expect(find.text('%87'), findsOneWidget);

    final row = find.text('Bayrak Avı');
    await t.ensureVisible(row);
    await t.tap(row);
    await settle(t);
    expect(find.text('Doğru: 58'), findsOneWidget);
    expect(find.text('Yanlış: 9'), findsOneWidget);

    await t.tap(row);
    await settle(t);
    expect(find.text('Doğru: 58'), findsNothing);
  });

  testWidgets('Profil: kaydırmayı ağırlaştıran bulanıklık yok, açık satır kalır',
      (t) async {
    await open(
      t,
      const Scaffold(
        body: ProfileViewWidget(
          name: 'GeoGame',
          avatarUrl: '',
          totalScore: 2100,
          stats: {
            'flag_correct': 58,
            'flag_wrong': 9,
            'country_stats': {
              'TUR': {'score': 10, 'correct': 3, 'wrong': 1},
            },
          },
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing);
    await t.ensureVisible(find.text('Bayrak Avı'));
    await t.tap(find.text('Bayrak Avı'));
    await settle(t);
    expect(find.text('Doğru: 58'), findsOneWidget);

    // Sekme değişip dönünce satır açık kalır.
    await t.ensureVisible(find.byIcon(Icons.public_rounded).last);
    await t.tap(find.byIcon(Icons.public_rounded).last);
    await settle(t);
    expect(find.text('Doğru: 58'), findsNothing);
    expect(find.byType(BackdropFilter), findsNothing);
    await t.tap(find.byIcon(Icons.sports_esports_rounded));
    await settle(t);
    expect(find.text('Doğru: 58'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  group('Lobi: başarı bilgisi', () {
    setUp(() => LastGameService.notifier.value = GameType.flag);
    tearDown(() {
      LastGameService.notifier.value = null;
      ProfilesController.debugSetStats({});
    });

    const stats = {
      'flag_correct': 58,
      'flag_wrong': 9,
      'capital_correct': 1,
      'capital_wrong': 1,
      'distance_correct': 0,
      'distance_wrong': 0,
    };

    testWidgets('yalnızca oynanan modlarda görünür', (t) async {
      await open(t, const MainScreen());
      expect(find.textContaining('Başarı'), findsNothing);

      // İstatistik sonradan gelince kartlar kendiliğinden güncellenir.
      ProfilesController.debugSetStats(stats);
      await settle(t);
      expect(find.textContaining('· %87 Başarı'), findsOneWidget);
      expect(find.text('%50 Başarı', skipOffstage: false), findsOneWidget);
      expect(find.textContaining('Başarı', skipOffstage: false),
          findsNWidgets(2));
    });

    testWidgets('başka hesabın bilgisi gösterilmez', (t) async {
      await open(t, const MainScreen());
      ProfilesController.debugSetStats(stats);
      expect(ProfilesController.accuracyOf(GameType.flag), isNotNull);
      await t.runAsync(() => signIn('baskasi'));
      expect(ProfilesController.accuracyOf(GameType.flag), isNull);
    });
  });

  testWidgets('Sınır Yolu tebrik penceresi büyük yazıda taşmaz', (t) async {
    var menu = 0;
    var again = 0;
    await open(
      t,
      BorderPathVictoryDialog(
        score: 80,
        performance: '⭐ Harika!',
        movesCount: 7,
        optimalPathLength: 5,
        onMainMenu: () => menu++,
        onNewGame: () => again++,
      ),
      textScale: 1.5,
    );
    expect(t.takeException(), isNull);
    for (final label in ['Ana Menü', 'Yeni Oyun']) {
      await t.ensureVisible(find.text(label));
      await t.pump();
      await t.tap(find.text(label));
    }
    expect((menu, again), (1, 1));
  });

  testWidgets('Menü sayfaları büyük yazıda taşmaz', (t) async {
    LeaderboardController.debugUsers = [
      for (var i = 1; i <= 10; i++) player(i, i == 5 ? 'me' : '$i'),
    ];
    addTearDown(() => LeaderboardController.debugUsers = null);
    await open(t, const Leaderboard(), textScale: 1.5);
    expect(t.takeException(), isNull);
    await open(
      t,
      const Scaffold(
        body: ProfileViewWidget(
          name: 'GeoGame',
          avatarUrl: '',
          totalScore: 123456,
          stats: {'score_flag': 21000, 'flag_correct': 58, 'flag_wrong': 9},
        ),
      ),
      textScale: 1.5,
    );
    expect(t.takeException(), isNull);
    await open(t, const AuthPage(), textScale: 1.5);
    expect(t.takeException(), isNull);
    LastGameService.notifier.value = GameType.findmap;
    addTearDown(() => LastGameService.notifier.value = null);
    await open(t, const MainScreen(), textScale: 1.5);
    ProfilesController.debugSetStats({
      for (final g in GameType.values) ...{
        '${g.key}_correct': 58,
        '${g.key}_wrong': 9,
      },
    });
    await settle(t);
    expect(t.takeException(), isNull);
    await open(t, const SettingsPage(), textScale: 1.5);
    expect(t.takeException(), isNull);
    await t.scrollUntilVisible(find.text('Kıta Seçenekleri'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(t.takeException(), isNull);
  });
}
