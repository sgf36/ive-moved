import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/pages/account_page.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('en'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
    ],
    home: Scaffold(
      body: SingleChildScrollView(
        child: SizedBox(width: 720, child: child),
      ),
    ),
  );
}

AccountPage _page({
  required AccountItem account,
  VoidCallback? onOpenChangePage,
  Future<bool> Function()? onOpenVaultCredentials,
}) {
  return AccountPage(
    account: account,
    editable: true,
    onBack: () {},
    onChanged: (_) {},
    newEmail: 'new@example.com',
    oldEmail: 'old@example.com',
    onOpenChangePage: onOpenChangePage ?? () {},
    onOpenVaultCredentials: onOpenVaultCredentials ?? () async => true,
  );
}

void main() {
  test('meta line omits host and email already in the title', () {
    expect(
      accountPageMetaLine(
        const AccountItem(
          id: '1',
          name: 'cooking.nytimes.com (sgf36@cornell.edu)',
          host: 'nytimes.com',
          username: 'sgf36@cornell.edu',
        ),
      ),
      isEmpty,
    );
    expect(
      accountPageMetaLine(
        const AccountItem(
          id: '1',
          name: 'GitHub',
          host: 'github.com',
          username: 'alex@oldmail.example',
        ),
      ),
      'github.com  ·  alex@oldmail.example',
    );
  });

  testWidgets('open-site actions sit above recording an outcome', (tester) async {
    tester.view.physicalSize = const Size(1240, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        _page(
          account: const AccountItem(
            id: '1',
            name: 'NYT Cooking',
            host: 'nytimes.com',
            username: 'sgf36@cornell.edu',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final openY = tester.getTopLeft(find.text('Open change-email page')).dy;
    final credsY = tester.getTopLeft(find.text('Login credentials…')).dy;
    final happenedY = tester.getTopLeft(find.text('What happened?')).dy;
    final wayY = tester.getTopLeft(find.text('The way through')).dy;
    expect(openY, lessThan(happenedY));
    expect(credsY, lessThan(happenedY));
    expect(happenedY, lessThan(wayY));
    expect(find.byKey(const Key('open-change-page')), findsOneWidget);
  });

  testWidgets('saved on-site steps appear before What happened', (tester) async {
    tester.view.physicalSize = const Size(1240, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        _page(
          account: const AccountItem(
            id: '1',
            name: 'GitHub',
            host: 'github.com',
            username: 'a@b.com',
            steps: ['Settings', 'Emails', 'Add email'],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final stepY = tester.getTopLeft(find.text('Settings')).dy;
    final happenedY = tester.getTopLeft(find.text('What happened?')).dy;
    expect(stepY, lessThan(happenedY));
  });

  testWidgets('draft notice waits until a change is recorded', (tester) async {
    tester.view.physicalSize = const Size(1240, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _wrap(
        _page(
          account: const AccountItem(
            id: '1',
            name: 'GitHub',
            host: 'github.com',
            username: 'a@b.com',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Change-of-address notice'), findsNothing);

    await tester.pumpWidget(
      _wrap(
        _page(
          account: const AccountItem(
            id: '1',
            name: 'GitHub',
            host: 'github.com',
            username: 'a@b.com',
            outcome: Outcome.changed,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final happenedY = tester.getTopLeft(find.text('What happened?')).dy;
    final noticeY = tester.getTopLeft(find.text('Change-of-address notice')).dy;
    expect(happenedY, lessThan(noticeY));
  });
}
