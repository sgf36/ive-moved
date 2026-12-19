import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/store.dart';

void main() {
  test('outbox replace drops synced cards', () async {
    final store = MemoryStore();
    await store.savePlaybookCard({
      'host': 'a.com',
      'path': '/x',
      'steps': <String>['One'],
      'result': 'changed',
    });
    await store.savePlaybookCard({
      'host': 'b.com',
      'path': '/y',
      'steps': <String>['Two'],
      'result': 'changed',
    });
    expect(await store.loadPlaybookOutbox(), hasLength(2));
    await store.replacePlaybookOutbox([
      {
        'host': 'b.com',
        'path': '/y',
        'steps': <String>['Two'],
        'result': 'changed',
      },
    ]);
    final left = await store.loadPlaybookOutbox();
    expect(left, hasLength(1));
    expect(left.single['host'], 'b.com');
  });
}
