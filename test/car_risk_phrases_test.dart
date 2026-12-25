import 'package:flutter_test/flutter_test.dart';
import 'package:telefon_flip/avto/car_models.dart';
import 'package:telefon_flip/avto/car_analysis.dart';

void main() {
  for (final text in ['Motor işləmir', 'Motor islemir', 'Sürətlər qutusu işləmir',
    'Airbag açılıb', 'Suya düşüb', 'Двигатель не работает', 'Maşın yanıb']) {
    test('recognizes disclosed car fault: $text', () {
      final car = CarListing(id: '1', url: '', title: 'BMW', price: 10000)..description = text;
      analyzeCar(car);
      expect(car.redFlags, isNotEmpty);
    });
  }
  for (final text in ['Mühərrik işləyir', 'Gömrüksüz deyil', 'Airbag açılmayıb', 'Maşın boyanıb']) {
    test('does not invent a fault: $text', () {
      final car = CarListing(id: '1', url: '', title: 'BMW', price: 10000)..description = text;
      analyzeCar(car);
      expect(car.redFlags, isEmpty);
      expect(car.warnings, isNot(contains('Gömrükdən keçməyib')));
    });
  }
}
