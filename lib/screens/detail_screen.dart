import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ai.dart';
import '../analysis.dart';
import '../models.dart';
import '../settings.dart';
import '../sources.dart';
import 'results_screen.dart' show ago;

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.listing});
  final Listing listing;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  Listing get l => widget.listing;
  bool _loading = false;
  bool _aiBusy = false;
  AiVerdict? _verdict;
  String? _aiError;

  @override
  void initState() {
    super.initState();
    if (l.source == Source.tapaz && (l.description == null || l.photos.isEmpty)) {
      _loadDetails();
    }
  }

  Future<void> _loadDetails() async {
    setState(() => _loading = true);
    try {
      await TapAz.loadDetails(l);
      analyzeText(l);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _askAi() async {
    final key = await AppSettings.apiKey();
    if (key == null || key.isEmpty) {
      setState(() => _aiError = 'Ayarlarda Claude API açarını yaz.');
      return;
    }
    setState(() {
      _aiBusy = true;
      _aiError = null;
    });
    try {
      final v = await AiAdvisor(apiKey: key, model: await AppSettings.model()).evaluate(l);
      if (mounted) setState(() => _verdict = v);
    } catch (e) {
      if (mounted) setState(() => _aiError = '$e');
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  void _openPhoto(int i) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: PageView(
          controller: PageController(initialPage: i),
          children: [
            for (final u in l.photos)
              InteractiveViewer(maxScale: 5, child: Center(child: Image.network(u))),
          ],
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final d = l.discount;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.modelKey ?? 'Elan'),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_new),
            onPressed: () => launchUrl(Uri.parse(l.url), mode: LaunchMode.externalApplication),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          if (l.photos.isNotEmpty)
            SizedBox(
              height: 300,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(8),
                itemCount: l.photos.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () => _openPhoto(i),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(l.photos[i], fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox(width: 200, child: Icon(Icons.broken_image))),
                  ),
                ),
              ),
            )
          else if (_loading)
            const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.title, style: tt.titleMedium),
                const SizedBox(height: 6),
                Row(children: [
                  Text('${l.price} ₼', style: tt.headlineSmall?.copyWith(color: cs.primary, fontWeight: FontWeight.bold)),
                  const SizedBox(width: 12),
                  if (l.median != null) Text('orta ~${l.median!.round()} ₼'),
                  if (d != null) ...[
                    const SizedBox(width: 8),
                    Text('(${d > 0 ? '−' : '+'}${(d.abs() * 100).round()}%)',
                        style: TextStyle(color: d > 0 ? Colors.green : Colors.red, fontWeight: FontWeight.bold)),
                  ],
                ]),
                const SizedBox(height: 4),
                Text('${l.source.label} · ${l.city} · ${ago(l.updatedAt)} · ${l.isShop ? 'mağaza' : 'şəxsi'}'
                    '${l.sim != null && l.sim!.isNotEmpty ? ' · SIM: ${l.sim}' : ''}',
                    style: tt.bodySmall),
                const SizedBox(height: 12),
                for (final r in l.redFlags)
                  ListTile(dense: true, contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.dangerous, color: Colors.red), title: Text(r)),
                for (final w in l.warnings)
                  ListTile(dense: true, contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.warning_amber, color: Colors.orange), title: Text(w)),
                const SizedBox(height: 8),
                Text('Təsvir', style: tt.titleSmall),
                const SizedBox(height: 4),
                SelectableText((l.description ?? '').trim().isEmpty ? '(təsvir yoxdur)' : l.description!.trim()),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _aiBusy ? null : _askAi,
                  icon: _aiBusy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome),
                  label: Text(_aiBusy ? 'AI şəkillərə baxır...' : 'AI: alım, yoxsa yox?'),
                ),
                if (_aiError != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_aiError!, style: const TextStyle(color: Colors.red)),
                  ),
                if (_verdict != null) _VerdictCard(v: _verdict!),
                const SizedBox(height: 12),
                const _Checklist(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.v});
  final AiVerdict v;

  @override
  Widget build(BuildContext context) {
    final color = switch (v.verdict) {
      'AL' => Colors.green,
      'ALMA' => Colors.red,
      _ => Colors.orange,
    };
    final tt = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
                child: Text(v.verdict, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 10),
              if (v.maxPrice != null) Text('maks: ${v.maxPrice} ₼'),
              if (v.resalePrice != null) Text('  ·  satış: ~${v.resalePrice} ₼'),
            ]),
            const SizedBox(height: 8),
            Text(v.summary),
            if (v.reasons.isNotEmpty) ...[
              const SizedBox(height: 8),
              for (final r in v.reasons) Text('• $r'),
            ],
            if (v.questions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('Satıcıdan soruş / istə:', style: tt.titleSmall),
              for (final q in v.questions) Text('• $q'),
            ],
            if (v.sellerMessage != null && v.sellerMessage!.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text('Satıcıya mesaj:', style: tt.titleSmall),
              const SizedBox(height: 4),
              SelectableText(v.sellerMessage!),
              TextButton.icon(
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: v.sellerMessage!));
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('Kopyalandı')));
                },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Kopyala'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Checklist extends StatelessWidget {
  const _Checklist();

  @override
  Widget build(BuildContext context) {
    const items = [
      'IMEI istə → imei.az-da yoxla (qeydiyyat, deaktiv)',
      '"Operator kilidi" ekranı: "SIM məhdudiyyəti yoxdur" olmalıdır',
      'Parts & Service History: hamısı orijinal',
      'Pil sağlamlığı ekranı',
      'Üz-üzə görüş, beh göndərmə',
    ];
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Almadan əvvəl', style: Theme.of(context).textTheme.titleSmall),
            for (final i in items) Text('✓ $i'),
          ],
        ),
      ),
    );
  }
}
