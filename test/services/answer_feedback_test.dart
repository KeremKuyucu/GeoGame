import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/game_button.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/last_game_service.dart';
import 'package:geogame/theme/game_palette.dart';
import 'package:geogame/widgets/game_widgets.dart';

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return ((la > lb ? la : lb) + 0.05) / ((la > lb ? lb : la) + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Seri', () {
    late GameSession session;
    setUp(() => session = GameSession()..reset(startScore: 50, minScore: 20));

    test('ilk denemede bilinen sorularla artar', () {
      for (var i = 0; i < 3; i++) {
        session.submitCorrect();
        session.startNewQuestion();
      }
      expect(session.streak, 3);
    });

    test('yanlış cevap sıfırlar, düzeltilen soru seriyi başlatmaz', () {
      session.submitCorrect();
      session.startNewQuestion();
      session.submitWrong();
      expect(session.streak, 0);
      session.submitCorrect();
      expect(session.streak, 0);
    });

    test('pas sıfırlar', () {
      session.submitCorrect();
      session.submitPass();
      expect(session.streak, 0);
    });

    test('her değişiklik skor çubuğunu uyarır', () {
      var notified = 0;
      session.revision.addListener(() => notified++);
      session.submitWrong();
      session.submitCorrect();
      session.submitPass();
      expect(notified, 3);
    });
  });

  group('Şıkların sonucu', () {
    Future<void> prepare() async {
      SettingsController.gameFilter.isButtonMode = true;
      await Country.loadCountries(SettingsController.gameFilter);
      await GameService.initializeGame(GameType.flag);
    }

    int indexOfAnswer({required bool correct}) => [0, 1, 2, 3].firstWhere((i) =>
        (GameService.buttonAt(i).country.iso3 == Country.targetCountry.iso3) ==
        correct);

    testWidgets('yanlış şık kırmızı olur, soru değişmez', (t) async {
      await t.runAsync(prepare);
      final target = Country.targetCountry;
      final wrong = indexOfAnswer(correct: false);

      await t.runAsync(() => GameService.checkStandardAnswer(
          GameService.buttonAt(wrong).country.iso3, GameType.flag, wrong));

      expect(GameService.buttonAt(wrong).state, AnswerState.wrong);
      expect(Country.targetCountry, same(target));
    });

    testWidgets('doğru şık yeşil kalır, ikinci dokunuş sayılmaz', (t) async {
      await t.runAsync(() async {
        await prepare();
        final index = indexOfAnswer(correct: true);
        final button = GameService.buttonAt(index);
        final first = GameService.checkStandardAnswer(
            button.country.iso3, GameType.flag, index);
        expect(button.state, AnswerState.correct);

        final other = indexOfAnswer(correct: false);
        await GameService.checkStandardAnswer(
            GameService.buttonAt(other).country.iso3, GameType.flag, other);
        expect(GameSession.current.wrongCount, 0);

        expect(await first, isTrue);
        expect(GameSession.current.correctCount, 1);
        expect(GameService.buttonAt(0).state, AnswerState.idle);
      });
    });

    testWidgets('beklerken başka oyun açılırsa onun sorusu değişmez',
        (t) async {
      await t.runAsync(() async {
        await prepare();
        final index = indexOfAnswer(correct: true);
        final pending = GameService.checkStandardAnswer(
            Country.targetCountry.iso3, GameType.flag, index);

        await GameService.initializeGame(GameType.capital);
        final target = Country.targetCountry;
        expect(await pending, isFalse);
        expect(Country.targetCountry, same(target));

        // Yeni oyun kilitli kalmamalı.
        final wrong = indexOfAnswer(correct: false);
        await GameService.checkStandardAnswer(
            GameService.buttonAt(wrong).country.iso3, GameType.capital, wrong);
        expect(GameSession.current.wrongCount, 1);
      });
    });
  });

  testWidgets('cevaplanan şık yeniden basılamaz', (t) async {
    final button = GameButton(country: Country.empty());
    var taps = 0;
    Widget build() => MaterialApp(
          home: Scaffold(
            body: GameOptionButton(
              button: button,
              palette: GamePalette.of(GameType.flag, isDark: false),
              onPressed: () => taps++,
            ),
          ),
        );
    await t.pumpWidget(build());
    await t.tap(find.byType(GameOptionButton));
    button.state = AnswerState.wrong;
    await t.pumpWidget(build());
    await t.pumpAndSettle();
    await t.tap(find.byType(GameOptionButton));

    expect(taps, 1);
    expect(find.byIcon(Icons.cancel_rounded), findsOneWidget);
  });

  test('oyun paletlerinde metin okunur', () {
    for (final type in GameType.values) {
      for (final isDark in [false, true]) {
        final p = GamePalette.of(type, isDark: isDark);
        final reason = '${type.key} isDark=$isDark';
        expect(_contrast(p.text, p.card), greaterThan(7), reason: reason);
        expect(_contrast(Color.alphaBlend(p.textMuted, p.card), p.card),
            greaterThan(4.5),
            reason: reason);
        expect(_contrast(p.accent, p.card), greaterThan(4.5), reason: reason);
        expect(_contrast(Colors.white, p.base), greaterThan(4.5),
            reason: reason);
      }
    }
  });

  group('Son oyun', () {
    test('kaydedilip geri yüklenir', () async {
      await LastGameService.remember(GameType.borderpath);
      LastGameService.notifier.value = null;
      await LastGameService.load();
      expect(LastGameService.notifier.value, GameType.borderpath);
    });

    test('günün modu sırayla her oyunu bir kez seçer, yarışı seçmez', () {
      final round = {
        for (var d = 1; d <= LastGameService.modes.length; d++)
          LastGameService.modeOfTheDay(DateTime(2027, 3, 25 + d)),
      };
      expect(round, LastGameService.modes.toSet());
      expect(round, isNot(contains(GameType.daily)));
    });

    test('günlük yarış öne çıkan karta geçmez', () async {
      await LastGameService.remember(GameType.flag);
      await LastGameService.remember(GameType.daily);
      expect(LastGameService.notifier.value, GameType.flag);
    });
  });
}
