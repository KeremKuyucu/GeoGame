// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
// Mağaza görselleri için uygulamanın GERÇEK ekranlarını çeker.
//
//   flutter test tool/store/capture_test.dart
//
// Telefon veya emülatör gerekmez; görüntülerde durum çubuğu, reklam ve
// kullanıcı verisi bulunmaz. Çıktı: build/store/shots/<dil>/*.png ve rects_*.json
// Diller:  --dart-define=LANGS=tr,en
// Sahneler: --dart-define=SCENES=lobby,intro,quiz,geo,profile
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/app.dart';
import 'package:geogame/app_routes.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/border_path_data.dart';
import 'package:geogame/models/game/game_button.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/models/user_profile.dart';
import 'package:geogame/screens/games/borderpath/borderpath_screen.dart';
import 'package:geogame/screens/games/distance/distance_screen.dart';
import 'package:geogame/screens/leaderboard/leaderboard.dart';
import 'package:geogame/screens/leaderboard/leaderboard_controller.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/auth_service.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/geojson_service.dart';
import 'package:geogame/services/last_game_service.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/widgets/borderline_widgets.dart';
import 'package:geogame/widgets/borderpath_widgets.dart';
import 'package:geogame/widgets/distance_widgets.dart';
import 'package:geogame/widgets/flag_loader.dart';
import 'package:geogame/widgets/game_card.dart';
import 'package:geogame/widgets/game_intro_screen.dart';
import 'package:geogame/widgets/game_widgets.dart';
import 'package:geogame/screens/profiles/profiles_controller.dart';

const _langs = String.fromEnvironment('LANGS', defaultValue: 'tr,en');
const _scenes = String.fromEnvironment('SCENES',
    defaultValue: 'lobby,intro,quiz,geo,profile');
const _size = Size(400, 860);
const _ratio = 3.0;
final _root = GlobalKey();
final _rects = <String, Map<String, List<List<double>>>>{};

Future<void> _loadFonts() async {
  final flutter = Platform.environment['FLUTTER_ROOT']!;
  final dir = '$flutter/bin/cache/artifacts/material_fonts';
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('$dir/$name').readAsBytes());
  final roboto = FontLoader('Roboto');
  for (final w in ['regular', 'medium', 'bold', 'black']) {
    roboto.addFont(read('roboto-$w.ttf'));
  }
  await roboto.load();
  await (FontLoader('Nunito')
        ..addFont(File('assets/fonts/Nunito.ttf')
            .readAsBytes()
            .then(ByteData.sublistView)))
      .load();
  await (FontLoader('MaterialIcons')
        ..addFont(read('materialicons-regular.otf')))
      .load();
}

Country _c(String iso3) => Country.all.firstWhere((c) => c.iso3 == iso3);

Widget _app(Widget home, {bool dark = false}) => RepaintBoundary(
      key: _root,
      child: MaterialApp(
        scaffoldMessengerKey: Geogame.messengerKey,
        debugShowCheckedModeBanner: false,
        locale: Localization.currentLocale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: dark ? AppTheme.dark : AppTheme.light,
        home: home,
      ),
    );

/// Lobi, giriş uyarısı olmadan görünsün diye yerel ve sahte bir oturum açar.
/// Sunucuya hiçbir şey gönderilmez.
Future<void> _fakeSignIn() async {
  String part(Map<String, Object> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400;
  final token = '${part({'alg': 'none'})}.${part({'exp': exp, 'sub': 'x'})}.x';
  await Supabase.instance.client.auth.recoverSession(jsonEncode({
    'access_token': token,
    'token_type': 'bearer',
    'refresh_token': 'x',
    'expires_at': exp,
    'user': {
      'id': 'x',
      'aud': 'authenticated',
      'created_at': '2024-01-01T00:00:00Z',
      'app_metadata': <String, Object>{},
      'user_metadata': <String, Object>{},
    },
  }));
}

/// Asset, GeoJSON ve görsel yüklemeleri gerçek zamanlıdır; sahte saatle
/// ilerleyen testte tamamlanmaları için gerçek süre tanınır.
Future<void> _settle(WidgetTester t, {int rounds = 6}) async {
  for (var i = 0; i < rounds; i++) {
    await t
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await t.pump(const Duration(milliseconds: 250));
  }
}

Future<void> _show(WidgetTester t, Widget w, {bool dark = false}) async {
  SettingsController.settings.themeMode = dark ? 'dark' : 'light';
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(_app(w, dark: dark));
  await _settle(t);
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
    for (final m in gameMetadataList) {
      await precacheImage(AssetImage(m.img), _root.currentContext!);
    }
  });
  await _settle(t, rounds: 3);
}

