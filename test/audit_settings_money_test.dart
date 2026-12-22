import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/settings.dart';
import 'package:telefon_flip/journal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('stored page count stays within the slider range', () async {
    for (final value in [-10, 0, 1, 4, 10, 11, 100]) {
      SharedPreferences.setMockInitialValues({'pages': value});
      expect(await AppSettings.pages(), value.clamp(1, 10));
      await AppSettings.setPages(value);
      expect((await SharedPreferences.getInstance()).getInt('pages'), value.clamp(1, 10));
    }
  });
  test('blank AI model uses the default', () async {
    SharedPreferences.setMockInitialValues({});
    final fallback = await AppSettings.model();
    await AppSettings.setModel('   ');
    expect(await AppSettings.model(), fallback);
    await AppSettings.setModel(' model-test ');
    expect(await AppSettings.model(), 'model-test');
  });
  test('profit has currency precision without negative zero', () {
    final deal = Deal(id: 'p', name: 'phone', buyAzn: .1, costsAzn: .2, sellAzn: .3);
    expect(deal.profit, 0);
    expect(deal.profit!.isNegative, isFalse);
    deal.sellAzn = .29;
    expect(deal.profit, -.01);
  });
}
