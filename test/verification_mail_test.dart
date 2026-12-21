import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/verification_mail.dart';

void main() {
  final now = DateTime.utc(2026, 12, 21, 15);

  test('keeps GitHub verification in either inbox', () {
    final hits = verificationMailsFor(
      now: now,
      host: 'github.com',
      accountName: 'GitHub',
      messages: [
        RecentMail(
          mailboxEmail: 'old@example.com',
          from: 'noreply@github.com',
          subject: 'Verify your email address',
          preview: 'Your code is 482193',
          received: now.subtract(const Duration(minutes: 4)),
        ),
        RecentMail(
          mailboxEmail: 'new@example.com',
          from: 'shop@store.example',
          subject: 'Your order',
          received: now,
        ),
      ],
    );
    expect(hits, hasLength(1));
    expect(hits.single.from, 'noreply@github.com');
    expect(extractVerifyCode(hits.single.preview), '482193');
  });

  test('keeps a confirm link mailed to the new address', () {
    final hits = verificationMailsFor(
      now: now,
      host: 'netflix.com',
      accountName: 'Netflix',
      messages: [
        RecentMail(
          mailboxEmail: 'new@example.com',
          from: 'info@mailer.netflix.com',
          subject: 'Confirm your email',
          preview: 'Tap https://www.netflix.com/confirm?token=abc',
          received: now,
        ),
      ],
    );
    expect(hits, hasLength(1));
    expect(
      extractFirstHttps(hits.single.preview),
      'https://www.netflix.com/confirm?token=abc',
    );
  });

  test('drops unrelated mail and stale messages', () {
    final hits = verificationMailsFor(
      now: now,
      host: 'github.com',
      messages: [
        RecentMail(
          mailboxEmail: 'old@example.com',
          from: 'news@other.example',
          subject: 'Hello',
          received: now,
        ),
        RecentMail(
          mailboxEmail: 'old@example.com',
          from: 'noreply@github.com',
          subject: 'Verify your email',
          received: now.subtract(const Duration(days: 10)),
        ),
      ],
    );
    expect(hits, isEmpty);
  });

  test('mailboxCoversEmail matches ignoring case', () {
    expect(
      mailboxCoversEmail(['Alex@OldMail.example'], 'alex@oldmail.example'),
      isTrue,
    );
    expect(mailboxCoversEmail(['new@x.com'], 'old@x.com'), isFalse);
  });

  test('mailboxCoversTarget uses confirmed aliases, not same-domain guess', () {
    expect(
      mailboxCoversTarget(
        ['spencer@spencerfields.com'],
        'sgf36@spencerfields.com',
        oldEmail: 'sgf36@cornell.edu',
        newEmail: 'sgf36@spencerfields.com',
      ),
      isFalse,
    );
    expect(
      mailboxCoversTarget(
        ['spencer@spencerfields.com'],
        'sgf36@spencerfields.com',
        oldEmail: 'sgf36@cornell.edu',
        newEmail: 'sgf36@spencerfields.com',
        aliases: const {'spencer@spencerfields.com': 'arriving'},
      ),
      isTrue,
    );
    expect(
      mailboxCoversTarget(
        ['spencer@spencerfields.com'],
        'sgf36@cornell.edu',
        oldEmail: 'sgf36@cornell.edu',
        newEmail: 'sgf36@spencerfields.com',
        aliases: const {'spencer@spencerfields.com': 'arriving'},
      ),
      isFalse,
    );
  });

  test('unmatched mailbox waits for an alias answer before joining the move', () {
    const connected = ['spencer@spencerfields.com'];
    expect(
      mailboxAliasPending(
        connected: connected,
        oldEmail: 'sgf36@cornell.edu',
        newEmail: 'sgf36@spencerfields.com',
      ),
      isTrue,
    );
    expect(
      mailboxParticipatesInMove(
        mailboxEmail: 'spencer@spencerfields.com',
        oldEmail: 'sgf36@cornell.edu',
        newEmail: 'sgf36@spencerfields.com',
      ),
      isFalse,
    );
    expect(
      mailboxParticipatesInMove(
        mailboxEmail: 'spencer@spencerfields.com',
        oldEmail: 'sgf36@cornell.edu',
        newEmail: 'sgf36@spencerfields.com',
        aliases: const {'spencer@spencerfields.com': 'arriving'},
      ),
      isTrue,
    );
    expect(
      mailboxParticipatesInMove(
        mailboxEmail: 'spencer@spencerfields.com',
        oldEmail: 'sgf36@cornell.edu',
        newEmail: 'sgf36@spencerfields.com',
        aliases: const {'spencer@spencerfields.com': 'none'},
      ),
      isFalse,
    );
    expect(
      mailboxAliasPending(
        connected: connected,
        oldEmail: 'sgf36@cornell.edu',
        newEmail: 'sgf36@spencerfields.com',
        aliases: const {'spencer@spencerfields.com': 'arriving'},
      ),
      isFalse,
    );
  });
}
