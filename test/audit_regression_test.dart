import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/analysis.dart';
import 'package:telefon_flip/avto/car_ai.dart';
import 'package:telefon_flip/avto/car_models.dart';
import 'package:telefon_flip/favorites.dart';
import 'package:telefon_flip/models.dart';
import 'package:telefon_flip/product_search.dart';
import 'package:telefon_flip/settings.dart';

Listing ad(String title, {int id = 1, int price = 800, DateTime? updatedAt}) =>
    Listing(
        source: Source.tapaz,
        updatedAt: updatedAt,
        id: '$id',
        url: '',
        title: title,
        price: price,
        isShop: false);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('A malformed saved row does not erase the next row', () async {
    Map row(int id) => SavedItem(
            listing: ad('iPhone 15', id: id),
            savedAt: DateTime.now(),
            savedPrice: 800)
        .toJson();
    final raw = jsonEncode([
      row(1),
      {
        'listing': {'source': 'broken'}
      },
      row(3)
    ]);
    SharedPreferences.setMockInitialValues(
        {'saved_items_v1': raw, 'filters': '{"minPrice":250}'});
    final f = Favorites.instance;
    await f.load();
    expect(f.items.map((x) => x.listing.id), ['1', '3']);
    await f.insertAt(0, f.items.first);
    expect(f.count, 2);
    expect(
        (await SharedPreferences.getInstance())
            .getString('saved_items_v1_recovery'),
        raw);
    final changed = ad('iPhone 15')
      ..median = 1400
      ..redFlags = ['Risk'];
    await f.refreshFrom([changed]);
    expect(f.items.first.listing.redFlags, ['Risk']);
    expect(f.items.first.listing.median, 1400);
    final filter = await AppSettings.loadFilters();
    expect(filter.sources, Source.values.toSet());
    expect(filter.minPrice, 250);
  });
  test('Console spelling, services and games', () {
    final tokens = ProductSearch.tokens('PlayStation 5');
    expect(ProductSearch.titleMatches(ad('PS5 Slim'), tokens), true);
    for (final name in ['PS5 GTA 5', 'PlayStation 5 kirayə', 'PS5 balans']) {
      expect(ProductSearch.isAccessory(ad(name), tokens), true);
    }
    expect(
        ProductSearch.isAccessory(
            ad('PS5 GTA 5'), ProductSearch.tokens('PS5 GTA 5')),
        false);
  });
  test('VIN model and invalid check digit cannot be confirmed', () {
    final c = CarListing(
        id: '1', title: 'Honda Civic', year: 2003, url: '', price: 12000);
    expect(
        VinCheck.mismatches(
            c, VinInfo(make: 'Honda', model: 'Accord', year: 2003)),
        isNotEmpty);
    expect(VinInfo(make: 'Honda', error: 'VIN').ok, false);
  });
  test('Phone filters respect exact time, discounts, variants and storage', () {
    final a = ad('iPhone 15 Pro 256GB')..median = 1000;
    final filter = SearchFilters(minDiscount: 20);
    expect(matchesFilters(a, filter), true);
    final old = ad(a.title,
        updatedAt:
            DateTime.now().subtract(const Duration(hours: 48, minutes: 1)))
      ..median = 1000;
    expect(matchesFilters(old, filter), false);
    expect(
        matchesFilters(ad('iPhone Air 256GB'),
            SearchFilters(generations: {'13'}, minDiscount: 0)),
        false);
    expect(parseModel('iPhone 17 Pro Max 1 TB')?.storage, '1TB');
    final group =
        List.generate(6, (i) => ad('iPhone 15 Pro 256GB', id: i, price: 850));
    assignMedians(group);
    expect(group.first.median, 850);
  });
}
