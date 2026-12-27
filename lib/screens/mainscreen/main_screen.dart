import 'package:flutter/material.dart';

import 'package:geogame/widgets/mainscreen_widgets.dart';
import 'package:geogame/services/auth_service.dart';

import 'package:geogame/screens/mainscreen/main_screen_controller.dart';
import 'package:geogame/widgets/page_scaffold.dart';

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
    final bool isLoggedIn = AuthService.isAuthenticated;

    return PageScaffold(
      icon: Icons.sports_esports_rounded,
      title: 'GeoGame',
      body: MainScreenGames(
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
    );
  }
}
