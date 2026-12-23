// The catalog's tints were chosen for the old light theme. On the dark
// storefront they must stay a hint, never a purple-white block behind a
// loading image.
import 'package:alex_store/src/widgets/product_image.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a pastel catalog tint stays dark', () {
    for (final tint in ['#D9CCEA', '#E3D6EE', '#CFC3E3']) {
      final color = tintOrFallback(tint, 0);
      expect(
        color.computeLuminance(),
        lessThan(0.1),
        reason: '$tint painted $color',
      );
    }
  });

  test('no tint uses the dark fallback', () {
    expect(tintOrFallback(null, 0).computeLuminance(), lessThan(0.05));
  });
}
