// The published catalog comes from Supabase's REST API, which wraps the
// stored file in a JSON array: [{"content": "<catalog.json>"}]. Unwrapping is
// the one part of the transport testable without a server, and getting it
// wrong means every launch silently keeps the last cached catalog.
import 'dart:convert';
import 'dart:io';

import 'package:alex_store/src/services/catalog_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a REST envelope is unwrapped to the stored file', () {
    final stored = jsonEncode({'products': [], 'collections': []});
    final body = jsonEncode([
      {'content': stored}
    ]);
    expect(unwrapCatalogBody(body), stored);
  });

  test('a plain catalog body passes through untouched', () {
    final stored = jsonEncode({'products': [], 'collections': []});
    expect(unwrapCatalogBody(stored), stored);
  });

  test('an empty envelope means nothing was published yet', () {
    expect(() => unwrapCatalogBody('[]'), throwsA(isA<HttpException>()));
  });

  test('an envelope without content is rejected', () {
    expect(
      () => unwrapCatalogBody(jsonEncode([
        {'content': ''}
      ])),
      throwsA(isA<HttpException>()),
    );
  });
}
