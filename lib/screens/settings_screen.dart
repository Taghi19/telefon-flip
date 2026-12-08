import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_lock.dart';
import '../market_intel.dart';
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
  bool _lock = false;
  bool _lockAvailable = true;
  String _lockMethod = 'Face ID';

  @override
  void initState() {
    super.initState();
    _load();
    MarketIntel.instance.load();
  }

  Future<void> _load() async {
    final k = await AppSettings.apiKey();
    final m = await AppSettings.model();
    final p = await AppSettings.pages();
    final lock = await AppLock.enabled();
    final avail = await AppLock.available();
    final method = await AppLock.methodName();
    if (!mounted) return;
    setState(() {
      _hasKey = k != null && k.isNotEmpty;
      _model.text = m;
      _pages = p;
      _lock = lock;
      _lockAvailable = avail;
      _lockMethod = method;
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (_key.text.trim().isNotEmpty) await AppSettings.setApiKey(_key.text);
    await AppSettings.setModel(_model.text.isEmpty ? 'claude-sonnet-5-5' : _model.text);
    await AppSettings.setPages(_pages);
    _key.clear();
    await _load();
    _snack('Yadda saxlandı');
  }

  Future<void> _toggleLock(bool v) async {
    if (v && !_lockAvailable) {
      _snack('Telefonda Face ID və ya kod qurulmayıb');
      return;
    }
    // Yandırmaq da, söndürmək də kimlik təsdiqi tələb edir
    final ok = await AppLock.authenticate(v ? 'Kilidi yandırmaq üçün təsdiqlə' : 'Kilidi söndürmək üçün təsdiqlə');
    if (!ok) return;
    await AppLock.setEnabled(v);
    HapticFeedback.selectionClick();
    if (mounted) setState(() => _lock = v);
    _snack(v ? '$_lockMethod kilidi aktivdir' : 'Kilid söndürüldü');
  }

  void _snack(String s) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(s)));
  }

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  Widget _rowTitle(IconData icon, String title, {String? sub, Widget? trailing}) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.md, AppSpace.md, AppSpace.md),
        child: Row(children: [
          Icon(icon, size: 20, color: AppColors.muted),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppText.callout),
              if (sub != null) ...[const SizedBox(height: 2), Text(sub, style: AppText.caption)],
            ]),
          ),
          if (trailing != null) trailing,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(AppSpace.lg, pad.top + AppSpace.md, AppSpace.lg, pad.bottom + 40),
          children: [
            const Text('Ayarlar', style: AppText.largeTitle),

            // ── Təhlükəsizlik ──
            SettingsGroup(
              title: 'Təhlükəsizlik',
              footer: 'Açıq olanda tətbiq açılanda və 30 saniyədən çox arxa fonda qalanda kimlik soruşulur.',
              children: [
                _rowTitle(
                  _lockMethod == 'Face ID' ? Icons.face_rounded : Icons.lock_outline_rounded,
                  '$_lockMethod ilə kilid',
                  sub: _lockAvailable ? null : 'Telefonda Face ID / kod qurulmayıb',
                  trailing: Switch.adaptive(
                    value: _lock,
                    activeTrackColor: AppColors.green,
                    onChanged: _lockAvailable ? _toggleLock : null,
                  ),
                ),
              ],
            ),

            // ── Bazar botu ──
            const SectionHeader('Bazar botu'),
            const _BotStatusCard(),

            // ── AI ──
            SettingsGroup(
              title: 'AI məsləhətçi',
              children: [
                _rowTitle(
                  Icons.auto_awesome_outlined,
                  'Claude API',
                  sub: _hasKey ? 'Açar təhlükəsiz yaddaşdadır' : 'Açarı console.anthropic.com → API Keys-dən al',
                  trailing: Pill(_hasKey ? 'aktiv' : 'açar yoxdur',
                      color: _hasKey ? AppColors.green : AppColors.orange),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.md),
                  child: Column(children: [
                    TextField(
                      controller: _key,
                      obscureText: true,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: _hasKey ? 'Yeni açar (dəyişmək üçün)' : 'API açarı (sk-ant-...)',
                        prefixIcon: const Icon(Icons.key_rounded, size: 18),
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    TextField(
                      controller: _model,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Model',
                        helperText: 'claude-sonnet-5-5 — sürətli · claude-opus-5-5 — daha dəqiq',
                        prefixIcon: Icon(Icons.memory_rounded, size: 18),
                      ),
                    ),
                  ]),
                ),
              ],
            ),

            // ── Axtarış ──
            SettingsGroup(
              title: 'Axtarış',
              footer: 'Çox səhifə daha çox elan tapır, amma axtarış uzun çəkir.',
              children: [
                _rowTitle(
                  Icons.travel_explore_rounded,
                  'Axtarış dərinliyi',
                  sub: 'Hər saytdan $_pages səhifə',
                  trailing: Text('~${_pages * 50} elan',
                      style: AppText.callout.copyWith(color: AppColors.muted, fontFeatures: AppText.tab)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.sm, 0, AppSpace.sm, AppSpace.sm),
                  child: Slider(
                    value: _pages.toDouble(),
                    min: 1,
                    max: 10,
                    divisions: 9,
                    onChanged: (v) {
                      if (v.round() != _pages) HapticFeedback.selectionClick();
                      setState(() => _pages = v.round());
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            GradientButton(label: 'Yadda saxla', icon: Icons.check_rounded, onTap: _save),

            // ── Haqqında ──
            SettingsGroup(
              title: 'Haqqında',
              footer: 'Elanlar birbaşa telefondan çəkilir, server yoxdur. '
                  'Hər AI yoxlaması Claude API hesabından kiçik məbləğ çıxır.',
              children: [
                _rowTitle(Icons.info_outline_rounded, 'Versiya',
                    trailing: Text(kAppVersion,
                        style: AppText.callout.copyWith(color: AppColors.muted, fontFeatures: AppText.tab))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// market_bot.py-nin vəziyyəti: sonuncu dərc, model və siqnal sayı.
class _BotStatusCard extends StatelessWidget {
  const _BotStatusCard();

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'indicə';
    if (d.inMinutes < 60) return '${d.inMinutes} dəq əvvəl';
    if (d.inHours < 24) return '${d.inHours} saat əvvəl';
    return '${d.inDays} gün əvvəl';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: MarketIntel.instance,
        builder: (context, _) {
          final mi = MarketIntel.instance;
          final upd = mi.updated;
          final age = upd == null ? null : DateTime.now().difference(upd);
          // Bot hər 15 dəqiqədən bir dərc edir
          final Color c;
          final String state, hint;
          if (age == null) {
            c = AppColors.faint;
            state = 'Məlumat yoxdur';
            hint = mi.error ?? 'Bot hələ heç nə dərc etməyib';
          } else if (age <= const Duration(minutes: 35)) {
            c = AppColors.green;
            state = 'İşləyir';
            hint = 'Hər 15 dəqiqədən bir yenilənir';
          } else if (age <= const Duration(hours: 2)) {
            c = AppColors.orange;
            state = 'Gecikir';
            hint = 'Kompüter yuxuya gedib ola bilər';
          } else {
            c = AppColors.red;
            state = 'Dayanıb';
            hint = 'Kompüterdə botu yenidən işə sal: python market_bot.py --loop 120';
          }
          return Glass(
            borderColor: age != null && age > const Duration(hours: 2) ? fade(AppColors.red, .35) : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: 8, height: 8, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                const SizedBox(width: AppSpace.sm),
                Text(state, style: AppText.headline.copyWith(color: age == null ? AppColors.muted : c)),
                const Spacer(),
                if (mi.loading)
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                else
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      MarketIntel.instance.load(force: true);
                    },
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.refresh_rounded, size: 20, color: AppColors.muted),
                    ),
                  ),
              ]),
              const SizedBox(height: 4),
              Text(hint, style: AppText.footnote),
              if (upd != null) ...[
                const SizedBox(height: AppSpace.md),
                const Divider(),
                const SizedBox(height: 4),
                KeyValueRow('Sonuncu yenilənmə', _ago(upd)),
                KeyValueRow('Modellər', '${mi.modelCount}'),
                KeyValueRow('Siqnallı elanlar', '${mi.signalCount}'),
                if (mi.since != null) KeyValueRow('Toplanmağa başlayıb', _ago(mi.since!)),
              ],
            ]),
          );
        },
      );
}
