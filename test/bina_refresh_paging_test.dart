import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/bina/bina.dart';
import 'package:telefon_flip/screens/bina_screen.dart';
import 'package:telefon_flip/ui.dart';

http.Response page(int id, bool more) => http.Response(jsonEncode({'data': {'itemsConnection': {
  'totalCount': 3, 'pageInfo': {'hasNextPage': more, 'endCursor': '$id'},
  'edges': [{'node': {'id': id, 'price': {'total': 100000}, 'path': '/items/$id'}}]
}}}), 200);

void main() {
  for (final failRefresh in [false, true]) {
    testWidgets('refresh supersedes an old second page, failure=$failRefresh', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(500, 1800);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      var requests = 0;
      final oldPage = Completer<http.Response>();
      await http.runWithClient(() async {
        await t.pumpWidget(MaterialApp(theme: buildTheme(AppColors.night), home: BinaResultsScreen(filters: BinaFilters())));
        await t.pumpAndSettle();
        expect(find.text('Daha çox göstər'), findsOneWidget);
        await t.tap(find.text('Daha çox göstər'));
        await t.pump();
        expect(requests, 2);
        final reload = t.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh();
        await t.pumpAndSettle();
        await reload;
        oldPage.complete(page(2, false));
        await t.pumpAndSettle();
        final ids = t.widgetList<HomeCard>(find.byType(HomeCard)).map((w) => w.l.id).toList();
        expect(ids, [failRefresh ? '1' : '3']);
        expect(requests, 3);
        if (failRefresh) {
          await t.drag(find.byType(ListView), const Offset(0, -100));
          await t.pumpAndSettle();
          expect(requests, 3, reason: 'scrolling must not retry a failed request');
        }
      }, () => MockClient((_) async {
        requests++;
        if (requests == 1) return page(1, true);
        if (requests == 2) return oldPage.future;
        return failRefresh ? http.Response('', 503) : page(3, false);
      }));
    });
  }
}
