import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:telefon_flip/avto/car_models.dart';
import 'package:telefon_flip/screens/avto_screen.dart';
import 'package:telefon_flip/ui.dart';

void main() {
  testWidgets('newest order restores the source order after price sort', (t) async {
    t.view.physicalSize = const Size(500, 2200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final a = CarListing(id: 'a', title: 'First', price: 18000, url: '');
    final b = CarListing(id: 'b', title: 'Second', price: 14000, url: '');
    final c = CarListing(id: 'c', title: 'Third', price: 17000, url: '');
    final result = CarSearchResult([b,c,a], 3, [], sourceOrder: ['a','b','c']);
    await t.pumpWidget(MaterialApp(theme: buildTheme(AppColors.night), home: AvtoResultsScreen(result: result, filters: CarFilters())));
    await t.pumpAndSettle();
    List<String> ids() => t.widgetList<CarCard>(find.byType(CarCard)).map((w) => w.l.id).toList();
    expect(ids(), ['a','b','c']);
    await t.tap(find.text('Ən təzə'));
    await t.pumpAndSettle();
    await t.tap(find.text('Qiymət: ucuzdan bahaya'));
    await t.pumpAndSettle();
    expect(ids(), ['b','c','a']);
    await t.tap(find.text('Qiymət: ucuzdan bahaya'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ən təzə'));
    await t.pumpAndSettle();
    expect(ids(), ['a','b','c']);
  });
}
