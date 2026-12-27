import 'package:flutter/material.dart';

import 'package:geogame/widgets/mainscreen_widgets.dart';
import 'package:geogame/services/auth_service.dart';

import 'package:geogame/screens/mainscreen/main_screen_controller.dart';
import 'package:geogame/theme/app_theme.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late MainScreenController _controller;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller = MainScreenController(context);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isLoggedIn = AuthService.isAuthenticated;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.pink],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(AppRadius.md),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                Icons.sports_esports_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'GEOGAME',
              style: TextStyle(
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                color: isDark ? Colors.white : AppColors.ink,
                fontSize: AppFont.lg,
              ),
            ),
          ],
        ),
        centerTitle: true,
        automaticallyImplyLeading: false,
        // Kartlar kayarken başlık okunur kalsın.
        flexibleSpace: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                _controller.getBackgroundColors(isDark).first,
                _controller
                    .getBackgroundColors(isDark)
                    .first
                    .withValues(alpha: 0),
              ],
              stops: const [0.7, 1.0],
            ),
          ),
          child: const SizedBox.expand(),
        ),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: _controller.getBackgroundColors(isDark),
          ),
        ),
        child: MainScreenGames(
          controller: _controller,
          topPadding: kToolbarHeight + MediaQuery.paddingOf(context).top + 12,
          banner: isLoggedIn
              ? null
              : LoginWarningBanner(
                  onLoginPressed: () async {
                    await Navigator.pushNamed(context, '/auth');
                    if (mounted) setState(() {});
                  },
                ),
        ),
      ),
    );
  }
}
