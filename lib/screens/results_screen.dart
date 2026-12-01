import 'package:flutter/material.dart';

import '../models.dart';
import '../search_service.dart';
import 'detail_screen.dart';

String ago(DateTime? t) {
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 60) return '${d.inMinutes} dəq əvvəl';
  if (d.inHours < 24) return '${d.inHours} saat əvvəl';
  return '${d.inDays} gün əvvəl';
}

class ResultsScreen extends StatelessWidget {
  const ResultsScreen({super.key, required this.result});
  final SearchResult result;

  @override
  Widget build(BuildContext context) {
    final items = result.items;
    return Scaffold(
      appBar: AppBar(title: Text('${items.length} uyğun elan')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(
              '${result.scanned} elana baxıldı'
              '${result.errors.isEmpty ? '' : '\n⚠️ ${result.errors.join('\n⚠️ ')}'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? const Center(child: Text('Uyğun elan tapılmadı.\nFiltrləri genişləndir.', textAlign: TextAlign.center))
                : ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) => _ListingTile(l: items[i]),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ListingTile extends StatelessWidget {
  const _ListingTile({required this.l});
  final Listing l;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final d = l.discount;
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => DetailScreen(listing: l)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 84,
                height: 84,
                child: l.thumb == null
                    ? Container(color: cs.surfaceContainerHighest, child: const Icon(Icons.phone_iphone))
                    : Image.network(l.thumb!, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const Icon(Icons.broken_image)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.modelKey ?? l.title,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Row(children: [
                    Text('${l.price} ₼',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: cs.primary)),
                    const SizedBox(width: 8),
                    if (l.median != null)
                      Text('orta ~${l.median!.round()} ₼', style: Theme.of(context).textTheme.bodySmall),
                    const Spacer(),
                    if (d != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: d > 0 ? Colors.green.withOpacity(.15) : cs.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text('${d > 0 ? '−' : '+'}${(d.abs() * 100).round()}%',
                            style: TextStyle(color: d > 0 ? Colors.green.shade700 : null, fontWeight: FontWeight.bold)),
                      ),
                  ]),
                  const SizedBox(height: 2),
                  Text('${l.source.label} · ${l.city} · ${ago(l.updatedAt)}',
                      style: Theme.of(context).textTheme.bodySmall),
                  if (l.redFlags.isNotEmpty || l.warnings.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Wrap(spacing: 4, runSpacing: 4, children: [
                        for (final r in l.redFlags) _tag(r, Colors.red),
                        for (final w in l.warnings) _tag(w, Colors.orange),
                      ]),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tag(String s, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: c.withOpacity(.12),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(s, style: TextStyle(fontSize: 11, color: c)),
      );
}
