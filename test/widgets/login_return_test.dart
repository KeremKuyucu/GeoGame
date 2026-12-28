import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/app.dart';
import 'package:geogame/screens/auth/auth_screen.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/screens/splash_screen/splash_screen.dart';
import 'package:geogame/services/auth_service.dart';
import 'package:geogame/services/localization_service.dart';

import '../helpers/game_harness.dart';

void main() {
  testWidgets('Google sayfasından dönünce açılış ekranı yeniden çıkmaz',
      (t) async {
    t.view
      ..physicalSize = const Size(360, 760)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    SettingsController.settings.telemetryEnabled = false;
    Localization.localeNotifier.value = const Locale('en');
    t.binding.defaultBinaryMessenger.setMockStreamHandler(
      const EventChannel('com.llfbandit.app_links/events'),
      MockStreamHandler.inline(onListen: (_, __) {}),
    );
    await t.runAsync(() async {
      await loadRealFonts();
      await Supabase.initialize(
          url: 'http://localhost', publishableKey: 'test');
    });
    await t.pumpWidget(const Geogame());
    expect(find.byType(SplashScreen), findsOneWidget);
    await settle(t, 10);
    expect(find.byType(SplashScreen), findsNothing);

    t.state<NavigatorState>(find.byType(Navigator)).pushNamed('/auth');
    await settle(t);
    expect(find.byType(AuthPage), findsOneWidget);

    // Android, uygulamaya dönüş bağlantısını Flutter'a böyle iletir.
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      SystemChannels.navigation.codec.encodeMethodCall(
        MethodCall('pushRouteInformation', {
          'location': '${AuthService.redirectUrl}?code=test',
          'state': null,
        }),
      ),
      (_) {},
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(AuthPage), findsOneWidget);
    await settle(t);
  });
}
