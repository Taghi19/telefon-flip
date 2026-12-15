import 'package:flutter/material.dart';

import '../market_intel.dart';
import '../models.dart';
import '../ui.dart';

/// Elan səhifəsində "Bazar kəşfiyyatı" kartı.
class MarketIntelCard extends StatefulWidget {
  const MarketIntelCard({super.key, required this.listing});
  final Listing listing;

  @override
  State<MarketIntelCard> createState() => _MarketIntelCardState();
}

class _MarketIntelCardState extends State<MarketIntelCard> {
  @override
  void initState() {
    super.initState();
    MarketIntel.instance.load();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: MarketIntel.instance,
        builder: (context, _) => _build(context),
      );

  Widget _build(BuildContext context) {
    final mi = MarketIntel.instance;
    final l = widget.listing;
    final m = mi.model(l.modelKey);
    final s = mi.listing(l.uid);
    final rows = <Widget>[];

    // ── Real satış qiyməti ──
    if (m?.sold != null) {
      final diff = l.price - m!.sold!;
      rows.add(_row(
        Icons.sell_rounded,
        context.palette.cyan,
        'Son elan qiyməti: ~${m.sold} ₼',
        '${m.soldN} elan yox olub (son 45 gün)${m.ask != null ? ' · elanlarda ~${m.ask} ₼' : ''}',
        trailing: diff.abs() < 10
            ? null
            : Text(diff > 0 ? '+$diff ₼' : '−${-diff} ₼',
                style: TextStyle(
                    fontWeight: FontWeight.w800, color: diff > 0 ? context.palette.red : context.palette.green)),
      ));
    }

    // ── Satılma sürəti / Tez ol ──
    final d = l.discount ?? 0;
    if (m?.fastHours != null && d >= .12) {
      rows.add(_row(
        Icons.bolt_rounded,
        context.palette.orange,
        'Tez ol: bu qiymətə orta ${_hours(m!.fastHours!)} gedir',
        'Bazardan ≥12% ucuz ${m.fastN} elanın yox olma müddəti',
        strong: true,
      ));
    } else if (m?.days != null) {
      rows.add(_row(Icons.speed_rounded, context.palette.violet, 'Orta ${_days(m!.days!)} satılır',
          m.fastHours != null ? 'ucuzları ~${_hours(m.fastHours!)} gedir' : null));
    }

    // ── Bu elanın tarixçəsi ──
    if (s != null) {
      final drops = s.drops;
      final age = s.days;
      if (drops.length >= 2 || (age != null && age >= 7)) {
        final tired = (age ?? 0) >= 7 && drops.length >= 2;
        rows.add(_row(
          Icons.history_rounded,
          tired ? context.palette.green : context.palette.muted,
          [
            if (age != null && age >= 1) '${age.round()} gündür satılmır',
            if (drops.length >= 2) '${drops.length - 1} dəfə endirib',
          ].join(' · '),
          drops.length >= 2 ? drops.join(' → ') : null,
          strong: tired,
          note: tired ? 'Satıcı tələsir — aşağı təklif et' : null,
        ));
      }
      if (s.relist > 0) {
        rows.add(_row(
          Icons.repeat_rounded,
          context.palette.orange,
          'Yenidən yerləşdirilib (${s.relist} dəfə)',
          s.relistPrices.isEmpty ? null : 'əvvəlki qiymətlər: ${s.relistPrices.join(' → ')} ₼',
          note: 'Eyni telefon satılmır — bazarlıq şansı yüksəkdir',
        ));
      }
      if (s.dup > 0) {
        rows.add(_row(
          Icons.image_search_rounded,
          context.palette.red,
          'Şəkillər başqa ${s.dup} elanda da var',
          'Fırıldaq, oğurluq və ya internetdən götürülmüş şəkil ola bilər — canlı şəkil istə',
          strong: true,
        ));
      }
      if (s.sellerAds >= 3) {
        rows.add(_row(
          Icons.storefront_rounded,
          context.palette.pink,
          'Satıcının ${s.sellerAds} aktiv iPhone elanı var',
          'Şəxsi kimi görünür, amma alverçi ola bilər',
        ));
      }
    }

    final updated = mi.updated;
    return Glass(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.insights_rounded, color: context.palette.cyan, size: AppSize.icon),
          const SizedBox(width: AppSpace.sm),
          const Expanded(
            child: Text('Bazar kəşfiyyatı', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.label)),
          ),
          if (updated != null)
            Text(_ago(updated), style: TextStyle(color: context.palette.muted, fontSize: AppFont.caption)),
        ]),
        const SizedBox(height: AppSpace.sm),
        if (rows.isNotEmpty)
          ...rows
        else
          Text(
            !mi.hasData
                ? (mi.error ?? 'Yüklənir...')
                : (mi.bootstrapped
                    ? 'Bu model üçün hələ kifayət qədər məlumat yoxdur. Bot işlədikcə toplanır.'
                    : 'Bot ilk tam skanı edir — siqnallar bir neçə gündən sonra görünəcək.'),
            style: TextStyle(color: context.palette.muted, fontSize: AppFont.footnote),
          ),
      ]),
    );
  }

  Widget _row(IconData icon, Color c, String title, String? sub,
          {Widget? trailing, bool strong = false, String? note}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.all(AppSpace.compact),
            decoration: BoxDecoration(color: fade(c, .16), borderRadius: BorderRadius.circular(AppRadius.sm)),
            child: Icon(icon, size: AppSize.inlineIcon, color: c),
          ),
          const SizedBox(width: AppSpace.control),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: TextStyle(
                      fontWeight: strong ? FontWeight.w800 : FontWeight.w600, color: strong ? c : context.palette.text)),
              if (sub != null) Text(sub, style: TextStyle(color: context.palette.muted, fontSize: AppFont.caption)),
              if (note != null)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpace.xxs),
                  child: Text(note, style: TextStyle(color: c, fontSize: AppFont.caption, fontWeight: FontWeight.w600)),
                ),
            ]),
          ),
          if (trailing != null) trailing,
        ]),
      );
}

