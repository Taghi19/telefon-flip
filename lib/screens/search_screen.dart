import 'package:flutter/material.dart';

import '../models.dart';
import '../search_service.dart';
import '../settings.dart';
import 'results_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  SearchFilters? _f;
  bool _busy = false;
  String _progress = '';
  final _minCtl = TextEditingController();
  final _maxCtl = TextEditingController();
  final _kwCtl = TextEditingController();

  static const _gens = ['13', '14', '15', '16', '17', '18'];
  static const _variants = {
    '': 'Adi',
    'Plus': 'Plus',
    'Pro': 'Pro',
    'Pro Max': 'Pro Max',
    'Air': 'Air',
    'mini': 'mini',
  };
  static const _storages = ['128GB', '256GB', '512GB', '1TB'];
  static const _ages = {6: '6 saat', 24: '1 gün', 48: '2 gün', 168: '1 həftə', 0: 'Hamısı'};

  @override
  void initState() {
    super.initState();
    AppSettings.loadFilters().then((f) {
      setState(() {
        _f = f;
        _minCtl.text = f.minPrice?.toString() ?? '';
        _maxCtl.text = f.maxPrice?.toString() ?? '';
        _kwCtl.text = f.keywords;
      });
    });
  }

  @override
  void dispose() {
    _minCtl.dispose();
    _maxCtl.dispose();
    _kwCtl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final f = _f!;
    f.minPrice = int.tryParse(_minCtl.text.trim());
    f.maxPrice = int.tryParse(_maxCtl.text.trim());
    f.keywords = _kwCtl.text;
    if (f.sources.isEmpty) {
      _snack('Ən az bir sayt seç');
      return;
    }
    await AppSettings.saveFilters(f);
    setState(() {
      _busy = true;
      _progress = 'Başlayır...';
    });
    try {
      final pages = await AppSettings.pages();
      final res = await SearchService.run(f, pages: pages, onProgress: (s) {
        if (mounted) setState(() => _progress = s);
      });
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ResultsScreen(result: res),
      ));
    } catch (e) {
      _snack('Xəta: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  Widget _section(String title, Widget child) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            child,
          ],
        ),
      );

  Widget _chips<T>(Iterable<T> all, Set<T> selected, String Function(T) label) {
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final v in all)
          FilterChip(
            label: Text(label(v)),
            selected: selected.contains(v),
            onSelected: (on) => setState(() => on ? selected.add(v) : selected.remove(v)),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final f = _f;
    return Scaffold(
      appBar: AppBar(title: const Text('Telefon Flip')),
      body: f == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 120),
              children: [
                _section('Saytlar', _chips(Source.values, f.sources, (s) => s.label)),
                _section('Model', _chips(_gens, f.generations, (g) => 'iPhone $g')),
                _section('Növ', _chips(_variants.keys, f.variants, (v) => _variants[v]!)),
                _section('Yaddaş (boş = hamısı)', _chips(_storages, f.storages, (s) => s)),
                _section(
                  'Qiymət (AZN)',
                  Row(children: [
                    Expanded(
                      child: TextField(
                        controller: _minCtl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'min', border: OutlineInputBorder()),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _maxCtl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'maks', border: OutlineInputBorder()),
                      ),
                    ),
                  ]),
                ),
                _section(
                  'Bazardan ən az ${f.minDiscount}% ucuz',
                  Slider(
                    value: f.minDiscount.toDouble(),
                    min: 0,
                    max: 50,
                    divisions: 10,
                    label: '${f.minDiscount}%',
                    onChanged: (v) => setState(() => f.minDiscount = v.round()),
                  ),
                ),
                _section(
                  'Elanın yaşı',
                  Wrap(spacing: 8, children: [
                    for (final e in _ages.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: f.maxAgeHours == e.key,
                        onSelected: (_) => setState(() => f.maxAgeHours = e.key),
                      ),
                  ]),
                ),
                _section(
                  'Açar söz (təsvirdə də axtarılır)',
                  TextField(
                    controller: _kwCtl,
                    decoration: const InputDecoration(
                      hintText: 'məs: zavod, qutusu',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Yalnız şəxsi satıcılar'),
                  value: f.onlyPrivate,
                  onChanged: (v) => setState(() => f.onlyPrivate = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Problemli elanları gizlət'),
                  subtitle: const Text('dəyişib, çat, bəyansız, kilidli, replika...'),
                  value: f.hideRedFlags,
                  onChanged: (v) => setState(() => f.hideRedFlags = v),
                ),
                if (_busy)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Column(children: [
                      const LinearProgressIndicator(),
                      const SizedBox(height: 8),
                      Text(_progress),
                    ]),
                  ),
              ],
            ),
      floatingActionButton: f == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _busy ? null : _search,
              icon: const Icon(Icons.search),
              label: Text(_busy ? 'Axtarılır...' : 'Axtar'),
            ),
    );
  }
}
