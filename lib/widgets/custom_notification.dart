import 'package:flutter/material.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/theme/app_theme.dart';

class CustomNotification extends StatelessWidget {
  final String baslik;
  final String metin;

  const CustomNotification({
    super.key,
    required this.baslik,
    required this.metin,
  });

  // --- STATIC HELPER METHOD ---
  // Bu metot sayesinde uygulamanın herhangi bir yerinden tek satırda çağırabilirsin.
  // Kullanımı: CustomNotification.show(context, baslik: "Hata", metin: "Giriş başarısız");
  static void show(BuildContext context, {required String baslik, required String metin}) {
    showDialog(
      context: context,
      builder: (context) => CustomNotification(
        baslik: baslik,
        metin: metin,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.xl),
      ),
      title: Text(
        baslik,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: AppFont.md),
      ),
      content: Text(
        metin,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: AppFont.xl,
          fontWeight: FontWeight.w800,
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.commonOk),
        ),
      ],
    );
  }
}
