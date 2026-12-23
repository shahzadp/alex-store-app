// A vendor's profile link is stored as a full URL but shown as a platform and
// a handle. The raw URL (tracking query and all) must never reach the card.
import 'package:alex_store/src/models/catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseVendorLink', () {
    test('TikTok becomes the platform and its @handle', () {
      final link = parseVendorLink(
        'https://www.tiktok.com/@mughal.pakwan.fro?_r=1&_t=ZS-9CRfEs1dvL0',
      );
      expect(link, isNotNull);
      expect(link!.platform, 'TikTok');
      expect(link.handle, '@mughal.pakwan.fro');
      expect(link.label, '@mughal.pakwan.fro');
      expect(
        link.url,
        'https://www.tiktok.com/@mughal.pakwan.fro?_r=1&_t=ZS-9CRfEs1dvL0',
      );
    });

    test('other known networks are named, not left as a host', () {
      expect(parseVendorLink('https://instagram.com/alex.store')!.platform,
          'Instagram');
      expect(parseVendorLink('https://instagram.com/alex.store')!.handle,
          '@alex.store');
      expect(parseVendorLink('https://youtube.com/@alexstore')!.platform,
          'YouTube');
      expect(parseVendorLink('https://youtube.com/@alexstore')!.handle,
          '@alexstore');
      expect(parseVendorLink('https://x.com/alexstore')!.platform, 'X');
      expect(parseVendorLink('https://x.com/alexstore')!.handle,
          '@alexstore');
    });

    test('the portfolio is its own platform, not a raw github host', () {
      final link = parseVendorLink('https://shahzadp.github.io/portfolio/');
      expect(link!.platform, 'Portfolio');
      expect(link.handle, 'shahzadp.github.io');
    });

    test('an unknown site falls back to its readable host', () {
      final link = parseVendorLink('https://www.example-shop.com/profile/me');
      expect(link!.platform, 'Example-shop.com');
      expect(link.handle, isEmpty);
      expect(link.label, 'Example-shop.com');
    });

    test('missing, blank or non-http values are no link at all', () {
      expect(parseVendorLink(null), isNull);
      expect(parseVendorLink(''), isNull);
      expect(parseVendorLink('   '), isNull);
      expect(parseVendorLink('mughal.pakwan.fro'), isNull);
      expect(parseVendorLink('mailto:hello@example.com'), isNull);
    });
  });

  test('a vendor check mark reads only the two known tiers', () {
    expect(parseVendorCheck('gold'), VendorCheck.gold);
    expect(parseVendorCheck('BLUE'), VendorCheck.blue);
    expect(parseVendorCheck('green'), isNull);
    expect(parseVendorCheck(null), isNull);

    final profile = VendorProfile.fromJson(<String, dynamic>{
      'name': 'Mughal Pakwan',
      'verified': 'blue',
    });
    expect(profile.check, VendorCheck.blue);
  });

  test('vendor order follows the catalog, not the alphabet', () {
    final catalog = Catalog.fromJson(<String, dynamic>{
      'store': {'name': 'Alex Store', 'whatsapp': '923288304524'},
      'products': <dynamic>[],
      'collections': <dynamic>[],
      'vendors': [
        {'name': 'Sikander Mughal'},
        {'name': 'Mughal Pakwan'},
      ],
      'search_model': '',
    });
    expect(
      catalog.vendors.map((v) => v.name),
      ['Sikander Mughal', 'Mughal Pakwan'],
    );
    expect(
      catalog.orderedVendorNames,
      ['Sikander Mughal', 'Mughal Pakwan'],
    );
  });

  test('VendorProfile reads link_url and keeps the contact greeting', () {
    final profile = VendorProfile.fromJson(<String, dynamic>{
      'name': 'Mughal Pakwan',
      'description': 'Frozen Foods',
      'image_url': null,
      'whatsapp': '923707293980',
      'link_url': 'https://www.tiktok.com/@mughal.pakwan.fro',
    });
    expect(profile.link!.platform, 'TikTok');
    expect(profile.link!.handle, '@mughal.pakwan.fro');
    expect(
      profile.orderMessage,
      'Assalam-o-Alaikum, Mughal Pakwan se order karna hai.',
    );
  });
}
