import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'package:geogame/models/countries.dart';
import 'package:geogame/models/game/game_button.dart';
import 'package:geogame/models/game/game_session.dart';
import 'package:geogame/models/game_metadata.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/services/game_log_service.dart';
import 'package:geogame/services/ad_service.dart';
import 'package:geogame/services/bonus_service.dart';
import 'package:geogame/services/game_service.dart';
import 'package:geogame/services/review_service.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/widgets/flag_loader.dart';
import 'package:geogame/widgets/ad_banner_widget.dart';
import 'package:geogame/theme/app_theme.dart';
import 'package:geogame/theme/game_palette.dart';

/// Oyun AppBar widget'ı
class GameAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBonus;

  const GameAppBar({super.key, required this.title, this.showBonus = true});

  @override
  Widget build(BuildContext context) {
    return AppBar(
      // Uzun oyun adları bonus düğmesine çarpmak yerine küçülür.
      title: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(
            title,
            style: const TextStyle(
              fontFamily: AppFont.heading,
              fontSize: AppFont.lg,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded),
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: () => GameScaffold.handleGameExit(context),
      ),
      actions: [
        if (!kIsWeb && showBonus) const _BonusButton(),
      ],
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

/// Oturum skoru: puan, doğru, yanlış ve seri.
class GameScoreBar extends StatelessWidget {
  final GamePalette palette;
  final bool showStreak;

  const GameScoreBar({
    super.key,
    required this.palette,
    this.showStreak = true,
  });

  @override
  Widget build(BuildContext context) {
    final session = GameSession.current;

    return ValueListenableBuilder<int>(
      valueListenable: session.revision,
      builder: (context, _, __) {
        final l10n = context.l10n;
        return Container(
          margin: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: palette.cardBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _ScoreItem(
                icon: Icons.star_rounded,
                color: AppColors.gold,
                value: session.totalScore,
                label: l10n.profileScoreDisplay(
                    formatNumber(context, session.totalScore)),
                palette: palette,
              ),
              _ScoreItem(
                icon: Icons.check_circle_rounded,
                color: AppColors.successBright,
                value: session.correctCount,
                label: l10n.profileCorrectLabel(session.correctCount),
                palette: palette,
              ),
              _ScoreItem(
                icon: Icons.cancel_rounded,
                color: AppColors.dangerBright,
                value: session.wrongCount,
                label: l10n.profileWrongLabel(session.wrongCount),
                palette: palette,
              ),
              if (showStreak)
                _ScoreItem(
                  icon: Icons.local_fire_department_rounded,
                  color: session.streak > 0
                      ? const Color(0xFFFF6D00)
                      : palette.textMuted.withValues(alpha: 0.35),
                  value: session.streak,
                  label: l10n.gameCommonStreak(session.streak),
                  palette: palette,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ScoreItem extends StatelessWidget {
  final IconData icon;
  final Color color;
  final int value;
  final String label;
  final GamePalette palette;

  const _ScoreItem({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    required this.palette,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(width: 6),
          // Değer artınca kısa bir büyüme; ilk çizimde oynamaz.
          TweenAnimationBuilder<double>(
            key: ValueKey(value),
            tween: Tween(begin: value == 0 ? 1.0 : 1.25, end: 1.0),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Text(
              formatNumber(context, value),
              style: TextStyle(
                fontSize: AppFont.md,
                fontWeight: FontWeight.w800,
                color: palette.text,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 2x Puan Bonusu butonu (Ödüllü reklam izletir, 5 dk 2x verir, stacklenebilir)
class _BonusButton extends StatefulWidget {
  const _BonusButton();

  @override
  State<_BonusButton> createState() => _BonusButtonState();
}

class _BonusButtonState extends State<_BonusButton> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    BonusService.bonusEndTimeNotifier.addListener(_onBonusChanged);
    _checkTimer();
  }

  @override
  void dispose() {
    BonusService.bonusEndTimeNotifier.removeListener(_onBonusChanged);
    _timer?.cancel();
    super.dispose();
  }

  void _onBonusChanged() {
    _checkTimer();
    if (mounted) setState(() {});
  }

  void _checkTimer() {
    if (BonusService.isActive) {
      _timer ??= Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!BonusService.isActive) {
          timer.cancel();
          _timer = null;
        }
        if (mounted) setState(() {});
      });
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  Future<void> _handleTap() async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final shown = await AdService.showRewardedAd(
      onRewarded: () {
        BonusService.activate();
        if (mounted) {
          scaffoldMessenger.showSnackBar(
            SnackBar(
              content: Text(
                l10n.bonusActivated,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              backgroundColor: Colors.amber.shade800,
              duration: const Duration(seconds: 2),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
            ),
          );
        }
      },
    );

    if (!shown && mounted) {
      scaffoldMessenger.showSnackBar(
        SnackBar(
          content: Text(l10n.bonusAdNotReady),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isActive = BonusService.isActive;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    // Beklerken sakin durur, yalnızca bonus çalışırken öne çıkar.
    final Color background = isActive
        ? const Color(0xFFBF360C)
        : AppColors.gold.withValues(alpha: isDark ? 0.18 : 0.22);
    final Color foreground = isActive
        ? Colors.white
        : (isDark ? const Color(0xFFFFD54F) : const Color(0xFF7A4100));

    return Center(
      child: Padding(
        padding: const EdgeInsets.only(right: 12),
        child: Tooltip(
          message: isActive
              ? context.l10n.bonusTooltipActive
              : context.l10n.bonusTooltipInactive,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              onTap: _handleTap,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isActive
                          ? Icons.bolt_rounded
                          : Icons.play_circle_fill_rounded,
                      size: 15,
                      color: foreground,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isActive
                          ? '2x ${BonusService.formattedRemainingTime}'
                          : '2x BONUS',
                      style: TextStyle(
                        color: foreground,
                        fontSize: AppFont.xs,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Bayrak, başkent, arma ve sınır hattı oyunlarının ortak yerleşimi:
/// soru üstte, şıklar başparmağın yetiştiği alt bölgede.
class QuizBody extends StatelessWidget {
  final GamePalette palette;
  final Widget question;
  final bool isButtonMode;
  final TextEditingController textController;
  final IconData prefixIcon;
  final bool showFlagInOptions;
  final void Function(int index, {Country? selected}) onAnswer;
  final VoidCallback onPass;

  const QuizBody({
    super.key,
    required this.palette,
    required this.question,
    required this.isButtonMode,
    required this.textController,
    required this.onAnswer,
    required this.onPass,
    this.prefixIcon = Icons.search,
    this.showFlagInOptions = false,
  });

  static const double _maxWidth = 560;

  @override
  Widget build(BuildContext context) {
    if (isButtonMode) {
      return Column(
        children: [
          Expanded(child: QuestionArea(child: question)),
          OptionArea(
            child: GameButtonModeUI(
              palette: palette,
              onButtonPressed: (index) => onAnswer(index),
            ),
          ),
        ],
      );
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _maxWidth),
          child: Column(
            children: [
              question,
              const SizedBox(height: 24),
              GameKeyboardModeUI(
                controller: textController,
                cardBg: palette.card,
                textColor: palette.text,
                accentColor: palette.accent,
                prefixIcon: prefixIcon,
                showFlagInOptions: showFlagInOptions,
                onCountrySelected: (selected) =>
                    onAnswer(GameService.buttonCount, selected: selected),
              ),
              const SizedBox(height: 16),
              GamePassButton(onPressed: onPass, textColor: palette.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sorunun ortalandığı, sığmazsa kaydırılan üst bölge.
/// [questionKey] değişince yeni soru yumuşakça belirir.
class QuestionArea extends StatelessWidget {
  final Widget child;
  final Key? questionKey;

  const QuestionArea({super.key, required this.child, this.questionKey});

  @override
  Widget build(BuildContext context) {
    final Widget content = Center(
      key: questionKey,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: QuizBody._maxWidth),
          child: child,
        ),
      ),
    );
    if (questionKey == null) return content;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: content,
    );
  }
}

/// Şıkların başparmağa yakın alt bölgesi.
class OptionArea extends StatelessWidget {
  final Widget child;
  final double bottom;

  const OptionArea({
    super.key,
    required this.child,
    // Alttaki reklamla şıklar arasında boşluk kalsın.
    this.bottom = 32,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: QuizBody._maxWidth + 40),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, bottom),
        child: child,
      ),
    );
  }
}

/// Çoktan seçmeli buton UI'ı
class GameButtonModeUI extends StatelessWidget {
  final GamePalette palette;
  final ValueChanged<int> onButtonPressed;

  const GameButtonModeUI({
    super.key,
    required this.palette,
    required this.onButtonPressed,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: GameService.buttonsRevision,
      builder: (context, _, __) {
        if (GameService.buttonCount < 4) return const SizedBox.shrink();

        return GameOptionGrid(
          buttons: [for (var i = 0; i < 4; i++) GameService.buttonAt(i)],
          palette: palette,
          onPressed: onButtonPressed,
        );
      },
    );
  }
}

/// İkişerli iki sıra halinde dört şık. [onPressed] null ise dokunulamaz.
class GameOptionGrid extends StatelessWidget {
  final List<GameButton> buttons;
  final GamePalette palette;
  final ValueChanged<int>? onPressed;

  const GameOptionGrid({
    super.key,
    required this.buttons,
    required this.palette,
    required this.onPressed,
  });

  Widget _option(int index) => Expanded(
        child: GameOptionButton(
          // Yeni soruda sallanma animasyonu baştan kurulsun.
          key: ObjectKey(buttons[index]),
          button: buttons[index],
          palette: palette,
          onPressed: onPressed == null ? null : () => onPressed!(index),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [_option(0), const SizedBox(width: 12), _option(1)]),
        const SizedBox(height: 12),
        Row(children: [_option(2), const SizedBox(width: 12), _option(3)]),
      ],
    );
  }
}

/// Tek şık. Beklerken nötrdür; yeşil ve kırmızı yalnızca sonucu gösterir.
class GameOptionButton extends StatefulWidget {
  final GameButton button;
  final GamePalette palette;
  final VoidCallback? onPressed;

  const GameOptionButton({
    super.key,
    required this.button,
    required this.palette,
    required this.onPressed,
  });

  @override
  State<GameOptionButton> createState() => _GameOptionButtonState();
}

class _GameOptionButtonState extends State<GameOptionButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  );
  late AnswerState _lastState = widget.button.state;

  @override
  void didUpdateWidget(covariant GameOptionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    final state = widget.button.state;
    if (state == AnswerState.wrong &&
        _lastState != AnswerState.wrong &&
        !MediaQuery.disableAnimationsOf(context)) {
      _shake.forward(from: 0);
    }
    _lastState = state;
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final state = widget.button.state;

    final (Color background, Color foreground, Color border, IconData? icon) =
        switch (state) {
      AnswerState.idle => (
          palette.card,
          palette.text,
          palette.cardBorder,
          null
        ),
      AnswerState.correct => (
          AppColors.success,
          Colors.white,
          AppColors.success,
          Icons.check_circle_rounded
        ),
      AnswerState.wrong => (
          AppColors.danger,
          Colors.white,
          AppColors.danger,
          Icons.cancel_rounded
        ),
    };

    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) {
        final t = _shake.value;
        final dx = math.sin(t * math.pi * 6) * 7 * (1 - t);
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        height: 68,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: border, width: 1.5),
          boxShadow: state == AnswerState.idle ? palette.shadow : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.button.isActive ? widget.onPressed : null,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: foreground),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      widget.button.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground,
                        fontWeight: FontWeight.w700,
                        fontSize: AppFont.md,
                        height: 1.15,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Klavye modu Autocomplete UI'ı
class GameKeyboardModeUI extends StatelessWidget {
  final TextEditingController controller;
  final Color cardBg;
  final Color textColor;
  final Color accentColor;
  final IconData prefixIcon;
  final Function(Country) onCountrySelected;
  final bool showFlagInOptions;

  const GameKeyboardModeUI({
    super.key,
    required this.controller,
    required this.cardBg,
    required this.textColor,
    required this.accentColor,
    required this.onCountrySelected,
    this.prefixIcon = Icons.search,
    this.showFlagInOptions = false,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = SettingsController.settings.darkTheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        return Autocomplete<Country>(
          displayStringForOption: (Country option) =>
              option.getLocalizedName(Localization.currentLanguage),
          optionsBuilder: (TextEditingValue textEditingValue) {
            if (textEditingValue.text.isEmpty) {
              return const Iterable<Country>.empty();
            }
            return Country.all.where((country) => country.matchesSearch(
                textEditingValue.text, Localization.currentLanguage));
          },
          onSelected: (Country selected) {
            controller.text =
                selected.getLocalizedName(Localization.currentLanguage);
            FocusScope.of(context).unfocus();
            onCountrySelected(selected);
          },
          fieldViewBuilder:
              (context, fieldController, focusNode, onFieldSubmitted) {
            if (controller.text.isEmpty && fieldController.text.isNotEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                fieldController.clear();
              });
            }
            return Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: TextField(
                controller: fieldController,
                focusNode: focusNode,
                // Boş kalırsa ekran yeniden çizilince yazılanlar silinir.
                onChanged: (text) => controller.text = text,
                style: TextStyle(
                    color: textColor,
                    fontSize: AppFont.lg,
                    fontWeight: FontWeight.w500),
                cursorColor: accentColor,
                decoration: InputDecoration(
                  hintText: context.l10n.gameCommonInputHint,
                  hintStyle: TextStyle(
                      color: isDark ? Colors.grey : Colors.grey.shade400),
                  prefixIcon: Icon(prefixIcon, color: accentColor),
                  filled: true,
                  fillColor: Colors.transparent,
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
              ),
            );
          },
          optionsViewBuilder: (context, onSelected, options) {
            return Align(
              alignment: Alignment.topLeft,
              child: Material(
                elevation: 8.0,
                color: cardBg,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: SizedBox(
                  width: constraints.maxWidth,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 250),
                    child: ListView.separated(
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: options.length,
                      separatorBuilder: (context, index) => Divider(
                        height: 1,
                        color: Colors.grey.withValues(alpha: 0.1),
                      ),
                      itemBuilder: (context, index) {
                        final Country option = options.elementAt(index);
                        return ListTile(
                          leading: showFlagInOptions
                              ? Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        blurRadius: 2,
                                        color:
                                            Colors.black.withValues(alpha: 0.1),
                                      ),
                                    ],
                                  ),
                                  child: FlagWidget(
                                    iso2: option.iso2,
                                    flagUrl: option.flagUrl,
                                    size: 40,
                                  ),
                                )
                              : null,
                          title: Text(
                            option
                                .getLocalizedName(Localization.currentLanguage),
                            style: TextStyle(
                                color: textColor, fontWeight: FontWeight.w500),
                          ),
                          onTap: () => onSelected(option),
                        );
                      },
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// Pas butonu
class GamePassButton extends StatelessWidget {
  final VoidCallback onPressed;
  final Color? textColor;

  const GamePassButton({
    super.key,
    required this.onPressed,
    this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = SettingsController.settings.darkTheme;
    final Color color =
        textColor ?? (isDark ? Colors.white70 : Colors.grey.shade700);

    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(Icons.skip_next, color: color),
      label: Text(
        context.l10n.commonPass,
        style: TextStyle(
          fontSize: AppFont.md,
          color: color,
          fontWeight: FontWeight.bold,
        ),
      ),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      ),
    );
  }
}

/// Oyun scaffold wrapper'ı
class GameScaffold extends StatelessWidget {
  final GameType type;
  final Widget body;

  /// Verilirse skor çubuğunun yerine geçer.
  final Widget? header;

  /// 2x puan bonusunun geçmediği modlarda düğmesi gizlenir.
  final bool showBonus;

  const GameScaffold({
    super.key,
    required this.type,
    required this.body,
    this.header,
    this.showBonus = true,
  });

  /// Oyunlardan çıkış mantığı (Hem AppBar Geri/Home tuşları hem de cihazın Geri tuşu için ortak)
  static void handleGameExit(BuildContext context) {
    final int sessionCorrect = GameLogService.correctCount;
    final int sessionScore = GameLogService.totalScore;
    GameLogService.syncPendingLogs();
    Navigator.pushNamedAndRemoveUntil(
      context,
      '/home',
      (route) => false,
    );
    _handlePostGameExit(
      sessionCorrect: sessionCorrect,
      sessionScore: sessionScore,
    );
  }

  /// Çıkış sonrası: kullanıcı değerlendirme istemine uygunsa reklam yerine
  /// native In-App Review penceresini tetikler; değilse normal geçiş reklamı gösterir.
  static Future<void> _handlePostGameExit({
    required int sessionCorrect,
    required int sessionScore,
  }) async {
    final bool reviewRequested = await ReviewService.requestReviewIfEligible(
      sessionCorrect: sessionCorrect,
      sessionScore: sessionScore,
    );
    if (!reviewRequested) {
      await AdService.showInterstitialAd();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = GamePalette.of(
      type,
      isDark: Theme.of(context).brightness == Brightness.dark,
    );
    // Yatay telefonda klavye açılınca yer yalnız soruya ve yazı alanına yeter.
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final bool isCramped =
        keyboard > 0 && MediaQuery.sizeOf(context).height - keyboard < 240;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) {
        if (didPop) return;
        handleGameExit(context);
      },
      child: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: isCramped
            ? null
            : GameAppBar(
                title: GameMetadata.of(type).title(context.l10n),
                showBonus: showBonus,
              ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: palette.background,
            ),
          ),
          child: SafeArea(
            child: Column(
              children: [
                Visibility(
                  visible: !isCramped,
                  child: header ??
                      GameScoreBar(
                        palette: palette,
                        // Mesafe oyununda ilk tahminde bilmek şans işi.
                        showStreak: type != GameType.distance,
                      ),
                ),
                Expanded(child: body),
                // Klavye kapanınca reklam yeniden yüklenmesin.
                Visibility(
                  visible: !isCramped,
                  maintainState: true,
                  child: const AdBannerWidget(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
