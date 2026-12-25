import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/models.dart';
import 'package:telefon_flip/analysis.dart';
import 'package:telefon_flip/favorites.dart';
import 'package:telefon_flip/search_service.dart';
import 'package:telefon_flip/sources.dart';
import 'package:telefon_flip/avto/car_models.dart';
import 'package:telefon_flip/avto/car_store.dart';
import 'package:telefon_flip/bina/bina.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('retained phone description keeps its risk after a failed detail refresh', () async {
    SharedPreferences.setMockInitialValues({});
    Listing phone(int price) => Listing(source: Source.tapaz, id: '701', title: 'iPhone 15 Pro 256 GB', price: price, url: 'https://tap.az/elanlar/701', isShop: false, city: 'Bakı');
    final old = phone(1000)..description = 'Face ID işləmir';
    analyzeText(old);
    final store = Favorites.instance;
    await store.toggle(old);
    await store.setNote(old.uid, 'Qeyd');
    final fresh = phone(900)..warnings.add(warnDetailFailed);
    await store.refreshFrom([fresh]);
    final saved = store.items.singleWhere((e) => e.listing.uid == old.uid);
    expect(saved.listing.redFlags, isNotEmpty);
    expect(saved.listing.warnings, contains(warnDetailFailed));
    expect(saved.savedPrice, 1000);
    expect(saved.note, 'Qeyd');
  });
  test('hidden risky search result still updates a saved listing', () async {
    final old = Listing(source: Source.lalafo, id: '702', title: 'iPhone 15 Pro 256 GB', price: 1000, url: 'https://lalafo.az/ads/id-702', isShop: false, city: 'Bakı');
    await Favorites.instance.toggle(old);
    final result = await http.runWithClient(() => SearchService.run(SearchFilters(sources: {Source.lalafo}, minDiscount: 0, maxAgeHours: 0), pages: 1), () => MockClient((_) async => http.Response.bytes(utf8.encode(jsonEncode({'items': [
      {'id': 702, 'title': 'iPhone 15 Pro 256 GB', 'price': 900, 'description': 'Face ID işləmir'}
    ]})), 200)));
    expect(result.items, isEmpty);
    expect(result.observedItems.single.id, '702');
    await Favorites.instance.refreshFrom(result.observedItems);
    final saved = Favorites.instance.items.singleWhere((e) => e.listing.id == '702');
    expect(saved.listing.price, 900);
    expect(saved.listing.redFlags, isNotEmpty);
  });
  test('short car update preserves known risk while updating mileage', () async {
    CarListing car(int km) => CarListing(id: '703', title: 'BMW', url: '', price: 20000, mileageKm: km);
    final old = car(90000)..description = 'Mühərrik işləmir'..redFlags = ['Mühərrik işləmir'];
    await CarStore.instance.toggleFavorite(old);
    await CarStore.instance.refreshFrom([car(95000)]);
    final saved = CarStore.instance.favorites.single.car;
    expect(saved.mileageKm, 95000);
    expect(saved.redFlags, isNotEmpty);
    final restored = CarListing.fromJson(saved.toJson());
    expect(restored.redFlags, saved.redFlags);
    expect(restored.description, old.description);
    expect(restored.detailsLoaded, isFalse);
  });
  test('same home price still refreshes room and location metadata', () async {
    final old = HomeListing(id: '704', path: '/items/704', price: 170000, rooms: 2, location: 'Köhnə')..description = 'Saxlanmış təsvir';
    await HomeStore.instance.toggleFavorite(old);
    await HomeStore.instance.refreshFrom([HomeListing(id: '704', path: '/items/704', price: 170000, rooms: 3, location: 'Yeni')]);
    final saved = HomeStore.instance.favorites.single;
    expect(saved.rooms, 3);
    expect(saved.location, 'Yeni');
    expect(saved.description, old.description);
  });
}
