import 'package:flutter_test/flutter_test.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/widgets/profile_offline_view.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final (lang, badge, backup) in [
    ('tr', 'Çevrimdışı', 'Yerel yedekleme aktif'),
    ('en', 'Offline', 'Local backup active'),
    ('ru', 'Не в сети', 'Локальное резервирование включено'),
  ]) {
    testWidgets('çevrimdışı profil etiketleri $lang dilinde gösterilir', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: ProfileOfflineView(name: 'Test', avatarUrl: ''),
          ),
        ),
      );
      await tester.pump();

      expect(find.text(badge), findsOneWidget);
      expect(find.text(backup), findsOneWidget);
    });
  }
}
