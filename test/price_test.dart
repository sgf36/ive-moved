import 'package:flutter_test/flutter_test.dart';
import 'package:ive_moved/price.dart';

void main() {
  test('en_GB formats pounds', () {
    final price = PriceSource(localeName: 'en_GB').formatted;
    expect(price, contains('49.99'));
    expect(price, contains('£'));
  });

  test('en_US formats dollars', () {
    final price = PriceSource(localeName: 'en_US').formatted;
    expect(price, contains('49.99'));
    expect(price, contains('\$'));
  });

  test('de_DE formats euros', () {
    final price = PriceSource(localeName: 'de_DE').formatted;
    expect(price.contains('49,99') || price.contains('49.99'), isTrue);
    expect(price, contains('€'));
  });

  test('ja formats yen', () {
    final price = PriceSource(localeName: 'ja').formatted;
    expect(price, contains('¥'));
    // Yen often rounds to whole units.
    expect(price.contains('50') || price.contains('49'), isTrue);
  });
}
