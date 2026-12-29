import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:telefon_flip/models.dart';
import 'package:telefon_flip/product_search.dart';

Map ad(int id,
        {dynamic p = 700,
        String title = 'iPhone 15 Pro 256GB',
        String text = 'qutusu var'}) =>
    {
      'legacyResourceId': id,
      'id': id,
      'path': '/elanlar/$id',
      'price': p,
      'title': title,
      'description': text
    };
http.Response reply(dynamic x, [int code = 200]) =>
    http.Response.bytes(utf8.encode(x is String ? x : jsonEncode(x)), code);
void main() {
  for (final src in ['tap', 'lal', 'both']) {
    for (final mode in [
      'same',
      'sameTitle',
      'long',
      'missing',
      'second',
      'invalid',
      'copies',
      'distinct',
      'prices',
      'repeat'
    ]) {
      test('$src $mode', () async {
        int t = 0, l = 0;
        final r = await http.runWithClient(
            () => ProductSearch.fetch('Apple',
                tap: src != 'lal', lal: src != 'tap', pages: 2),
            () => MockClient((req) async {
                  final lal = req.url.host.contains('lalafo');
                  final n = lal ? ++l : ++t;
                  if (mode == 'second' && n == 2) return reply('', 503);
                  final base = lal ? 100 : 0;
                  Map row(int i, String title, [dynamic price = 700]) =>
                      ad(base + i, p: price, title: title)
                        ..addAll({'region': 'Bakı', 'city': 'Bakı'});
                  final rows = switch (mode) {
                    'same' => [row(1, 'Apple A'), row(1, 'Apple A')],
                    'sameTitle' => [
                        row(1, 'Apple A'),
                        row(2, 'Apple A')
                          ..addAll({'region': 'Şəki', 'city': 'Şəki'})
                      ],
                    'long' => [
                        row(1, 'Apple MacBook Pro Retina ekran 256 GB'),
                        row(2, 'Apple MacBook Pro Retina ekran 512 GB')
                      ],
                    'missing' => [
                        row(1, 'Apple A'),
                        row(2, 'Apple B')
                          ..remove('legacyResourceId')
                          ..remove('id')
                      ],
                    'invalid' => [row(1, 'Apple A'), row(2, 'Apple B', 'abc')],
                    'copies' => [
                        row(1, 'Apple A kopya'),
                        row(2, 'Apple B replika')
                      ],
                    'prices' => [
                        for (int i = -1; i <= 2; i++) row(i + 3, 'Apple $i', i)
                      ],
                    'distinct' => [
                        row(1, 'Apple A', 700),
                        row(2, 'Apple A', 710)
                      ],
                    _ => [row(1, 'Apple A'), row(2, 'Apple B')]
                  };
                  return reply(lal
                      ? {'items': rows}
                      : {
                          'data': {
                            'adSearch': {
                              'ads': {
                                'nodes': rows,
                                'pageInfo': {
                                  'hasNextPage': true,
                                  'endCursor': 'next'
                                }
                              }
                            }
                          }
                        });
                }));
        final expected =
            ['same', 'missing', 'invalid', 'prices'].contains(mode) ? 1 : 2;

        expect(r.items.length, src == 'both' ? expected * 2 : expected);
        expect(r.items.map((x) => x.uid).toSet().length, r.items.length);
        if (src == 'both')
          expect(r.items.map((x) => x.source).toSet(), Source.values.toSet());
        if (mode == 'copies')
          expect(r.items.every((x) => x.warnings.contains(warnCopy)), true);
        if (mode == 'second') expect(r.errors, isNotEmpty);
      });
    }
  }
}