/// Kartda kiçik siqnal nişanları
class MarketPills extends StatelessWidget {
  const MarketPills({super.key, required this.listing});
  final Listing listing;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: MarketIntel.instance,
        builder: (context, _) {
          final mi = MarketIntel.instance;
          final l = listing;
          final m = mi.model(l.modelKey);
          final s = mi.listing(l.uid);
          final pills = <Widget>[
            if (m?.fastHours != null && (l.discount ?? 0) >= .12)
              Pill('~${_hours(m!.fastHours!)} gedir', color: context.palette.orange, icon: Icons.bolt_rounded),
            if (s != null && s.dup > 0) Pill('şəkil başqa elanda', color: context.palette.red),
            if (s != null && s.relist > 0) Pill('${s.relist + 1}-ci dəfə', color: context.palette.orange),
            if (s != null && s.drops.length >= 2) Pill('${s.drops.length - 1}× endirib', color: context.palette.green),
            if (s != null && s.sellerAds >= 3) Pill('${s.sellerAds} elanlı satıcı', color: context.palette.pink),
          ];
          if (pills.isEmpty) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(top: AppSpace.compact),
            child: Wrap(spacing: AppSpace.xs, runSpacing: AppSpace.xs, children: pills),
          );
        },
      );
}

String _hours(double h) => h < 1 ? '${(h * 60).round()} dəq' : (h < 48 ? '${h.toStringAsFixed(h < 10 ? 1 : 0)} saat' : _days(h / 24));
String _days(double d) => d < 1 ? '${(d * 24).round()} saata' : '${d.toStringAsFixed(d < 10 ? 1 : 0)} günə';
String _ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 60) return '${d.inMinutes} dəq əvvəl';
  if (d.inHours < 24) return '${d.inHours} saat əvvəl';
  return '${d.inDays} gün əvvəl';
}
