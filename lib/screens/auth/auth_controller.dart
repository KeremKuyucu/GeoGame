import 'package:flutter/material.dart';
import 'package:geogame/screens/main_scaffold/main_scaffold_controller.dart';
import 'package:geogame/theme/app_theme.dart';

class AuthController {
  void navigateToHome(BuildContext context) {
    MainScaffoldController.selectedIndex = 0;
    Navigator.pushNamedAndRemoveUntil(context, '/home', (route) => false);
  }

  void showSnackBar(BuildContext context, String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            if (color == AppColors.danger)
              const Icon(Icons.error_outline, color: Colors.white),
            if (color == AppColors.success)
              const Icon(Icons.check_circle_outline, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        margin: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      ),
    );
  }
}
