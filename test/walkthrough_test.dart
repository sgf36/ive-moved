import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/l10n/app_localizations.dart';
import 'package:ive_moved/models.dart';
import 'package:ive_moved/walkthrough.dart';

void main() {
  final l10n = AppLocalizations(const Locale('en'));

  test('move walkthrough marks import as current before accounts exist', () {
    final steps = buildMoveWalkthrough(
      l10n: l10n,
      phase: GuidePhase.importLogins,
    );
    expect(steps[0].done, isTrue);
    expect(steps[1].current, isTrue);
    expect(steps[1].done, isFalse);
  });

  test('move walkthrough advances after import and mail signals', () {
    final beforeRank = buildMoveWalkthrough(
      l10n: l10n,
      phase: GuidePhase.optionalRank,
      hasAccounts: true,
    );
    expect(beforeRank[1].done, isTrue);
    expect(beforeRank[2].current, isTrue);

    final afterRank = buildMoveWalkthrough(
      l10n: l10n,
      phase: GuidePhase.workList,
      hasAccounts: true,
      hasMailSignals: true,
    );
    expect(afterRank[2].done, isTrue);
    expect(afterRank[3].current, isTrue);
    expect(afterRank.length, 5);
  });

  test('pending vault updates do not mark change-logins done', () {
    final steps = buildMoveWalkthrough(
      l10n: l10n,
      phase: GuidePhase.workList,
      hasAccounts: true,
      hasMailSignals: true,
      hasUnrecorded: true,
    );
    expect(steps.where((step) => step.current), hasLength(1));
    expect(steps[3].current, isTrue);
    expect(steps[3].done, isFalse);
    expect(steps[4].current, isFalse);
  });

  test('vault update is current only after every login is recorded', () {
    expect(
      moveGuidePhase(
        hasAccounts: true,
        hasUnrecorded: true,
        hasMailSignals: true,
        hasVaultPending: true,
      ),
      GuidePhase.workList,
    );
    expect(
      moveGuidePhase(
        hasAccounts: true,
        hasUnrecorded: false,
        hasMailSignals: true,
        hasVaultPending: true,
      ),
      GuidePhase.updateVault,
    );
    final steps = buildMoveWalkthrough(
      l10n: l10n,
      phase: GuidePhase.updateVault,
      hasAccounts: true,
      hasMailSignals: true,
      hasUnrecorded: false,
    );
    expect(steps.where((step) => step.current), hasLength(1));
    expect(steps[3].done, isTrue);
    expect(steps[4].current, isTrue);
  });

  test('setup walkthrough waits on one mail pass', () {
    final empty = buildSetupWalkthrough(
      l10n: l10n,
      hasAccounts: false,
      bothInboxesConnected: false,
      mailRead: false,
    );
    expect(empty, hasLength(3));
    expect(empty[0].current, isTrue);
    expect(empty[0].title, 'Bring in logins');
    expect(empty[1].title, 'Connect both inboxes');

    final connected = buildSetupWalkthrough(
      l10n: l10n,
      hasAccounts: true,
      bothInboxesConnected: true,
      mailRead: false,
    );
    expect(connected[0].done, isTrue);
    expect(connected[2].current, isTrue);

    final done = buildSetupWalkthrough(
      l10n: l10n,
      hasAccounts: true,
      bothInboxesConnected: true,
      mailRead: true,
    );
    expect(done[2].done, isTrue);
    expect(done.where((step) => step.current), isEmpty);
  });

  test('people walkthrough is separate from login steps', () {
    final empty = buildPeopleWalkthrough(
      l10n: l10n,
      hasPeople: false,
      hasNotified: false,
    );
    expect(empty, hasLength(3));
    expect(empty[0].current, isTrue);
    expect(empty[0].title, 'Review the list');

    final ready = buildPeopleWalkthrough(
      l10n: l10n,
      hasPeople: true,
      hasNotified: false,
    );
    expect(ready[0].done, isTrue);
    expect(ready[1].current, isTrue);
    expect(ready.map((step) => step.title), isNot(contains('Change each important login')));
  });

  test('login walkthrough completes when outcome is recorded', () {
    final open = buildLoginWalkthrough(
      l10n: l10n,
      account: AccountItem(
        id: '1',
        name: 'Stripe',
        host: 'stripe.com',
        username: 'a@b.com',
      ),
    );
    expect(open[0].current, isTrue);
    expect(open.every((step) => !step.done), isTrue);

    final done = buildLoginWalkthrough(
      l10n: l10n,
      account: AccountItem(
        id: '1',
        name: 'Stripe',
        host: 'stripe.com',
        username: 'a@b.com',
        outcome: Outcome.changed,
      ),
    );
    expect(done.take(3).every((step) => step.done), isTrue);
    expect(done[3].current, isTrue);
  });

  test('login walkthrough marks switch-address current when steps exist', () {
    final steps = buildLoginWalkthrough(
      l10n: l10n,
      account: AccountItem(
        id: '1',
        name: 'Stripe',
        host: 'stripe.com',
        username: 'a@b.com',
        steps: ['Settings', 'Emails'],
      ),
    );
    expect(steps.where((step) => step.current), hasLength(1));
    expect(steps[0].current, isFalse);
    expect(steps[1].current, isTrue);
  });

  test('login walkthrough starts on asking the provider when channel is email', () {
    final steps = buildLoginWalkthrough(
      l10n: l10n,
      account: const AccountItem(
        id: '1',
        name: 'Cornell',
        host: 'cornell.edu',
        username: 'a@b.com',
        changeChannel: ChangeChannel.email,
      ),
    );
    expect(steps.first.title, 'Ask this provider');
    expect(steps.first.current, isTrue);
    expect(steps[1].current, isFalse);
  });
}
