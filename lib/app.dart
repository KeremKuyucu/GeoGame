import 'package:material_ui/material_ui.dart';

import 'package:geogame/app_routes.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/screens/splash_screen/splash_screen.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/localization_service.dart';

/// GeoGame ana uygulama widget'ı (MaterialApp, Temalar, Yerelleştirme ve Rotalar)
class Geogame extends StatelessWidget {
  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  const Geogame({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: Localization.localeNotifier,
      builder: (BuildContext context, Locale locale, _) {
        return ValueListenableBuilder<ThemeMode>(
          valueListenable: SettingsController.themeModeNotifier,
          builder: (BuildContext context, ThemeMode themeMode, _) {
            return MaterialApp(
              scaffoldMessengerKey: messengerKey,
              debugShowCheckedModeBanner: false,
              title: 'GeoGame',
              locale: locale,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              themeMode: themeMode,
              theme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  brightness: Brightness.light,
                  seedColor: const Color(0xFF6200EE),
                ),
                useMaterial3: true,
              ),
              darkTheme: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  brightness: Brightness.dark,
                  seedColor: const Color(0xFF6200EE),
                ),
                useMaterial3: true,
              ),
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
