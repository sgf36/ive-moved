import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/ai/key_store.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/pages/settings_page.dart';
import 'package:ive_moved/theme.dart';

void main() {
  testWidgets('Rate I\'ve Moved opens the listing callback, not a star dialog', (
    tester,
  ) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: Imoved.theme(),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: Scaffold(
          body: SingleChildScrollView(
            child: SettingsPage(
              settings: const AiSettings(),
              onSave: (_) async {},
              onBack: () {},
              onRateApp: () async {
                opened += 1;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Reviews'), findsOneWidget);
    expect(find.text("Rate I've Moved"), findsOneWidget);
    expect(
      find.textContaining('does not ask for stars'),
      findsOneWidget,
    );
    expect(find.textContaining('5 stars'), findsNothing);
    expect(find.textContaining('Do you like'), findsNothing);

    await tester.ensureVisible(find.byKey(const Key('rate-app')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('rate-app')));
    await tester.pumpAndSettle();
    expect(opened, 1);
  });
}
