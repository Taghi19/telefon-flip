import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:telefon_flip/journal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('invalid dates are backed up and duplicate IDs cannot erase another deal', () async {
    Map<String, dynamic> row(String id, String name) => Deal(
      id: id, name: name, buyAzn: 500, boughtAt: DateTime(2025, 1, 1),
    ).toJson();
    final source = jsonEncode([
      row('same', 'first'),
      {...row('broken', 'invalid'), 'boughtAt': 'not a date'},
      {...row('reversed', 'invalid'), 'soldAt': '2024-01-01', 'sell': 600},
      row('same', 'second'),
      row('same_recovered_1', 'existing suffix'),
      row('last', 'last'),
    ]);
    SharedPreferences.setMockInitialValues({'journal_v1': source});
    final journal = Journal.instance;
    await journal.load();
    expect(journal.deals.map((e) => e.name), ['first', 'second', 'existing suffix', 'last']);
    expect(journal.deals.map((e) => e.id).toSet().length, 4);
    expect(journal.deals[1].id, 'same_recovered_2');
    await journal.remove('same');
    expect(journal.deals.map((e) => e.name), ['second', 'existing suffix', 'last']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('journal_v1_recovery'), source);
    final saved = (jsonDecode(prefs.getString('journal_v1')!) as List)
        .map((e) => Deal.fromJson(e as Map<String, dynamic>)).toList();
    expect(saved.map((e) => e.id).toSet().length, 3);
  });
}
