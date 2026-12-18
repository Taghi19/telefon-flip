import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:telefon_flip/models.dart';
import 'package:telefon_flip/search_service.dart';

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
Future<SearchResult> run(Set<Source> sources, List items,
    {int pages = 1,
    String mode = '',
    String kw = '',
    bool hide = false,
    Source? down}) async {
  final f = SearchFilters(
      sources: sources,
      keywords: kw,
      minDiscount: 0,
      maxAgeHours: 0,
      hideRedFlags: hide);
  final calls = <Source, int>{};
  final r = await http.runWithClient(
      () => SearchService.run(f, pages: pages),
      () => MockClient((req) async {
            if (req.url.path.startsWith('/elanlar/')) {
              if (mode == 'gone') return reply('', 410);
              if (mode == 'blank') return reply('<html></html>');
              final data = {
                'props': {
                  'pageProps': {
                    'apolloState': {
                      'a': {
                        '__typename': 'Ad',
                        'body': mode == 'risk' ? 'ekran sınıq' : 'qutusu var'
                      }
                    }
                  }
                }
              };
              return reply(
                  '<script id="__NEXT_DATA__" type="application/json">${jsonEncode(data)}</script>');
            }
            final src =
                req.url.host.contains('lalafo') ? Source.lalafo : Source.tapaz;
            final n = calls[src] = (calls[src] ?? 0) + 1;
            if (mode == 'offline') throw http.ClientException('offline');
            if (src == down || mode == 'page2' && n == 2) return reply('', 503);
            if (mode == 'wrong') return reply({'error': 'unknown'});
            final rows = n == 1 ? items : [ad(2), ad(3)];
            return reply(src == Source.lalafo
                ? {'items': rows}
                : {
                    'data': {
                      'adSearch': {
                        'ads': {
                          'nodes': rows,
                          'pageInfo': {
                            'hasNextPage': n < pages,
                            'endCursor': 'p$n'
                          }
                        }
                      }
                    }
                  });
          }));
  expect(f.keywords, kw);
  return r;
}

void main() {
  for (final s in Source.values) {
    for (final mode in [
      'normal',
      'repeat',
      'page2',
      'offline',
      'mixed',
      'wrong',
      'priceFormats',
      'missingId',
      'kw',
      'empty',
      'sort'
    ]) {
      test('$s $mode', () async {
        final a = [ad(1), ad(2)];
        final r = await run(
            mode == 'mixed' ? Source.values.toSet() : {s},
            switch (mode) {
              'priceFormats' => [...a, ad(3, p: '700'), ad(4, p: 'abc')],
              'missingId' => [
                  ...a,
                  ad(4)
                    ..remove('id')
                    ..remove('legacyResourceId')
                ],
              'empty' => [],
              'sort' => [ad(1, p: 950), ad(2, p: 600), ad(3, p: 750)],
              _ => a
            },
            pages: ['repeat', 'page2'].contains(mode) ? 2 : 1,
            mode: mode,
            kw: mode == 'kw' ? 'qutusu var' : '',
            down: mode == 'mixed' ? s : null);

        if (['offline', 'mixed', 'wrong', 'page2'].contains(mode))
          expect(r.errors, isNotEmpty);
        expect(
            r.items.length,
            switch (mode) {
              'empty' || 'offline' || 'wrong' => 0,
              'repeat' || 'sort' || 'priceFormats' => 3,
              _ => 2
            });
        if (mode == 'sort')
          expect(r.items.map((x) => x.price), [600, 750, 950]);
        if (mode == 'mixed') expect(r.items.every((x) => x.source != s), true);
        if (mode == 'repeat') expect(r.scanned, 3);
      });
    }
  }
  test('same numeric id', () async {
    final r = await run(Source.values.toSet(), [ad(1)]);
    expect(r.items.map((x) => x.uid).toSet().length, 2);
  });
  for (final mode in ['gone', 'blank', 'risk']) {
    test('detail $mode', () async {
      final r = await run({Source.tapaz}, [ad(1)], mode: mode, hide: true);

      if (mode == 'risk') {
        expect(r.items, isEmpty);
      } else {
        expect(r.items.single.warnings, isNotEmpty);
      }
    });
  }
}
