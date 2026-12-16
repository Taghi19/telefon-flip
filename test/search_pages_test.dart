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
      maxAgeHours: 48,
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
            final now = DateTime.now();
            final rows = n == 1
                ? items
                : [
                    for (int id in [2, 3])
                      ad(id)
                        ..addAll({
                          'updatedAt': now.toIso8601String(),
                          'created_time': now.millisecondsSinceEpoch ~/ 1000
                        })
                  ];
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
    for (final mode in ['fresh', 'mixed', 'old', 'vip', 'noDate', 'reverse']) {
      test('$s $mode', () async {
        Map row(int id, int hours) {
          final date = DateTime.now().subtract(Duration(hours: hours));
          return ad(id)
            ..addAll({
              'updatedAt': date.toIso8601String(),
              'created_time': date.millisecondsSinceEpoch ~/ 1000,
              'kinds': ifVip(mode)
            });
        }

        final first = switch (mode) {
          'fresh' => [row(1, 1), row(4, 2)],
          'old' => [row(1, 80), row(4, 100)],
          'noDate' => [ad(1), ad(4)],
          'reverse' => [row(1, 1), row(4, 80)],
          _ => [row(1, 80), row(4, 1)]
        };
        final r = await run({s}, first, pages: 2);

        expect(r.items.length,
            switch (mode) { 'fresh' || 'noDate' => 4, 'old' => 2, _ => 3 });
      });
    }
  }
  for (final src in Source.values) {
    for (final p in [149, 150, 151, 999, 1000]) {
      test('price $src $p', () async {
        final r = await run({src}, [ad(1, p: p)]);
        expect(r.items.length, p >= 150 ? 1 : 0);
      });
    }
  }
}

List<String> ifVip(String s) => s == 'vip' ? ['VIPPED'] : [];