Future<void> _shoot(WidgetTester t, String name,
    [Map<String, Finder> parts = const {}]) async {
  final lang = Localization.currentLanguage;
  await t.runAsync(() async {
    final boundary =
        _root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: _ratio);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('build/store/shots/$lang/$name.png');
    await file.create(recursive: true);
    await file.writeAsBytes(png!.buffer.asUint8List());
    image.dispose();
  });
  _rects[name] = {
    for (final p in parts.entries)
      p.key: [
        for (final e in p.value.evaluate())
          () {
            final box = e.renderObject! as RenderBox;
            final r = box.localToGlobal(Offset.zero) & box.size;
            return [r.left, r.top, r.width, r.height]
                .map((v) => v * _ratio)
                .toList();
          }(),
      ],
  };
}

/// Skoru, hedefi ve şıkları elle kurar; her çekim aynı çıkar.
void _stage(GameType type, String target,
    {List<String> options = const [], int correct = -1, int wrong = -1}) {
  Country.targetCountry = _c(target);
  final buttons = GameButton.createButtons(options.map(_c).toList());
  if (correct >= 0) buttons[correct].state = AnswerState.correct;
  if (wrong >= 0) buttons[wrong].state = AnswerState.wrong;
  GameService.debugSetButtons(buttons);
  GameSession.current
    ..totalScore = 640
    ..correctCount = 14
    ..wrongCount = 3
    ..streak = 6
    ..revision.value += 1;
}

/// Ekranı açar, sonra rastgele gelen soruyu sahnelenenle değiştirir.
Future<void> _game(
    WidgetTester t, GameType type, String target, List<String> options,
    {int correct = -1, int wrong = -1, bool dark = false}) async {
  final route = AppRoutes.routes[GameMetadata.of(type).route]!;
  await _show(t, Builder(builder: route), dark: dark);
  _stage(type, target, options: options, correct: correct, wrong: wrong);
  final state = t.state(find.byWidgetPredicate(
      (w) => w is StatefulWidget && '${w.runtimeType}'.endsWith('Game')));
  state.setState(() {});
  await _settle(t);
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await _settle(t, rounds: 3);
}

final _options = find.byType(GameOptionButton);
final _score = find.byType(GameScoreBar);

/// Lobi kartları ve profil aynı örnek istatistiği gösterir.
void _sampleStats() {
  // Mod satırları ile toplamlar birbirini tutar.
  ProfilesController.debugSetStats({
    'total_score': 9870,
    'total_correct': 280,
    'total_wrong': 126,
    'country_stats': {
      for (final c in Country.all.take(84))
        c.iso3: {'correct': 3, 'wrong': 1, 'score': 130},
    },
    for (final (i, g) in GameType.values.indexed) ...{
      'score_${g.key}': 2100 - i * 230,
      '${g.key}_correct': 58 - i * 6,
      '${g.key}_wrong': 9 + i * 3,
    },
  });
}

Future<void> _lobby(WidgetTester t) async {
  _sampleStats();
  LastGameService.notifier.value = GameType.flag;
  AuthService.user = UserProfile(name: 'GeoGame', avatarUrl: '');
  for (final dark in [false, true]) {
    await _show(t, Builder(builder: AppRoutes.routes['/home']!), dark: dark);
    await _shoot(
        t, dark ? 'lobby_dark' : 'lobby', {'cards': find.byType(GameCard)});
  }
}

