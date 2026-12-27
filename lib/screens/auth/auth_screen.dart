import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:geogame/services/auth_service.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/widgets/auth_widgets.dart';
import 'package:geogame/screens/auth/auth_controller.dart';
import 'package:geogame/theme/app_theme.dart';

class AuthPage extends StatefulWidget {
  final VoidCallback? onLoginSuccess;
  const AuthPage({super.key, this.onLoginSuccess});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage>
    with SingleTickerProviderStateMixin {
  final AuthController _controller = AuthController();
  StreamSubscription<AuthState>? _authSub;
  bool _isLoading = false;
  bool _hasNavigated = false;

  late AnimationController _animController;
  late Animation<double> _opacityAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutQuart),
    );

    // initAuthStateListener zaten syncUserData'yı hallediyor.
    // Bu dinleyici YALNIZCA yönlendirme yapar.
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedIn && mounted && !_hasNavigated) {
        _hasNavigated = true;
        _controller.showSnackBar(
          context,
          context.l10n.authGoogleLoginSuccess,
          Colors.greenAccent,
        );
        widget.onLoginSuccess?.call();
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) _controller.navigateToHome(context);
        });
      }
    });

    _animController.forward();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleLogin() async {
    if (_isLoading || _hasNavigated) return;
    setState(() => _isLoading = true);

    try {
      final error = await AuthService.signInWithGoogle();
      if (!mounted) return;

      if (error != null) {
        // Kullanıcı tarayıcıyı kapattı ya da iptal etti
        setState(() => _isLoading = false);
        if (error != context.l10n.authErrorGoogleCancelled) {
          _controller.showSnackBar(context, error, Colors.redAccent);
        }
      }
      // Başarılıysa: Supabase signedIn eventi _authSub'ı tetikleyecek,
      // yönlendirme ve bildirim oradan gelecek. Buton yüklenmeye devam eder.
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded,
                    color: Colors.white),
                onPressed: () => Navigator.pop(context),
              )
            : null,
      ),
      body: Stack(
        children: [
          const AuthBackground(),
          const AuthDecorativeCircles(),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              physics: const BouncingScrollPhysics(),
              child: FadeTransition(
                opacity: _opacityAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const AuthLogo(),
                      const SizedBox(height: 16),
                      AuthTitle(subtitle: context.l10n.authLoginSubtitle),
                      const SizedBox(height: 32),
                      AuthGlassCard(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.lock_open_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(
                                context.l10n.authLogin,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: AppFont.xl,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            context.l10n.authLoginPrompt,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.75),
                              fontSize: AppFont.sm,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 24),
                          _AuthFeatureItem(
                            icon: Icons.emoji_events_rounded,
                            iconColor: const Color(0xFFFFB74D),
                            title: context.l10n.authFeatureLeaderboardTitle,
                            description: context.l10n.authFeatureLeaderboardDesc,
                          ),
                          _AuthFeatureItem(
                            icon: Icons.cloud_done_rounded,
                            iconColor: const Color(0xFF4FC3F7),
                            title: context.l10n.authFeatureCloudSyncTitle,
                            description: context.l10n.authFeatureCloudSyncDesc,
                          ),
                          _AuthFeatureItem(
                            icon: Icons.bolt_rounded,
                            iconColor: const Color(0xFF81C784),
                            title: context.l10n.authFeatureInstantTitle,
                            description: context.l10n.authFeatureInstantDesc,
                          ),
                          const SizedBox(height: 24),
                          AuthGoogleButton(
                            isLoading: _isLoading,
                            onPressed: _handleGoogleLogin,
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      TextButton(
                        onPressed: () {
                          if (Navigator.canPop(context)) {
                            Navigator.pop(context);
                          } else {
                            _controller.navigateToHome(context);
                          }
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.xl),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              context.l10n.authContinueAsGuest,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.75),
                                fontSize: AppFont.sm,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 16,
                              color: Colors.white.withValues(alpha: 0.75),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthFeatureItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String description;

  const _AuthFeatureItem({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: AppFont.sm,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  description,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: AppFont.xs,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
