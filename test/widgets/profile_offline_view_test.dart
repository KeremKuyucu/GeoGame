import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geogame/widgets/profile_view_widget.dart';
import 'package:geogame/l10n/l10n.dart';
import 'package:geogame/widgets/profile_offline_view.dart';

void main() {
  testWidgets('profil kartı AppBar\'ın hemen altında başlar', (t) async {
    await t.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        extendBodyBehindAppBar: true,
        appBar: AppBar(),
        body: const ProfileViewWidget(
            name: 'Test', avatarUrl: '', totalScore: 0, stats: {}),
      ),
    ));
    final gap = t.getTopLeft(find.text('Test')).dy -
        t.getBottomLeft(find.byType(AppBar)).dy;
    expect(gap, inInclusiveRange(10, 60));
  });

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