Future<void> _intro(WidgetTester t) async {
  for (final m in gameMetadataList) {
    await _show(t, GameIntroScreen(metadata: m, onStart: () {}));
    await _shoot(t, 'intro_${m.type.key}');
  }
  await _show(t,
      GameIntroScreen(metadata: GameMetadata.of(GameType.flag), onStart: () {}),
      dark: true);
  await _shoot(t, 'intro_flag_dark');
}

Future<void> _quiz(WidgetTester t) async {
  await _game(t, GameType.flag, 'BRA', ['ARG', 'BRA', 'COL', 'PRT'],
      correct: 1);
  await _shoot(t, 'flag', {
    'options': _options,
    'score': _score,
    'flag': find.descendant(
        of: find.byType(FittedBox), matching: find.byType(ClipRRect)),
  });
  await _game(t, GameType.flag, 'BRA', ['ARG', 'BRA', 'COL', 'PRT'],
      dark: true, wrong: 0);
  await _shoot(t, 'flag_dark', {'options': _options, 'score': _score});
  await _game(t, GameType.coatofarms, 'ESP', ['PRT', 'ESP', 'ITA', 'HRV'],
      correct: 1);
  await _shoot(t, 'coatofarms', {'options': _options, 'score': _score});
  for (final dark in [false, true]) {
    await _game(t, GameType.capital, 'JPN', ['KOR', 'CHN', 'JPN', 'VNM'],
        dark: dark);
    await _shoot(t, dark ? 'capital_dark' : 'capital',
        {'options': _options, 'score': _score});
  }
}

