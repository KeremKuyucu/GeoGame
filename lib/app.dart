import 'package:flutter/material.dart';

import 'package:geogame/app_routes.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/screens/splash_screen/splash_screen.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/theme/app_theme.dart';

/// GeoGame ana uygulama widget'ı (MaterialApp, Temalar, Yerelleştirme ve Rotalar)
class Geogame extends StatefulWidget {
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  const Geogame({super.key});

  @override
  State<Geogame> createState() => _GeogameState();
}

class _GeogameState extends State<Geogame> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Google girişinden dönüş bağlantısını Supabase işler. Sayfa sanılıp
  /// açılırsa açılış ekranı yeniden çıkar.
  @override
  Future<bool> didPushRouteInformation(RouteInformation route) async =>
      route.uri.host == 'login-callback';

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: Localization.localeNotifier,
      builder: (BuildContext context, Locale locale, _) {
        return ValueListenableBuilder<ThemeMode>(
          valueListenable: SettingsController.themeModeNotifier,
          builder: (BuildContext context, ThemeMode themeMode, _) {
            return MaterialApp(
              scaffoldMessengerKey: Geogame.messengerKey,
              debugShowCheckedModeBanner: false,
              title: 'GeoGame',
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              themeMode: themeMode,
              theme: AppTheme.light,
              darkTheme: AppTheme.dark,
              initialRoute: '/',
              onGenerateRoute: AppRoutes.generateRoute,
              onUnknownRoute: (_) => MaterialPageRoute(
                builder: (context) => const SplashScreen(),
              ),
            );
          },
        );
      },
    );
  }
}
