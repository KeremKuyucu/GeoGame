import 'package:flutter/material.dart';

import 'package:geogame/services/auth_service.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/widgets/profile_view_widget.dart';
import 'package:geogame/widgets/profile_guest_view.dart';
import 'package:geogame/widgets/profile_offline_view.dart';

import 'package:geogame/screens/profiles/profiles_controller.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/widgets/page_scaffold.dart';

class Profiles extends StatefulWidget {
  const Profiles({super.key});

  @override
  State<Profiles> createState() => _ProfilesState();
}

class _ProfilesState extends State<Profiles> {
  final ProfilesController _controller = ProfilesController();

  @override
  void initState() {
    super.initState();
    AuthService.userNotifier.addListener(_onUserChanged);
    _controller.fetchUserProfile().then((_) {
      if (!mounted) return;
      setState(() {});
      if (_controller.errorMessage != null && !_controller.isOffline) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_controller.errorMessage!),
            backgroundColor: Colors.red,
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    AuthService.userNotifier.removeListener(_onUserChanged);
    super.dispose();
  }

  void _onUserChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    if (_controller.isLoading) {
      return PageScaffold(
        icon: Icons.person_rounded,
        title: context.l10n.profileTitle,
        body: Center(
          child: CircularProgressIndicator(color: AppColors.accent(isDark)),
        ),
      );
    }

    if (!_controller.isAuthenticated) {
      return ProfilesGuestView(controller: _controller);
    }

    final bool showOffline =
        _controller.isOffline && _controller.userStats == null;

    return PageScaffold(
      icon: Icons.person_rounded,
      title: context.l10n.profileTitle,
      onRefresh: _refresh,
      body: RefreshIndicator(
        color: AppColors.accent(isDark),
        backgroundColor: isDark ? AppColors.ink : Colors.white,
        edgeOffset: kToolbarHeight + MediaQuery.of(context).padding.top,
        displacement: 32,
        onRefresh: _refresh,
        child: showOffline
            ? ProfileOfflineView(
                name: _controller.userName,
                avatarUrl: _controller.userAvatar,
                onRetry: _refresh,
              )
            : ProfileViewWidget(
                name: _controller.userName,
                avatarUrl: _controller.userAvatar,
                totalScore: _controller.totalScore,
                stats: _controller.statsData,
                isOwnProfile: true,
              ),
      ),
    );
  }

  Future<void> _refresh() async {
    await _controller.fetchUserProfile();
    if (mounted) setState(() {});
  }
}
