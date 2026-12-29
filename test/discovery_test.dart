import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/favorites.dart';
import 'package:telefon_flip/models.dart';
import 'package:telefon_flip/search_service.dart';
import 'package:telefon_flip/screens/discovery_screen.dart';
import 'package:telefon_flip/screens/detail_screen.dart';
import 'package:telefon_flip/screens/results_screen.dart';
import 'package:telefon_flip/ui.dart';

void main() {
  testWidgets('feed opens details, saves and retains results on failed refresh', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ad = Listing(source: Source.lalafo, id: 'discovery-1', title: 'iPhone 15 Pro',
      price: 960, url: 'https://lalafo.az/azerbaijan/ads/id-1', isShop: false,
      city: 'Bakı', description: 'İşlək telefon')..median = 1200;
    var calls = 0;
    var following = 0;
    await tester.pumpWidget(MaterialApp(theme: buildTheme(AppColors.day), home: Scaffold(
      body: DiscoveryScreen(onFollowing: () => following++, loader: () async {
        calls++;
        return calls == 1 ? SearchResult([ad], 18, []) : SearchResult([], 0, ['Şəbəkə xətası']);
      }),
    )));
    await tester.pumpAndSettle();
    expect(find.text('iPhone 15 Pro'), findsOneWidget);
    expect(find.textContaining('elanın qiyməti düşüb'), findsNothing);
    await tester.tap(find.byTooltip('Qiymət dəyişiklikləri'));
    expect(following, 1);
    await tester.ensureVisible(find.text('iPhone 15 Pro'));
    await tester.tap(find.text('iPhone 15 Pro'));
    await tester.pumpAndSettle();
    expect(find.byType(DetailScreen), findsOneWidget);
    await tester.tap(find.text('Saxla'));
    await tester.pumpAndSettle();
    expect(Favorites.instance.isSaved(ad), isTrue);
    Navigator.of(tester.element(find.byType(DetailScreen))).pop();
    await tester.pumpAndSettle();
    final refresh = tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator));
    unawaited(refresh.show());
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.byType(ListingCard), findsOneWidget);
    expect(find.textContaining('Əvvəlki nəticələr'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('slow load after disposal cannot navigate and starts with skeleton', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final pending = Completer<SearchResult>();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: DiscoveryScreen(
      onFollowing: () {}, loader: () => pending.future,
    ))));
    await tester.pump();
    expect(find.byType(Skeleton), findsWidgets);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    pending.complete(SearchResult([], 0, []));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
