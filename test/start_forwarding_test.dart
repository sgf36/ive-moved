import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/pages/start_page.dart';
import 'package:ive_moved/price.dart';

void main() {
  testWidgets('Start stays off until forwarding yes or no is chosen',
      (tester) async {
    tester.view.physicalSize = const Size(1240, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var started = false;
    bool? forwards;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        home: Scaffold(
          body: SingleChildScrollView(
            child: StartPage(
              priceSource: PriceSource(localeName: 'en_US'),
              onStart: (oldEmail, newEmail, {required alreadyForwards}) {
                started = true;
                forwards = alreadyForwards;
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('old-address')), 'old@x.com');
    await tester.enterText(find.byKey(const Key('new-address')), 'new@x.com');
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byKey(const Key('start-move'))).onPressed, isNull);

    await tester.tap(find.byKey(const Key('already-forwards-yes')));
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byKey(const Key('start-move'))).onPressed, isNotNull);

    await tester.tap(find.byKey(const Key('start-move')));
    await tester.pump();
    expect(started, isTrue);
    expect(forwards, isTrue);
  });
}
