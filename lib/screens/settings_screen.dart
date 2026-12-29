import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_lock.dart';
import '../market_intel.dart';
import '../settings.dart';
import '../ui.dart';
import 'detail_parts.dart';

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
          Icon(icon, size: AppSize.icon, color: context.palette.muted),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.type.callout),
              if (sub != null) ...[const SizedBox(height: AppSpace.xxs), Text(sub, style: context.type.caption)],
              if (trailing != null && context.largeType) ...[
                const SizedBox(height: AppSpace.sm), trailing,
              ],
            ]),
          ),
          if (trailing != null && !context.largeType) trailing,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      body: GestureDetector(
        excludeFromSemantics: true,
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(AppSpace.lg, pad.top + AppSpace.md, AppSpace.lg, pad.bottom + AppSpace.footer),
          children: [
            const TabHeader(icon: Icons.settings_outlined, title: 'Ayarlar',
              subtitle: 'Görünüş, təhlükəsizlik və xidmətlər'),
            const SectionHeader('Görünüş'),
            const ThemeChoice(),

            // ── Təhlükəsizlik ──
            SettingsGroup(
              title: 'Təhlükəsizlik',
              footer: 'Kilid aktivdirsə, tətbiqi açanda və 30 saniyədən çox fasilədən sonra geri qayıdanda kimliyin təsdiqi tələb olunur.',
              children: [
                _rowTitle(
                  _lockMethod == 'Face ID' ? Icons.face_rounded : Icons.lock_outline_rounded,
                  _lockMethod == 'kod' ? 'Kod ilə kilid' : '$_lockMethod ilə kilid',
                  sub: _lockAvailable ? null : 'Telefonda Face ID / kod qurulmayıb',
                  trailing: Switch.adaptive(
                    value: _lock,
                    activeTrackColor: context.palette.green,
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
                      color: _hasKey ? context.palette.green : context.palette.orange),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.lg, AppSpace.sm, AppSpace.lg, AppSpace.md),
                  child: Column(children: [
                    TextField(
                      controller: _key,
                      obscureText: true,
                      autocorrect: false,
                      decoration: InputDecoration(
                        labelText: _hasKey ? 'Yeni açar (dəyişmək üçün)' : 'API açarı',
                        prefixIcon: const Icon(Icons.key_rounded, size: AppSize.compactIcon),
                      ),
                    ),
                    const SizedBox(height: AppSpace.sm),
                    TextField(
                      controller: _model,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Model',
                        helperMaxLines: 4,
                        helperText: 'claude-sonnet-5-5 — sürətli · claude-opus-5-5 — daha dəqiq',
                        prefixIcon: Icon(Icons.memory_rounded, size: AppSize.compactIcon),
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
                      style: context.type.callout.copyWith(color: context.palette.muted, fontFeatures: AppText.tab)),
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
              footer: 'Tətbiq elanları birbaşa saytlardan alır. '
                  'Hər AI yoxlaması Claude API hesabından kiçik məbləğ çıxır.',
              children: [
                _rowTitle(Icons.info_outline_rounded, 'Versiya',
                    trailing: Text(kAppVersion,
                        style: context.type.callout.copyWith(color: context.palette.muted, fontFeatures: AppText.tab))),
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
          if (mi.error != null) {
            c = context.palette.orange;
            state = 'Yenilənmədi';
            hint = '${mi.error}. ${upd == null ? 'Yenidən yoxla.' : 'Son saxlanmış məlumat göstərilir.'}';
          } else if (age == null) {
            c = context.palette.faint;
            state = 'Məlumat yoxdur';
            hint = 'Bot hələ heç nə dərc etməyib';
          } else if (age <= const Duration(minutes: 35)) {
            c = context.palette.green;
            state = 'İşləyir';
            hint = 'Hər 15 dəqiqədən bir yenilənir';
          } else if (age <= const Duration(hours: 2)) {
            c = context.palette.orange;
            state = 'Gecikir';
            hint = 'Server gec cavab verir — bir az gözlə';
          } else {
            c = context.palette.red;
            state = 'Dayanıb';
            hint = 'Serverdə yoxla: systemctl status market-bot';
          }
          return Glass(
            borderColor: age != null && age > const Duration(hours: 2) ? fade(context.palette.red, .35) : null,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(width: AppSpace.sm, height: AppSpace.sm, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
                const SizedBox(width: AppSpace.sm),
                Expanded(child: Text(state, style: context.type.headline.copyWith(color: age == null ? context.palette.muted : c))),
                if (mi.loading)
                  const LoadingMark()
                else
                  IconButton(
                    tooltip: 'Botun vəziyyətini yenilə',
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      MarketIntel.instance.load(force: true);
                    },
                    icon: const Icon(Icons.refresh_rounded),
                  ),
              ]),
              const SizedBox(height: AppSpace.xs),
              Text(hint, style: context.type.footnote),
              if (upd != null) ...[
                const SizedBox(height: AppSpace.md),
                const Divider(),
                const SizedBox(height: AppSpace.xs),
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


/// This choice is independent of the API key/model form and takes effect immediately.
class ThemeChoice extends StatelessWidget {
  const ThemeChoice({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: Appearance.instance,
    builder: (context, current, _) {
      Widget option(ThemeMode mode, IconData icon, String label) {
        final active = current == mode;
        final p = context.palette;
        final color = active ? p.green : p.muted;
        return Semantics(
          selected: active, button: true, inMutuallyExclusiveGroup: true,
          child: Material(
            color: active ? fade(color, .12) : p.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              side: BorderSide(color: active ? color : p.border)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () async {
                if (active) return;
                HapticFeedback.selectionClick();
                final saved = await Appearance.instance.select(mode);
                if (!saved && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Görünüş yadda saxlanmadı. Yenidən cəhd et.')));
                }
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: AppSize.action),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.md),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icon, color: color, size: AppSize.icon),
                    const SizedBox(width: AppSpace.sm),
                    Flexible(child: Text(label, style: context.type.callout.copyWith(
                        color: active ? color : p.text, fontWeight: FontWeight.w600))),
                    if (active) ...[
                      const SizedBox(width: AppSpace.xs),
                      Icon(Icons.check_rounded, color: color, size: AppSize.icon),
                    ],
                  ]),
                ),
              ),
            ),
          ),
        );
      }
      final dark = option(ThemeMode.dark, Icons.dark_mode_outlined, 'Qaranlıq');
      final light = option(ThemeMode.light, Icons.light_mode_outlined, 'İşıqlı');
      if (context.largeType || MediaQuery.sizeOf(context).width < 350) {
        return Column(children: [dark, const SizedBox(height: AppSpace.sm), light]);
      }
      return Row(children: [
        Expanded(child: dark), const SizedBox(width: AppSpace.sm), Expanded(child: light),
      ]);
    },
  );
}