Future<void> _geo(WidgetTester t) async {
  // Sınır hattı: şekil gelecekten okunduğu için önce hedef kurulur
  await _show(t, Builder(builder: AppRoutes.routes['/game/borderline']!));
  _stage(GameType.borderline, 'ITA',
      options: ['GRC', 'NOR', 'ITA', 'HRV'], correct: 2);
  final map =
      t.widget<BorderLineMapContainer>(find.byType(BorderLineMapContainer));
  map.controller.countryShapePathFuture = GeoJsonService.loadCountryPath('ITA');
  t
      .state(
          find.byWidgetPredicate((w) => '${w.runtimeType}' == 'BorderLineGame'))
      .setState(() {});
  await _settle(t);
  await _shoot(t, 'borderline', {
    'options': _options,
    'score': _score,
    'map': find.byType(BorderLineMapContainer),
  });

  // Mesafe: hedef Japonya, gittikçe yaklaşan tahminler
  await _show(t, const DistanceGame());
  _stage(GameType.distance, 'JPN');
  final distance = t
      .widget<DistanceInputDashboard>(find.byType(DistanceInputDashboard))
      .controller;
  for (final iso in ['BRA', 'TUR', 'IND', 'MNG', 'KOR']) {
    final guess = await t.runAsync(() => GameService.processDistanceGuess(
        _c(iso).getLocalizedName(Localization.currentLanguage)));
    distance.addGuess(guess!);
  }
  _stage(GameType.distance, 'JPN');
  t.state(find.byType(DistanceGame)).setState(() {});
  await _settle(t);
  await _shoot(t, 'distance',
      {'guesses': find.byType(DistanceGuessCard), 'score': _score});

  // Sınır Yolu: Türkiye'den Almanya'ya, yolun ortasında
  await _show(t, const BorderPathGame());
  final path =
      t.widget<BorderPathMapArea>(find.byType(BorderPathMapArea)).controller;
  await t.runAsync(() async {
    await path.loadLevel(BorderPathGameData(
      startCountry: _c('TUR'),
      targetCountry: _c('DEU'),
      optimalPathLength: 5,
    ));
    for (final iso in ['BGR', 'SRB', 'HUN']) {
      path.selectCountry(_c(iso));
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  });
  _stage(GameType.borderpath, 'DEU');
  t.state(find.byType(BorderPathGame)).setState(() {});
  await _settle(t);
  await _shoot(t, 'borderpath', {
    'header': find.byType(BorderPathHeader),
    'map': find.byType(BorderPathMapArea),
    'neighbors': find.byType(BorderPathNeighborsSection),
    'score': _score,
  });

  // Haritada Bul
  await _show(t, Builder(builder: AppRoutes.routes['/game/findmap']!));
  await _settle(t, rounds: 20);
  final findmap = (t.state(
          find.byWidgetPredicate((w) => '${w.runtimeType}' == 'FindMapGame'))
      as dynamic);
  findmap.debugStage(_c('EGY'));
  _stage(GameType.findmap, 'EGY');
  await _settle(t);
  await _shoot(t, 'findmap', {'score': _score});
}

Future<void> _profile(WidgetTester t) async {
  _sampleStats();
  await _show(t, Builder(builder: AppRoutes.routes['/profile']!));
  await _shoot(t, 'profile');

  // Gerçek oyuncu adı ve fotoğrafı hiçbir görselde kullanılmaz.
  LeaderboardController.debugUsers = [
    for (var i = 0; i < 24; i++)
      {
        'rank': i + 1,
        // 'x' sahte oturumdaki oyuncu; kendi sırası altta görünür.
        'uid': i == 16 ? 'x' : '$i',
        'name': '${Localization.current.leaderboardPlayer} ${i + 1}',
        'avatar_url': '',
        'total_score': 9800 - i * 370,
      },
  ];
  for (final dark in [false, true]) {
    await _show(t, const Leaderboard(), dark: dark);
    await _shoot(t, dark ? 'leaderboard_dark' : 'leaderboard');
  }
  await _show(t, Builder(builder: AppRoutes.routes['/settings']!));
  await _shoot(t, 'settings');
}

void main() {
  testWidgets('mağaza ekranları', (t) async {
    debugDisableShadows = false;
    t.view
      ..padding = const FakeViewPadding(top: 30 * _ratio)
      ..viewPadding = const FakeViewPadding(top: 30 * _ratio)
      ..physicalSize = _size * _ratio
      ..devicePixelRatio = _ratio;
    addTearDown(t.view.reset);

    SharedPreferences.setMockInitialValues({});
    final version = RegExp(r'^version: (.+)\+(.+)$', multiLine: true)
        .firstMatch(File('pubspec.yaml').readAsStringSync().replaceAll('\r', ''))!;
    PackageInfo.setMockInitialValues(
      appName: 'GeoGame',
      packageName: 'com.keremkuyucu.geogame',
      version: version[1]!,
      buildNumber: version[2]!,
      buildSignature: '',
    );
    t.binding.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('com.llfbandit.app_links/events'),
      MockStreamHandler.inline(onListen: (_, __) {}),
    );
    await t.runAsync(() async {
      await _loadFonts();
      await Supabase.initialize(
          url: 'http://localhost', publishableKey: 'capture');
      await _fakeSignIn();
      await Country.loadCountries(SettingsController.gameFilter);
      await FlagLoader.checkFlagAsset('tr');
    });

    for (final lang in _langs.split(',')) {
      SettingsController.settings.language = lang;
      Localization.localeNotifier.value = Locale(lang);
      final scenes = {
        'lobby': _lobby,
        'intro': _intro,
        'quiz': _quiz,
        'geo': _geo,
        'profile': _profile,
      };
      for (final scene in _scenes.split(',')) {
        _rects.clear();
        await scenes[scene]!(t);
        File('build/store/shots/$lang/rects_$scene.json')
            .writeAsStringSync(jsonEncode(_rects));
      }
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
    debugDisableShadows = true;
  }, timeout: const Timeout(Duration(minutes: 3)));
}
