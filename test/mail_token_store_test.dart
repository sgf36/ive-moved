import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/mail/token_store.dart';

void main() {
  test('stores two Microsoft accounts on the same domain', () async {
    final store = MemoryMailTokenStore();
    await store.save(
      MailTokens(
        provider: MailProvider.microsoft,
        accessToken: 'a',
        refreshToken: 'ra',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        accountEmail: 'one@spencerfields.com',
      ),
    );
    await store.save(
      MailTokens(
        provider: MailProvider.microsoft,
        accessToken: 'b',
        refreshToken: 'rb',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
        accountEmail: 'two@spencerfields.com',
      ),
    );

    final all = await store.loadAll();
    expect(all, hasLength(2));
    final forMs = await store.loadForProvider(MailProvider.microsoft);
    expect(forMs.map((t) => t.accountEmail).toSet(), {
      'one@spencerfields.com',
      'two@spencerfields.com',
    });

    await store.clear(
      provider: MailProvider.microsoft,
      email: 'one@spencerfields.com',
    );
    expect(await store.loadAll(), hasLength(1));
    expect(
      (await store.loadAll()).single.accountEmail,
      'two@spencerfields.com',
    );
  });
}
