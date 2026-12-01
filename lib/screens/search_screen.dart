import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../favorites.dart';
import '../models.dart';
import '../search_service.dart';
import '../settings.dart';
import '../ui.dart';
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
      await Favorites.instance.refreshFrom(res.items);
      if (!mounted) return;
      await Navigator.of(context).push(fadeScaleRoute(ResultsScreen(result: res)));
    } catch (e) {
      _snack('Xəta: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  int _anim = 0;
  Duration _next() => Duration(milliseconds: 60 * (_anim++));

  Widget _card(String title, IconData icon, Widget child, {Widget? trailing}) => Padding(
        padding: const EdgeInsets.only(top: 14),
        child: FadeSlideIn(
          delay: _next(),
          child: Glass(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      gradient: AppColors.accent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 16, color: Colors.white),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(title,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: AppColors.text)),
                  ),
                  if (trailing != null) trailing,
                ]),
                const SizedBox(height: 12),
                child,
              ],
            ),
          ),
        ),
      );

  Widget _chips<T>(Iterable<T> all, Set<T> selected, String Function(T) label) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final v in all)
          GlowChip(
            label: label(v),
            selected: selected.contains(v),
            onTap: () => setState(() => selected.contains(v) ? selected.remove(v) : selected.add(v)),
          ),
      ],
    );
  }

  Widget _switch(String title, String? sub, bool value, ValueChanged<bool> on) => Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            if (sub != null)
              Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
          ]),
        ),
        Switch(value: value, onChanged: on),
      ]);

  @override
  Widget build(BuildContext context) {
    final f = _f;
    _anim = 0;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: f == null
          ? const Center(child: Phone3D())
          : Stack(
              children: [
                ListView(
                  padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 8, 18, 190 + bottom),
                  children: [
                    FadeSlideIn(
                      child: Row(children: [
                        Phone3D(size: 92, spinning: _busy),
                        const SizedBox(width: 18),
                        const Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            GradientText('Telefon Flip',
                                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -.5)),
                            SizedBox(height: 4),
                            Text('Ucuz, zavod iPhone-ları tap.\nAI ilə yoxla, qazanc et.',
                                style: TextStyle(color: AppColors.muted, height: 1.35)),
                          ]),
                        ),
                      ]),
                    ),
                    _card('Saytlar', Icons.public_rounded, _chips(Source.values, f.sources, (s) => s.label)),
                    _card('Model', Icons.phone_iphone_rounded, _chips(_gens, f.generations, (g) => 'iPhone $g')),
                    _card('Növ', Icons.layers_rounded, _chips(_variants.keys, f.variants, (v) => _variants[v]!)),
                    _card('Yaddaş', Icons.sd_storage_rounded, _chips(_storages, f.storages, (s) => s),
                        trailing: const Text('boş = hamısı', style: TextStyle(fontSize: 12, color: AppColors.muted))),
                    _card(
                      'Qiymət (₼)',
                      Icons.payments_rounded,
                      Row(children: [
                        Expanded(
                          child: TextField(
                            controller: _minCtl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'min'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _maxCtl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(labelText: 'maks'),
                          ),
                        ),
                      ]),
                    ),
                    _card(
                      'Bazardan ucuzluq',
                      Icons.trending_down_rounded,
                      Slider(
                        value: f.minDiscount.toDouble(),
                        min: 0,
                        max: 50,
                        divisions: 10,
                        onChanged: (v) {
                          if (v.round() != f.minDiscount) HapticFeedback.selectionClick();
                          setState(() => f.minDiscount = v.round());
                        },
                      ),
                      trailing: TweenAnimationBuilder<double>(
                        tween: Tween(end: f.minDiscount.toDouble()),
                        duration: const Duration(milliseconds: 350),
                        builder: (context, v, _) => GradientText('≥ ${v.round()}%',
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                      ),
                    ),
                    _card(
                      'Elanın yaşı',
                      Icons.schedule_rounded,
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final e in _ages.entries)
                          GlowChip(
                            label: e.value,
                            selected: f.maxAgeHours == e.key,
                            onTap: () => setState(() => f.maxAgeHours = e.key),
                          ),
                      ]),
                    ),
                    _card(
                      'Açar söz',
                      Icons.manage_search_rounded,
                      TextField(
                        controller: _kwCtl,
                        decoration: const InputDecoration(
                          hintText: 'məs: zavod, qutusu (təsvirdə də axtarılır)',
                          prefixIcon: Icon(Icons.search_rounded, color: AppColors.muted),
                        ),
                      ),
                    ),
                    _card(
                      'Təhlükəsizlik',
                      Icons.shield_rounded,
                      Column(children: [
                        _switch('Yalnız şəxsi satıcılar', null, f.onlyPrivate,
                            (v) => setState(() => f.onlyPrivate = v)),
                        const SizedBox(height: 6),
                        _switch('Problemli elanları gizlət', 'dəyişib, çat, bəyansız, kilidli, replika...',
                            f.hideRedFlags, (v) => setState(() => f.hideRedFlags = v)),
                      ]),
                    ),
                  ],
                ),
                Positioned(
                  left: 22,
                  right: 22,
                  bottom: bottom + 96,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    AnimatedSize(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      child: _busy
                          ? Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Glass(
                                blur: true,
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                child: Row(children: [
                                  const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.cyan),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: AnimatedSwitcher(
                                      duration: const Duration(milliseconds: 250),
                                      child: Text(_progress,
                                          key: ValueKey(_progress),
                                          style: const TextStyle(color: AppColors.text)),
                                    ),
                                  ),
                                ]),
                              ),
                            )
                          : const SizedBox(width: double.infinity),
                    ),
                    GradientButton(
                      label: _busy ? 'Axtarılır...' : 'Axtar',
                      icon: Icons.bolt_rounded,
                      loading: _busy,
                      onTap: _search,
                    ),
                  ]),
                ),
              ],
            ),
    );
  }
}
