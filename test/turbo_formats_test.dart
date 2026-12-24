import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:telefon_flip/avto/car_models.dart';
import 'package:telefon_flip/avto/turbo.dart';

String card(String price, String attrs) => '''
<div class="products-i"><a class="products-i__link" href="/autos/123-bmw"></a>
<div class="products-i__price">$price</div><div class="products-i__name">BMW 320</div>
<div class="products-i__attributes">$attrs</div></div>''';

void main() {
  for (final input in ['18 500 ₼', '18\u00a0500 AZN', '18\u202f500 ₼',
    '18 500,00 ₼', '18.500,00 AZN', '18,500.00 AZN', '≈ 18 500 ₼',
    '18 500 ₼ / 10 882 USD', '10 882 USD / 18 500 AZN']) {
    test('AZN amount $input', () async {
      final items = await http.runWithClient(() => TurboAz.searchPage(CarFilters(), 1),
        () => MockClient((r) async {
          expect(r.url.queryParameters['q[currency]'], 'azn');
          return http.Response.bytes(utf8.encode(card(input, '2021, 2.0 L, 50 000 km')), 200);
        }));
      expect(items.single.price, 18500);
    });
  }
  for (final input in ['18 500 USD', '18 500 €', '-18 500 AZN', '0 AZN', 'Razılaşma yolu ilə']) {
    test('unsupported price is not interpreted as AZN: $input', () async {
      final items = await http.runWithClient(() => TurboAz.searchPage(CarFilters(), 1),
        () => MockClient((_) async => http.Response.bytes(utf8.encode(card(input, '2021')), 200)));
      expect(items, isEmpty);
    });
  }
  for (final input in ['50 000 km', '50\u00a0000 km', '50\u202f000 km', '50.000 km', '50,000 km', '50000 KM']) {
    test('distance $input and comma engine', () async {
      final items = await http.runWithClient(() => TurboAz.searchPage(CarFilters(), 1),
        () => MockClient((_) async => http.Response.bytes(utf8.encode(card('18500 AZN', '2021, 2,0 L, $input')), 200)));
      expect(items.single.mileageKm, 50000);
      expect(items.single.engineL, 2);
    });
  }
  test('detail refresh uses one AZN amount', () async {
    final listing = CarListing(id: '123', title: 'BMW', price: 19000, url: 'https://turbo.az/autos/123');
    await http.runWithClient(() => TurboAz.loadDetails(listing), () => MockClient((_) async =>
      http.Response.bytes(utf8.encode('<div class="product-price__i product-price__i--bold">18 500,00 ₼ / 10 882 USD</div>'), 200)));
    expect(listing.price, 18500);
  });
}
