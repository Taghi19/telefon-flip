import 'package:flutter_test/flutter_test.dart';
import 'package:telefon_flip/analysis.dart';
import 'package:telefon_flip/models.dart';

Listing listing(String text) => Listing(source: Source.tapaz, id: '1',
    title: 'iPhone 15 Pro 256GB', price: 1000, url: '', isShop: false, description: text);

void main() {
  test('explicit denials do not create risks', () {
    for (final text in ['Ekranda çat yoxdur', 'Ekran sınıq deyil',
      'Ekran dəyişilməyib', 'iCloud problemi yoxdur', 'iCloud-dan çıxılıb',
      'Ekranda xətt yoxdur', 'Heç bir ləkə yoxdur', 'Face ID yoxlanılıb işləyir']) {
      final item = listing(text);
      analyzeText(item);
      expect(item.redFlags, isEmpty, reason: text);
    }
  });
  test('denial does not erase a separate fault', () {
    final item = listing('Ekranda çat yoxdur, Face ID işləmir. Suya düşüb.');
    analyzeText(item);
    expect(item.redFlags, containsAll(['Funksiya işləmir', 'Su zədəsi']));
  });
  test('battery age is not battery health', () {
    final item = listing('Pil 2 ay əvvəl dəyişib');
    analyzeText(item);
    expect(item.warnings, isNot(contains('Pil 80%-dən aşağı')));
    for (final percent in [79, 80]) {
      final sample = listing('Pil $percent%');
      analyzeText(sample);
      expect(sample.warnings.contains('Pil 80%-dən aşağı'), percent < 80);
    }
    expect(looksGood(listing('Zavod deyil')), isFalse);
  });
}
