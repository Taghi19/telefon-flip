import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/avto/car_analysis.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('more than 4000 corrupt histories cannot crash pruning', () async {
    final source = jsonEncode({for (var i = 0; i < 4001; i++) '$i': [], 'healthy': [[1, 1000]]});
    SharedPreferences.setMockInitialValues({'car_prices_v1': source});
    final history = CarPriceHistory.instance;
    await history.load();
    await history.save();
    final prefs = await SharedPreferences.getInstance();
    expect(jsonDecode(prefs.getString('car_prices_v1')!), {'healthy': [[1, 1000]]});
    expect(prefs.getString('car_prices_v1_recovery'), source);
  });
}
