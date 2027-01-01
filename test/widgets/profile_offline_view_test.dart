import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geogame/widgets/profile_view_widget.dart';
import 'package:geogame/l10n/l10n.dart';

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
}
