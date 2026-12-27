import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/widgets/feedback_dialog.dart';

void main() {
  /// `feedbacks` tablosuna giden istekler ve onlara verilecek cevap.
  final sent = <Map<String, dynamic>>[];
  late Future<http.Response> Function() respond;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockStreamHandler(
          const EventChannel('com.llfbandit.app_links/events'),
          MockStreamHandler.inline(onListen: (_, __) {}),
        );
    SharedPreferences.setMockInitialValues({});
    PackageInfo.setMockInitialValues(
      appName: 'GeoGame',
      packageName: 'geogame',
      version: '9.8.7',
      buildNumber: '65',
      buildSignature: '',
    );
    await Supabase.initialize(
      url: 'http://localhost',
      publishableKey: 'test',
      httpClient: MockClient((request) async {
        if (!request.url.path.endsWith('/feedbacks')) {
          return http.Response('{}', 200, request: request);
        }
        sent.add(jsonDecode(request.body) as Map<String, dynamic>);
        final response = await respond();
        return http.Response(response.body, response.statusCode,
            request: request);
      }),
    );
  });

  setUp(() {
    sent.clear();
    respond = () async => http.Response('', 201);
    SettingsController.settings = AppSettings()..telemetryEnabled = false;
    Localization.localeNotifier.value = const Locale('tr');
  });

  Future<void> signIn() {
    String part(Map<String, Object> m) =>
        base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
    final exp = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 86400;
    return Supabase.instance.client.auth.recoverSession(jsonEncode({
      'access_token':
          '${part({'alg': 'none'})}.${part({'exp': exp, 'sub': 'me'})}.x',
      'token_type': 'bearer',
      'refresh_token': 'x',
      'expires_at': exp,
      'user': {
        'id': 'me',
        'aud': 'authenticated',
        'created_at': '2024-01-01T00:00:00Z',
        'app_metadata': <String, Object>{},
        'user_metadata': <String, Object>{},
      },
    }));
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 5; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  /// Ayarlardaki satıra dokunulmuş gibi formu açar.
  Future<void> open(
    WidgetTester t, {
    bool signedIn = true,
    Locale locale = const Locale('tr'),
    ThemeData? theme,
    double textScale = 1,
    double keyboard = 0,
  }) async {
    t.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1
      ..viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(t.view.reset);
    await t.runAsync(() => signedIn
        ? signIn()
        : Supabase.instance.client.auth.signOut(scope: SignOutScope.local));

    await t.pumpWidget(MaterialApp(
      theme: theme ?? AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      routes: {'/auth': (_) => const Scaffold(body: Text('AUTH'))},
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => SettingsController().showFeedbackDialog(context),
            child: const Text('AÇ'),
          ),
        ),
      ),
    ));
    await t.tap(find.text('AÇ'));
    await settle(t);
  }

  Future<void> fill(WidgetTester t) async {
    await t.enterText(find.byType(TextField).first, 'Harita');
    await t.enterText(find.byType(TextField).last, 'Harita dondu');
  }

  testWidgets('giriş yapmamış kullanıcıya form açılmaz, giriş önerilir',
      (t) async {
    await open(t, signedIn: false);
    expect(find.byType(FeedbackDialog), findsNothing);
    expect(find.text('Lütfen önce giriş yapın.'), findsOneWidget);

    await t.tap(find.byType(SnackBarAction));
    await settle(t);
    expect(find.text('AUTH'), findsOneWidget);
  });

  testWidgets('dışarı dokunmak formu kapatmaz', (t) async {
    await open(t);
    await fill(t);
    await t.tapAt(const Offset(5, 5));
    await settle(t);
    expect(find.text('Harita dondu'), findsOneWidget);
  });

  testWidgets('boş alanlar kendi altında uyarılır, yazınca uyarı kalkar',
      (t) async {
    await open(t);
    await t.tap(find.text('Gönder'));
    await settle(t);
    expect(find.text('Bu alan zorunludur'), findsNWidgets(2));
    expect(sent, isEmpty);

    await t.enterText(find.byType(TextField).first, 'Harita');
    await settle(t);
    expect(find.text('Bu alan zorunludur'), findsOneWidget);
  });

  testWidgets('öneri, tür ve cihaz bilgisiyle gönderilir', (t) async {
    await open(t);
    await t.tap(find.text('Öneri'));
    await settle(t);
    expect(find.text('Aklındaki fikri anlat'), findsOneWidget);

    await fill(t);
    await t.tap(find.text('Gönder'));
    await settle(t);

    expect(sent, hasLength(1));
    expect(sent.single['sebep'], '[Öneri] Harita');
    expect(sent.single['user_id'], 'me');
    expect(
      sent.single['message'],
      'Harita dondu\n\n---\n'
      'Sürüm: 9.8.7+65\nPlatform: android\nDil: tr',
    );
    expect(find.byType(FeedbackDialog), findsNothing);
    expect(find.text('Geri bildiriminiz iletildi.'), findsOneWidget);
  });

  testWidgets('gönderilemezse yazılanlar formda kalır', (t) async {
    respond = () async => http.Response('{"message":"x"}', 400);
    await open(t);
    await fill(t);
    await t.tap(find.text('Gönder'));
    await settle(t);
    expect(find.textContaining('iletilemedi'), findsOneWidget);

    await t.tap(find.byType(FilledButton).last);
    await settle(t);
    expect(find.text('Harita dondu'), findsOneWidget);
    expect(find.text('Gönder'), findsOneWidget);
  });

  testWidgets('gönderim sürerken geri tuşu formu kapatmaz', (t) async {
    final pending = Completer<http.Response>();
    respond = () => pending.future;
    await open(t);
    await fill(t);
    await t.tap(find.text('Gönder'));
    await settle(t);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.byType(FeedbackDialog), findsOneWidget);

    pending.complete(http.Response('', 201));
    await settle(t);
    expect(find.byType(FeedbackDialog), findsNothing);
  });

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets('küçük ekranda klavye ve büyük yazıyla taşmaz: $locale',
        (t) async {
      await open(t, locale: locale, textScale: 1.6, keyboard: 280);
      expect(t.takeException(), isNull);
      // Gönder düğmesi klavyenin üstünde kalır.
      expect(t.getRect(find.byType(FilledButton)).bottom, lessThan(360));
    });
  }
}
