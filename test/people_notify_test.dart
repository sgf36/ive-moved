import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/pages/run_page.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}

void main() {
  testWidgets('Tell people is a separate surface from login tabs',
      (tester) async {
    HumanSender? notified;
    tester.view.physicalSize = const Size(1240, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final run = MigrationRun(
      id: 'run-1',
      oldEmail: 'old@example.com',
      newEmail: 'new@example.com',
      startedOn: DateTime.utc(2026, 12, 1),
      accounts: const [
        AccountItem(
          id: 'gh',
          name: 'GitHub',
          host: 'github.com',
          username: 'old@example.com',
        ),
      ],
      people: const [
        HumanSender(
          email: 'friend@gmail.com',
          displayName: 'Alex Friend',
          messageCount: 5,
        ),
      ],
    );

    await tester.pumpWidget(
      _wrap(
        RunPage(
          run: run,
          today: DateTime.utc(2026, 12, 21),
          note: null,
          error: null,
          onImport: (_) async {},
          onOpen: (_) {},
          onRemove: () {},
          mailboxConnected: true,
          canSendNotices: true,
          onFindPeople: () async {},
          onFindPeopleFromOutlook: () async {},
          onNotifyPerson: (person) async => notified = person,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('run-priority-coach')), findsOneWidget);
    expect(find.byKey(const Key('run-people-surface')), findsNothing);
    expect(find.text('Alex Friend'), findsNothing);

    await tester.tap(find.byKey(const Key('run-surface-people')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('run-people-surface')), findsOneWidget);
    expect(find.byKey(const Key('run-priority-coach')), findsNothing);
    expect(find.text('Alex Friend'), findsOneWidget);
    expect(find.textContaining('github.com'), findsNothing);
    expect(find.byKey(const Key('run-people-outlook')), findsOneWidget);
    expect(find.text('Find people from Outlook Desktop'), findsOneWidget);

    await tester.tap(find.text('Notify'));
    await tester.pumpAndSettle();
    expect(notified?.email, 'friend@gmail.com');
  });
}
