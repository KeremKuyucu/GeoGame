// lib/widgets/feedback_dialog.dart

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:geogame/services/auth_service.dart';
import 'package:geogame/screens/settings/settings_controller.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/services/telemetry_service.dart';
import 'package:geogame/widgets/custom_notification.dart';
import 'package:geogame/theme/app_theme.dart';

class FeedbackDialog extends StatefulWidget {
  const FeedbackDialog({super.key});

  @override
  State<FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<FeedbackDialog> {
  late final TextEditingController _sebepController;
  late final TextEditingController _messageController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _sebepController = TextEditingController();
    _messageController = TextEditingController();
  }

  @override
  void dispose() {
    _sebepController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage() async {
    final sebep = _sebepController.text.trim();
    final message = _messageController.text.trim();

    if (sebep.isEmpty || message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.commonFieldRequired)),
      );
      return;
    }

    final user = Supabase.instance.client.auth.currentUser;

    if (user == null) {
      if (!mounted) return;
      final l10n = context.l10n;
      Navigator.pop(context);
      _showCustomNotification(
        l10n.commonError,
        l10n.authLoginRequired,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      await Supabase.instance.client.from('feedbacks').insert({
        'sebep': sebep,
        'message': message,
        'isim': AuthService.user.name,
        'user_id': user.id,
        'App': 'GeoGame',
      });

      if (!mounted) return;
      final l10n = context.l10n;
      Navigator.pop(context);

      _showCustomNotification(
        l10n.commonSuccess,
        l10n.feedbackSentSuccess,
      );
    } catch (e, stack) {
      if (!mounted) return;
      setState(() => _isLoading = false);

      TelemetryService.sendError(
        event: 'feedback_send_failed',
        message: e.toString(),
        stackTrace: stack,
        metadata: {
          'sebep': sebep,
          'user_id': user.id,
        },
      );

      _showCustomNotification(
        context.l10n.commonError,
        context.l10n.feedbackSentFailed,
      );
    }
  }

  void _showCustomNotification(String baslik, String metin) {
    showDialog(
      context: context,
      builder: (context) {
        return CustomNotification(
          baslik: baslik,
          metin: metin,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = SettingsController.settings.darkTheme;

    return Dialog(
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.feedbackTitle,
                style: TextStyle(
                  fontFamily: AppFont.heading,
                  fontSize: AppFont.xl,
                  fontWeight: FontWeight.w800,
                  color: AppColors.accent(isDark),
                ),
              ),
              const SizedBox(height: 20),
              _buildTextField(
                _sebepController,
                context.l10n.feedbackSubjectHint,
                isDark,
              ),
              const SizedBox(height: 10),
              _buildTextField(
                _messageController,
                context.l10n.feedbackMessageHint,
                isDark,
                maxLines: 3,
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isLoading ? null : () => Navigator.pop(context),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.redAccent,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.sm)),
                    ),
                    child: Text(context.l10n.commonCancel),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: _isLoading ? null : _sendMessage,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.sm)),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : Text(context.l10n.commonSend),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(
      TextEditingController controller, String hint, bool isDark,
      {int maxLines = 1}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: TextStyle(color: isDark ? Colors.white : Colors.black87),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle:
            TextStyle(color: isDark ? Colors.grey : Colors.grey.shade600),
        filled: true,
        fillColor: isDark ? const Color(0xFF2C2C2C) : Colors.grey.shade100,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            borderSide: BorderSide.none),
        contentPadding:
            const EdgeInsets.symmetric(vertical: 12, horizontal: 15),
      ),
    );
  }
}
