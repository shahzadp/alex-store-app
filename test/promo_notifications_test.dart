// The promo rotation is content, so what matters is that it is a rotation:
// several distinct, non-empty offers rather than one repeated every day.
import 'package:alex_store/src/services/promo_notifications.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the daily promo rotates through several distinct, non-empty messages',
      () {
    expect(promoNotifications.length, greaterThan(1));
    expect(
      promoNotifications.map((p) => p.title).toSet().length,
      promoNotifications.length,
      reason: 'two promos with the same title would read as a repeat',
    );
    for (final promo in promoNotifications) {
      expect(promo.title.trim(), isNotEmpty);
      expect(promo.body.trim(), isNotEmpty);
    }
  });
}
