// lib/widgets/feedback_dialog.dart

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geogame/services/auth_service.dart';
import 'package:geogame/services/localization_service.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/telemetry_service.dart';
import 'package:geogame/widgets/custom_notification.dart';
import 'package:geogame/theme/app_theme.dart';

/// Bildirimin türü. [tag], kaydı okuyan geliştirici için başlığa eklenir;
/// kullanıcıya gösterilmediğinden çevrilmez.
enum _FeedbackType {
  bug('Hata'),
  suggestion('Öneri');

  const _FeedbackType(this.tag);
  final String tag;
}

/// Hata ve öneri formu. Yalnızca giriş yapmış kullanıcıya açılmalıdır,
/// bkz. `SettingsController.showFeedbackDialog`.
class FeedbackDialog extends StatefulWidget {
  const FeedbackDialog({super.key});

  @override
  State<FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<FeedbackDialog> {
  static const int _subjectMaxLength = 80;
  static const int _messageMaxLength = 1000;
  static const Duration _sendTimeout = Duration(seconds: 15);

  final _subjectController = TextEditingController();
  final _messageController = TextEditingController();
  _FeedbackType _type = _FeedbackType.bug;
  bool _subjectMissing = false;
  bool _messageMissing = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final subject = _subjectController.text.trim();
    final message = _messageController.text.trim();

    setState(() {
      _subjectMissing = subject.isEmpty;
      _messageMissing = message.isEmpty;
    });
    if (_subjectMissing || _messageMissing) return;

    // Form açıkken oturum düşmüş olabilir; yazılanlar kaybolmasın diye
    // pencere açık kalır.
    final user = AuthService.currentUser;
    if (user == null) {
      CustomNotification.show(
        context,
        baslik: context.l10n.commonError,
        metin: context.l10n.authLoginRequired,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final version = await TelemetryService.getAppVersion();
      await Supabase.instance.client.from('feedbacks').insert({
        'sebep': '[${_type.tag}] $subject',
        'message': '$message\n\n---\n'
            'Sürüm: $version\n'
            'Platform: ${TelemetryService.platformName}\n'
            'Dil: ${Localization.currentLanguage}',
        'isim': AuthService.user.name,
        'user_id': user.id,
        'App': 'GeoGame',
      }).timeout(_sendTimeout);

      if (!mounted) return;
      final l10n = context.l10n;
      final navigator = Navigator.of(context);
      navigator.pop();
      CustomNotification.show(
        navigator.context,
        baslik: l10n.commonSuccess,
        metin: l10n.feedbackSentSuccess,
      );
    } catch (e, stack) {
      TelemetryService.sendError(
        event: 'feedback_send_failed',
        message: e.toString(),
        stackTrace: stack,
        metadata: {
          'sebep': subject,
          'user_id': user.id,
        },
      );

      if (!mounted) return;
      setState(() => _isLoading = false);
      CustomNotification.show(
        context,
        baslik: context.l10n.commonError,
        metin: context.l10n.feedbackSentFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: !_isLoading,
      child: Dialog(
        backgroundColor: isDark ? AppColors.surfaceDark : Colors.white,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Klavye açılınca yalnızca form kayar, düğmeler görünür kalır.
                Flexible(
                  child: SingleChildScrollView(
                    child: _buildForm(l10n, isDark),
                  ),
                ),
                const SizedBox(height: 16),
                _buildActions(l10n, isDark),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(AppLocalizations l10n, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.feedbackTitle,
          style: TextStyle(
            fontFamily: AppFont.heading,
            fontSize: AppFont.xl,
            fontWeight: FontWeight.w800,
            color: AppColors.accent(isDark),
          ),
        ),
        const SizedBox(height: 16),
        _buildTypeSwitch(l10n, isDark),
        const SizedBox(height: 16),
        _buildTextField(
          controller: _subjectController,
          label: l10n.feedbackSubjectLabel,
          hint: l10n.feedbackSubjectHint,
          errorText: _subjectMissing ? l10n.commonFieldRequired : null,
          onChanged: () => _subjectMissing = false,
          maxLength: _subjectMaxLength,
          isDark: isDark,
        ),
        const SizedBox(height: 12),
        _buildTextField(
          controller: _messageController,
          label: l10n.feedbackMessageLabel,
          hint: switch (_type) {
            _FeedbackType.bug => l10n.feedbackBugHint,
            _FeedbackType.suggestion => l10n.feedbackSuggestionHint,
          },
          errorText: _messageMissing ? l10n.commonFieldRequired : null,
          onChanged: () => _messageMissing = false,
          maxLength: _messageMaxLength,
          isMultiline: true,
          isDark: isDark,
        ),
        const SizedBox(height: 12),
        Text(
          l10n.feedbackDeviceNote,
          style: TextStyle(fontSize: AppFont.xs, color: _muted(isDark)),
        ),
      ],
    );
  }

  Widget _buildTypeSwitch(AppLocalizations l10n, bool isDark) {
    return SegmentedButton<_FeedbackType>(
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        foregroundColor: _muted(isDark),
        selectedBackgroundColor: AppColors.primary,
        selectedForegroundColor: Colors.white,
        side: BorderSide(color: Colors.grey.withValues(alpha: 0.3)),
        minimumSize: const Size(0, 48),
        textStyle: Theme.of(context).textTheme.labelLarge!.copyWith(
              fontSize: AppFont.sm,
              fontWeight: FontWeight.w700,
            ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
      segments: [
        ButtonSegment(
          value: _FeedbackType.bug,
          label: Text(l10n.feedbackTypeBug),
        ),
        ButtonSegment(
          value: _FeedbackType.suggestion,
          label: Text(l10n.feedbackTypeSuggestion),
        ),
      ],
      selected: {_type},
      onSelectionChanged: _isLoading
          ? null
          : (selection) => setState(() => _type = selection.first),
    );
  }

  Widget _buildActions(AppLocalizations l10n, bool isDark) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
    );

    return OverflowBar(
      alignment: MainAxisAlignment.end,
      overflowAlignment: OverflowBarAlignment.end,
      spacing: 8,
      children: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context),
          style: TextButton.styleFrom(
            foregroundColor: _muted(isDark),
            minimumSize: const Size(0, 48),
            shape: shape,
          ),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _isLoading ? null : _send,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            minimumSize: const Size(96, 48),
            shape: shape,
          ),
          child: _isLoading
              ? SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: AppColors.accent(isDark),
                    strokeWidth: 2,
                  ),
                )
              : Text(l10n.commonSend),
        ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required String? errorText,
    required VoidCallback onChanged,
    required int maxLength,
    required bool isDark,
    bool isMultiline = false,
  }) {
    OutlineInputBorder border([BorderSide side = BorderSide.none]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: side,
        );
    final Color errorColor = Theme.of(context).colorScheme.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: AppFont.sm,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white : AppColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: !_isLoading,
          minLines: isMultiline ? 4 : 1,
          maxLines: isMultiline ? 8 : 1,
          maxLength: maxLength,
          textCapitalization: TextCapitalization.sentences,
          textInputAction:
              isMultiline ? TextInputAction.newline : TextInputAction.next,
          // Boş alan uyarısı, kullanıcı yazmaya başlayınca kalkar.
          onChanged: errorText == null ? null : (_) => setState(onChanged),
          style: TextStyle(color: isDark ? Colors.white : AppColors.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintMaxLines: 2,
            hintStyle: TextStyle(fontSize: AppFont.sm, color: _muted(isDark)),
            errorText: errorText,
            // Sayaç yalnızca uzun metinde işe yarar.
            counterText: isMultiline ? null : '',
            filled: true,
            fillColor: isDark ? Colors.black26 : Colors.grey.shade100,
            border: border(),
            focusedBorder:
                border(const BorderSide(color: AppColors.violet, width: 1.5)),
            errorBorder: border(BorderSide(color: errorColor)),
            focusedErrorBorder: border(BorderSide(color: errorColor, width: 1.5)),
            contentPadding:
                const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
          ),
        ),
      ],
    );
  }

  Color _muted(bool isDark) =>
      isDark ? Colors.grey.shade400 : Colors.grey.shade700;
}
