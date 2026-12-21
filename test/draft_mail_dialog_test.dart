import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/widgets/draft_mail_dialog.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    home: Scaffold(body: child),
  );
}

void main() {
  testWidgets('draft mail dialog lists drafts and previews the selection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () {
              showDraftMailDialog(
                context: context,
                title: 'Provider requests',
                fromEmail: 'alex@oldmail.example',
                fromLine: 'Sends from alex@oldmail.example.',
                drafts: const [
                  DraftMailItem(
                    id: 'a',
                    label: 'Cornell',
                    to: 'support@cornell.edu',
                    subject:
                        'Request to update the login email for cornell.edu',
                    body: 'Please update Cornell.',
                    replyTo: 'alex@newmail.example',
                  ),
                  DraftMailItem(
                    id: 'b',
                    label: 'FAA',
                    to: 'support@faa.gov',
                    subject: 'Request to update the login email for faa.gov',
                    body: 'Please update FAA.',
                  ),
                ],
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('draft-mail-dialog')), findsOneWidget);
    expect(find.byKey(const Key('draft-mail-list')), findsOneWidget);
    expect(find.byKey(const Key('draft-mail-preview')), findsOneWidget);
    expect(find.text('2 drafts'), findsOneWidget);
    expect(find.text('Please update Cornell.'), findsOneWidget);
    expect(find.text('Please update FAA.'), findsNothing);
    expect(find.text('Sends from alex@oldmail.example.'), findsOneWidget);
    expect(find.text('Reply-To: alex@newmail.example'), findsOneWidget);

    await tester.tap(find.byKey(const Key('draft-mail-item-1')));
    await tester.pumpAndSettle();
    expect(find.text('Please update FAA.'), findsOneWidget);
    expect(find.text('Please update Cornell.'), findsNothing);
    expect(find.byKey(const Key('draft-mail-send-selected')), findsOneWidget);
    expect(find.byKey(const Key('draft-mail-send-all')), findsOneWidget);
  });

  testWidgets('send this draft returns only the open draft', (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    DraftMailChoice? choice;
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              choice = await showDraftMailDialog(
                context: context,
                title: 'Provider requests',
                drafts: const [
                  DraftMailItem(
                    id: 'cornell',
                    label: 'cornell.edu',
                    to: 'support@cornell.edu',
                    subject:
                        'Request to update the login email for cornell.edu',
                    body: 'Please update Cornell.',
                  ),
                  DraftMailItem(
                    id: 'faa',
                    label: 'faa.gov',
                    to: 'support@faa.gov',
                    subject: 'Request to update the login email for faa.gov',
                    body: 'Please update FAA.',
                  ),
                ],
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('draft-mail-item-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('draft-mail-send-selected')));
    await tester.pumpAndSettle();
    expect(choice?.ids, ['faa']);
  });

  testWidgets('wording dialog returns the edited subject and message', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    ({String subject, String body})? saved;
    await tester.pumpWidget(
      _wrap(
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              saved = await showDraftWordingDialog(
                context: context,
                subject: 'Request to update the login email for {host}',
                body: 'Please update {host}.',
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('draft-wording-dialog')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('draft-wording-subject')),
      'Login email change for {host}',
    );
    await tester.enterText(
      find.byKey(const Key('draft-wording-body')),
      'Please change {old} to {new} on {host}.',
    );
    await tester.tap(find.byKey(const Key('draft-wording-continue')));
    await tester.pumpAndSettle();
    expect(saved?.subject, 'Login email change for {host}');
    expect(saved?.body, 'Please change {old} to {new} on {host}.');
  });
}
