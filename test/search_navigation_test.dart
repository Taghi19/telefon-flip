import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/screens/search_screen.dart';
import 'package:telefon_flip/screens/avto_screen.dart';
import 'package:telefon_flip/screens/results_screen.dart';
import 'package:telefon_flip/ui.dart';

void main() {
  for (final car in [false, true]) {
    testWidgets('late ${car ? "car" : "phone"} search waits on its own tab', (t) async {
      SharedPreferences.setMockInitialValues({'pages': 1});
      t.view.physicalSize = const Size(500, 2200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      bool active = true;
      late StateSetter update;
      final response = Completer<http.Response>();
      var calls = 0;
      await http.runWithClient(() async {
        await t.pumpWidget(MaterialApp(theme: buildTheme(AppColors.night), home: StatefulBuilder(builder: (context, set) {
          update = set;
          return TickerMode(enabled: active, child: car ? const AvtoScreen() : const SearchScreen());
        })));
        await t.pumpAndSettle();
        await t.tap(find.text(car ? 'Maşın axtar' : 'Axtar'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 100));
        expect(calls, greaterThan(0));
        update(() => active = false);
        await t.pump();
        response.complete(http.Response(car ? '' : '{"data":{"adSearch":{"ads":{"nodes":[]}}},"items":[]}', 200));
        await t.pumpAndSettle();
        expect(find.byType(ResultsScreen), findsNothing);
        expect(find.byType(AvtoResultsScreen), findsNothing);
        expect(find.text('Hazır nəticələrə bax'), findsOneWidget);
        update(() => active = true);
        await t.pumpAndSettle();
        await t.tap(find.text('Hazır nəticələrə bax'));
        await t.pumpAndSettle();
        expect(car ? find.byType(AvtoResultsScreen) : find.byType(ResultsScreen), findsOneWidget);
      }, () => MockClient((_) async { calls++; return response.future; }));
    });
  }
}
