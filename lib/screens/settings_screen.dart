import 'package:flutter/material.dart';

import '../settings.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _key = TextEditingController();
  final _model = TextEditingController();
  int _pages = 4;
  bool _hasKey = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final k = await AppSettings.apiKey();
    final m = await AppSettings.model();
    final p = await AppSettings.pages();
    if (!mounted) return;
    setState(() {
      _hasKey = k != null && k.isNotEmpty;
      _model.text = m;
      _pages = p;
    });
  }

  Future<void> _save() async {
    if (_key.text.trim().isNotEmpty) await AppSettings.setApiKey(_key.text);
    await AppSettings.setModel(_model.text.isEmpty ? 'claude-sonnet-5-5' : _model.text);
    await AppSettings.setPages(_pages);
    _key.clear();
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Yadda saxlandı')));
    }
  }

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ayarlar')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('AI məsləhətçi (Claude)', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            _hasKey
                ? '✅ API açarı yadda saxlanılıb (telefonun təhlükəsiz yaddaşında).'
                : 'API açarını console.anthropic.com → API Keys bölməsindən al.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _key,
            obscureText: true,
            decoration: InputDecoration(
              labelText: _hasKey ? 'Yeni açar (dəyişmək üçün)' : 'Claude API açarı (sk-ant-...)',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _model,
            decoration: const InputDecoration(
              labelText: 'Model',
              helperText: 'claude-sonnet-5-5 (sürətli) və ya claude-opus-5-5 (daha dəqiq)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 24),
          Text('Axtarış dərinliyi: hər saytdan $_pages səhifə (${_pages * 50} elan)',
              style: Theme.of(context).textTheme.titleMedium),
          Slider(
            value: _pages.toDouble(),
            min: 1,
            max: 10,
            divisions: 9,
            label: '$_pages',
            onChanged: (v) => setState(() => _pages = v.round()),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _save, child: const Text('Yadda saxla')),
          const SizedBox(height: 24),
          Text(
            'Qeyd: elanlar birbaşa telefondan (Azərbaycan IP-si ilə) çəkilir, server lazım deyil. '
            'Hər AI yoxlaması Claude API hesabından kiçik məbləğ çıxır (şəkillər də göndərildiyi üçün).',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
