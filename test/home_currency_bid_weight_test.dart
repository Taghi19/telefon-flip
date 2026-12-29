import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/bina/bina.dart';
import 'package:telefon_flip/bid.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('saved home compares only matching currencies and deal types', () async {
    HomeListing home(int price, {String currency = 'AZN', bool rent = false}) => HomeListing(
      id: '765', path: '/items/765', price: price, currency: currency, isLeased: rent);
    SharedPreferences.setMockInitialValues({'home_favorites_v1': jsonEncode([
      {'l': home(170000).toJson(), 'p': 170000}
    ])});
    final store = HomeStore.instance;
    await store.load();
    await store.refreshFrom([home(100000)]);
    expect(store.dropOf(store.favorites.single), 70000);
    await store.refreshFrom([home(100000, currency: 'USD')]);
    expect(store.favorites.single.currency, 'USD');
    expect(store.dropOf(store.favorites.single), isNull);
    await store.refreshFrom([home(800, rent: true)]);
    expect(store.dropOf(store.favorites.single), isNull);
    await store.refreshFrom([home(160000)]);
    expect(store.dropOf(store.favorites.single), 10000);
    for (final invalid in [0, -200]) {
      await store.refreshFrom([home(invalid)]);
      expect(store.favorites.single.price, 160000);
    }
    final prefs = await SharedPreferences.getInstance();
    final saved = (jsonDecode(prefs.getString('home_favorites_v1')!) as List).single;
    expect(saved['p'], 170000);
    expect(saved['savedCurrency'], 'AZN');
    expect(saved['savedDeal'], 'sale');
  });
  test('invalid custom weight cannot change catalogue or disk', () async {
    SharedPreferences.setMockInitialValues({});
    final store = BidStore.instance;
    final valid = CatalogItem.custom(name: 'Weight Test', kg: 0.75, phone: false);
    await store.addCustom(valid);
    final prefs = await SharedPreferences.getInstance();
    final before = prefs.getString('bid_custom_v1');
    for (final kg in [0.0, -2.0, double.nan, double.infinity]) {
      await expectLater(store.addCustom(CatalogItem.custom(name: 'Weight Test', kg: kg, phone: false)), throwsFormatException);
      expect(store.custom.single.kg, 0.75);
      expect(prefs.getString('bid_custom_v1'), before);
    }
  });
}
