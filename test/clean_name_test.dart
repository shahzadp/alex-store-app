// Vendor names carrying Urdu through a lossy sync arrive as "??? ????".
// They must not show question marks on cards or in WhatsApp messages.
import 'package:alex_store/src/models/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('strips trailing question-mark runs from product names', () {
    final p = Product.fromJson({
      'slug': 'beef-koftey-10',
      'name': 'BEEF Koftey ??? ????',
      'category': 'Food & Drinks',
      'price_cents': 120000,
      'in_stock': true,
    });
    expect(p.name, 'BEEF Koftey');
  });

  test('leaves plain names unchanged', () {
    final p = Product.fromJson({
      'slug': 'zinger-burger',
      'name': 'Zinger Burger',
      'category': 'Food & Drinks',
      'price_cents': 55000,
      'in_stock': true,
    });
    expect(p.name, 'Zinger Burger');
  });
}
