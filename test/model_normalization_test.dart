import 'package:flutter_test/flutter_test.dart';
import 'package:telefon_flip/analysis.dart';

void main() {
  test('explicit model and storage aliases share a comparable group', () {
    expect(parseModel('iPhone 15 Pro-Max 256 ГБ')?.key, 'iPhone 15 Pro Max 256GB');
    expect(parseModel('iPhone 15 Pro 1024 GB')?.key, 'iPhone 15 Pro 1TB');
    expect(parseModel('iPhone 15 Pro 2048 GB')?.key, 'iPhone 15 Pro 2TB');
    expect(parseModel('iPhone 15 Pro 1 ТБ')?.key, 'iPhone 15 Pro 1TB');
    expect(parseModel('iPhone 15 Pro 256')?.storage, '');
  });
}
