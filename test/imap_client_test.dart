import 'package:enough_mail/enough_mail.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/imap_client.dart';
import 'package:ive_moved/mail/providers.dart';

void main() {
  test('IMAP hosts for catalog providers', () {
    expect(imapHostFor(MailProvider.icloud), 'imap.mail.me.com');
    expect(imapHostFor(MailProvider.yahoo), 'imap.mail.yahoo.com');
    expect(imapHostFor(MailProvider.aol), 'imap.aol.com');
    expect(imapHostFor(MailProvider.zoho), 'imap.zoho.com');
    expect(imapHostFor(MailProvider.fastmail), 'imap.fastmail.com');
    expect(imapHostFor(MailProvider.gmx), 'imap.gmx.com');
    expect(usesImap(MailProvider.icloud), isTrue);
    expect(usesImap(MailProvider.microsoft), isFalse);
  });

  test('OAuth providers reject default IMAP host lookup', () {
    expect(
      () => imapHostFor(MailProvider.google),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('other IMAP requires an explicit host', () {
    expect(
      () => resolveImapHost(provider: MailProvider.other),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      resolveImapHost(
        provider: MailProvider.other,
        imapHost: 'imap.example.com',
      ),
      'imap.example.com',
    );
  });

  test('detectMailProvider maps common consumer domains', () {
    expect(detectMailProvider('a@gmail.com'), MailProvider.google);
    expect(detectMailProvider('a@googlemail.com'), MailProvider.google);
    expect(detectMailProvider('a@outlook.com'), MailProvider.microsoft);
    expect(detectMailProvider('a@hotmail.com'), MailProvider.microsoft);
    expect(detectMailProvider('a@icloud.com'), MailProvider.icloud);
    expect(detectMailProvider('a@me.com'), MailProvider.icloud);
    expect(detectMailProvider('a@yahoo.co.uk'), MailProvider.yahoo);
    expect(detectMailProvider('a@aol.com'), MailProvider.aol);
    expect(detectMailProvider('a@fastmail.com'), MailProvider.fastmail);
    expect(detectMailProvider('a@zoho.com'), MailProvider.zoho);
    expect(detectMailProvider('a@gmx.de'), MailProvider.gmx);
    expect(detectMailProvider('a@mail.com'), MailProvider.gmx);
    expect(detectMailProvider('a@company.edu'), MailProvider.other);
  });

  test('oauth providers are listed before IMAP in the catalog', () {
    expect(oauthProviders.every((s) => s.usesOAuth), isTrue);
    expect(imapProviders.every((s) => s.usesImap), isTrue);
    expect(oauthProviders.first.id, MailProvider.microsoft);
  });

  test('IMAP scans archive and custom folders, not trash or junk', () {
    Mailbox box(String name, List<MailboxFlag> flags) => Mailbox(
          encodedName: name,
          encodedPath: name,
          flags: flags,
          pathSeparator: '/',
        );
    expect(
      imapFolderShouldScan(box('INBOX', [MailboxFlag.inbox])),
      isTrue,
    );
    expect(
      imapFolderShouldScan(box('Archive', [MailboxFlag.archive])),
      isTrue,
    );
    expect(
      imapFolderShouldScan(box('Career & Networking', [MailboxFlag.select])),
      isTrue,
    );
    expect(
      imapFolderShouldScan(box('Sent Messages', [MailboxFlag.sent])),
      isTrue,
    );
    expect(
      imapFolderShouldScan(box('Trash', [MailboxFlag.trash])),
      isFalse,
    );
    expect(
      imapFolderShouldScan(box('Junk', [MailboxFlag.junk])),
      isFalse,
    );
    expect(
      imapFolderShouldScan(box('Deleted Messages', [MailboxFlag.select])),
      isFalse,
    );
  });
}
