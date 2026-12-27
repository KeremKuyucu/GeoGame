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
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final AuthController _controller = AuthController();
  StreamSubscription<AuthState>? _authSub;
  bool _isLoading = false;
  bool _hasNavigated = false;
  Timer? _returnTimer;

  late AnimationController _animController;
  late Animation<double> _opacityAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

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
          AppColors.success,
        );
        widget.onLoginSuccess?.call();
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) _controller.navigateToHome(context);
        });
      }
    }, onError: (Object error) {
      // Google sayfasında vazgeçildi ya da bağlantı koptu.
      debugPrint('❌ Login error: $error');
      if (!mounted || !_isLoading) return;
      setState(() => _isLoading = false);
      _controller.showSnackBar(
          context, context.l10n.authErrorLoginFailed, AppColors.danger);
    });

    _animController.forward();
  }

  /// Tarayıcı giriş yapılmadan kapatılırsa hiçbir olay gelmez; uygulamaya
  /// dönülünce düğme yeniden açılır. Kısa bekleme, başarılı girişin gelmesi
  /// içindir.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !_isLoading) return;
    _returnTimer?.cancel();
    _returnTimer = Timer(const Duration(seconds: 2), () {
      if (mounted && !_hasNavigated) setState(() => _isLoading = false);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _returnTimer?.cancel();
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
          _controller.showSnackBar(context, error, AppColors.danger);
        }
      }
      // Başarılıysa: Supabase signedIn eventi _authSub'ı tetikleyecek,
      // yönlendirme ve bildirim oradan gelecek. Buton yüklenmeye devam eder.
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _continueAsGuest() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      _controller.navigateToHome(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded),
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.pop(context),
              )
            : null,
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: AppColors.page(isDark),
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              physics: const BouncingScrollPhysics(),
              child: FadeTransition(
                opacity: _opacityAnimation,
                child: SlideTransition(
                  position: _slideAnimation,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      children: [
                        const AuthLogo(),
                        const SizedBox(height: 16),
                        AuthTitle(subtitle: l10n.authLoginPrompt),
                        const SizedBox(height: 28),
                        AuthFeatureCard(
                          children: [
                            AuthFeatureItem(
                              icon: Icons.emoji_events_rounded,
                              title: l10n.authFeatureLeaderboardTitle,
                              description: l10n.authFeatureLeaderboardDesc,
                            ),
                            AuthFeatureItem(
                              icon: Icons.cloud_done_rounded,
                              title: l10n.authFeatureCloudSyncTitle,
                              description: l10n.authFeatureCloudSyncDesc,
                            ),
                            AuthFeatureItem(
                              icon: Icons.bolt_rounded,
                              title: l10n.authFeatureInstantTitle,
                              description: l10n.authFeatureInstantDesc,
                            ),
                          ],
                        ),
                        const SizedBox(height: 28),
                        AuthGoogleButton(
                          isLoading: _isLoading,
                          onPressed: _handleGoogleLogin,
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: _continueAsGuest,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.accent(isDark),
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                          ),
                          child: Text(
                            l10n.authContinueAsGuest,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: AppFont.sm,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
