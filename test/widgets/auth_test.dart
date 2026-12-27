import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/screens/auth/auth_screen.dart';
import 'package:geogame/services/auth_service.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/widgets/auth_widgets.dart';

void main() {
  Future<void> settle(WidgetTester t, [int rounds = 5]) async {
    for (var i = 0; i < rounds; i++) {
      await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)));
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  /// Tarayıcıyı açmış gibi yapar; gerçek adrese gidilmez.
  Future<void> open(WidgetTester t) async {
    t.view
      ..physicalSize = const Size(360, 760)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockStreamHandler(
      const EventChannel('com.llfbandit.app_links/events'),
      MockStreamHandler.inline(onListen: (_, __) {}),
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (_) async => true,
    );
    await t.runAsync(() async {
      try {
        Supabase.instance;
      } catch (_) {
        await Supabase.initialize(
            url: 'http://localhost', publishableKey: 'test');
      }
    });
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('tr'),
      home: const AuthPage(),
    ));
    await settle(t);
  }

  bool isLoading(WidgetTester t) =>
      t.widget<AuthGoogleButton>(find.byType(AuthGoogleButton)).isLoading;

  Future<void> tapGoogle(WidgetTester t) async {
    await t.ensureVisible(find.byType(AuthGoogleButton));
    await t.tap(find.byType(AuthGoogleButton));
    await settle(t, 2);
    expect(isLoading(t), isTrue);
  }

  testWidgets('tarayıcı kapatılıp dönülünce giriş düğmesi yeniden çalışır',
      (t) async {
    await open(t);
    await tapGoogle(t);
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
    await t.pump(const Duration(seconds: 4));
    expect(isLoading(t), isFalse);
    // Uygulama öne gelince Supabase'in başlattığı yenileme sayacı.
    Supabase.instance.client.auth.stopAutoRefresh();
  });

  testWidgets('giriş hatayla dönerse haber verilir ve yeniden denenebilir',
      (t) async {
    AuthService.initAuthStateListener();
    await open(t);
    await tapGoogle(t);
    // Google sayfasında "İptal"e basılınca Supabase bunu yayınlar.
    Supabase.instance.client.auth
        // ignore: invalid_use_of_internal_member
        .notifyException(const AuthException('access_denied'));
    await settle(t, 2);
    expect(t.takeException(), isNull);
    expect(isLoading(t), isFalse);
    expect(find.text('Giriş yapılamadı.'), findsOneWidget);
  });
}
