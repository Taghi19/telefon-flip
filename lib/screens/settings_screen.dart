import 'package:flutter/material.dart';

import '../settings.dart';
import '../ui.dart';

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
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    const h = TextStyle(fontWeight: FontWeight.w700, fontSize: 16);
    const m = TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4);
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, top + 14, 16, bottom + 110),
        children: [
          const FadeSlideIn(
            child: GradientText('Ayarlar',
                style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -.5)),
          ),
          const SizedBox(height: 16),
          FadeSlideIn(
            delay: const Duration(milliseconds: 80),
            child: Glass(
              glow: _hasKey ? AppColors.green : null,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.auto_awesome_rounded, color: AppColors.violet),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('AI məsləhətçi (Claude)', style: h)),
                  Pill(_hasKey ? 'aktiv' : 'açar yoxdur',
                      color: _hasKey ? AppColors.green : AppColors.orange,
                      icon: _hasKey ? Icons.check_circle_rounded : Icons.key_off_rounded),
                ]),
                const SizedBox(height: 6),
                Text(
                  _hasKey
                      ? 'API açarı telefonun təhlükəsiz yaddaşındadır.'
                      : 'Açarı console.anthropic.com → API Keys bölməsindən al.',
                  style: m,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _key,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: _hasKey ? 'Yeni açar (dəyişmək üçün)' : 'Claude API açarı (sk-ant-...)',
                    prefixIcon: const Icon(Icons.key_rounded, color: AppColors.muted),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _model,
                  decoration: const InputDecoration(
                    labelText: 'Model',
                    prefixIcon: Icon(Icons.memory_rounded, color: AppColors.muted),
                  ),
                ),
                const SizedBox(height: 6),
                const Text('claude-sonnet-5-5 (sürətli) və ya claude-opus-5-5 (daha dəqiq)', style: m),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          FadeSlideIn(
            delay: const Duration(milliseconds: 160),
            child: Glass(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.travel_explore_rounded, color: AppColors.cyan),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('Axtarış dərinliyi', style: h)),
                  GradientText('${_pages * 50}',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                ]),
                const SizedBox(height: 4),
                Text('Hər saytdan $_pages səhifə', style: m),
                Slider(
                  value: _pages.toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  onChanged: (v) => setState(() => _pages = v.round()),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          FadeSlideIn(
            delay: const Duration(milliseconds: 220),
            child: GradientButton(label: 'Yadda saxla', icon: Icons.check_rounded, onTap: _save),
          ),
          const SizedBox(height: 20),
          const FadeSlideIn(
            delay: Duration(milliseconds: 280),
            child: Text(
              'Elanlar birbaşa telefondan (Azərbaycan IP-si ilə) çəkilir, server lazım deyil. '
              'Hər AI yoxlaması Claude API hesabından kiçik məbləğ çıxır (şəkillər də göndərilir).',
              style: m,
            ),
          ),
        ],
      ),
    );
  }
}
