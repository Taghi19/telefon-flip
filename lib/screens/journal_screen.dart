import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../bid.dart';
import '../journal.dart';
import '../ui.dart';
import 'detail_parts.dart';

String _m(double v) => '${v < 0 ? '−' : ''}${v.abs().round()} ₼';

/// Alış əlavə et / redaktə et pəncərəsi. Bid ekranından da çağırılır.
Future<void> openDealSheet(BuildContext context, {Deal? deal, String? name, double? buyUsd, double? costsAzn}) async {
  final usdAzn = BidStore.instance.settings.usdAzn;
  final nameC = TextEditingController(text: deal?.name ?? name ?? '');
  var inUsd = deal == null && buyUsd != null;
  final buyC = TextEditingController(
      text: deal != null ? deal.buyAzn.round().toString() : (buyUsd != null ? buyUsd.round().toString() : ''));
  final costC = TextEditingController(
      text: deal != null ? deal.costsAzn.round().toString() : (costsAzn != null ? costsAzn.round().toString() : ''));
  final sellC = TextEditingController(text: deal?.sellAzn?.round().toString() ?? '');
  final noteC = TextEditingController(text: deal?.note ?? '');

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, MediaQuery.viewInsetsOf(ctx).bottom + 12),
        child: Glass(
          blur: true,
          padding: const EdgeInsets.all(18),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(deal == null ? 'Yeni alış' : 'Redaktə et',
                  style: context.type.headline),
              const SizedBox(height: 12),
              TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Nə aldın?')),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: buyC,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Alış qiyməti', suffixText: inUsd ? '\$' : '₼'),
                  ),
                ),
                const SizedBox(width: 8),
                GlowChip(label: '\$', selected: inUsd, onTap: () => setS(() => inUsd = true)),
                const SizedBox(width: 6),
                GlowChip(label: '₼', selected: !inUsd, onTap: () => setS(() => inUsd = false)),
              ]),
              const SizedBox(height: 10),
              TextField(
                controller: costC,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Əlavə xərclər (kargo, gömrük, IMEI, təmir)', suffixText: '₼'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: sellC,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Satış qiyməti (satmamısansa boş)', suffixText: '₼'),
              ),
              const SizedBox(height: 10),
              TextField(controller: noteC, decoration: const InputDecoration(labelText: 'Qeyd')),
              const SizedBox(height: 14),
              GradientButton(
                label: 'Yadda saxla',
                icon: Icons.check_rounded,
                height: 50,
                onTap: () {
                  double n(TextEditingController c) => double.tryParse(c.text.replaceAll(',', '.')) ?? 0;
                  if (nameC.text.trim().isEmpty || n(buyC) <= 0) return;
                  final buy = inUsd ? n(buyC) * usdAzn : n(buyC);
                  final sell = sellC.text.trim().isEmpty ? null : n(sellC);
                  final d = deal ??
                      Deal(id: DateTime.now().microsecondsSinceEpoch.toString(), name: '', buyAzn: 0);
                  d
                    ..name = nameC.text.trim()
                    ..buyAzn = buy
                    ..costsAzn = n(costC)
                    ..note = noteC.text.trim();
                  if (sell != null && d.sellAzn == null) d.soldAt = DateTime.now();
                  if (sell == null) d.soldAt = null;
                  d.sellAzn = sell;
                  Journal.instance.upsert(d);
                  HapticFeedback.mediumImpact();
                  Navigator.of(ctx).pop();
                },
              ),
            ]),
          ),
        ),
      ),
    ),
  );
}

class JournalScreen extends StatefulWidget {
  const JournalScreen({super.key});

  @override
  State<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends State<JournalScreen> {
  bool _showSold = false;

  @override
  void initState() {
    super.initState();
    Journal.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      body: ListenableBuilder(
        listenable: Journal.instance,
        builder: (context, _) {
          final j = Journal.instance;
          final list = (_showSold ? j.closed : j.inStock).toList();
          final month = j.profitIn(DateTime.now());
          return Stack(children: [
            ListView(
              padding: EdgeInsets.fromLTRB(16, top + 14, 16, bottom + 180),
              children: [
                const TabHeader(icon: Icons.receipt_long_outlined, title: 'Jurnal',
                    subtitle: 'Alış, satış və qazanc'),
                const SizedBox(height: AppSpace.lg),
                StatsRow(tiles: [
                  StatTile(label: 'Bu ay qazanc', value: _m(month),
                    color: month >= 0 ? context.palette.green : context.palette.red),
                  StatTile(label: 'Ümumi qazanc', value: _m(j.totalProfit),
                    color: j.totalProfit >= 0 ? context.palette.green : context.palette.red),
                ]),
                const SizedBox(height: AppSpace.sm),
                Glass(child: Column(children: [
                  KeyValueRow('Anbarda (${j.inStock.length})', _m(j.stockValue)),
                  const Divider(),
                  KeyValueRow('Gəlirlilik (ROI)', '${j.roiPct.toStringAsFixed(0)}%'),
                  const Divider(),
                  KeyValueRow('Orta satış müddəti', '${j.avgDays.toStringAsFixed(0)} gün'),
                ])),
                const SizedBox(height: AppSpace.lg),
                SegmentRow<bool>(
                  options: [(false, 'Anbarda (${j.inStock.length})'), (true, 'Satılıb (${j.closed.length})')],
                  selected: _showSold, onChanged: (v) => setState(() => _showSold = v),
                ),
                const SizedBox(height: AppSpace.md),
                if (list.isEmpty) EmptyState(
                  icon: _showSold ? Icons.receipt_long_outlined : Icons.inventory_2_outlined,
                  title: _showSold ? 'Hələ satış yoxdur' : 'Anbar boşdur',
                  message: _showSold ? null : 'Aşağıdakı düymə ilə alış əlavə et.',
                ),
                for (var i = 0; i < list.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FadeSlideIn(
                      delay: Duration(milliseconds: 40 * (i < 10 ? i : 2)),
                      child: Dismissible(
                        key: ValueKey(list[i].id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 24),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            gradient: LinearGradient(colors: [fade(context.palette.red, 0), fade(context.palette.red, .7)]),
                          ),
                          child: const Icon(Icons.delete_rounded, color: AppColors.onPhoto),
                        ),
                        onDismissed: (_) {
                          final d = list[i];
                          j.remove(d.id);
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(SnackBar(
                              content: const Text('Silindi'),
                              action: SnackBarAction(
                                  label: 'Geri qaytar', textColor: context.palette.cyan, onPressed: () => j.upsert(d)),
                            ));
                        },
                        child: _DealCard(d: list[i]),
                      ),
                    ),
                  ),
              ],
            ),
            Positioned(
              left: 22,
              right: 22,
              bottom: bottom + 96,
              child: GradientButton(
                label: 'Alış əlavə et',
                icon: Icons.add_rounded,
                onTap: () => openDealSheet(context),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _DealCard extends StatelessWidget {
  const _DealCard({required this.d});
  final Deal d;

  @override
  Widget build(BuildContext context) {
    final p = d.profit;
    final c = p == null ? context.palette.orange : (p >= 0 ? context.palette.green : context.palette.red);
    return Tilt3D(
      onTap: () => openDealSheet(context, deal: d),
      child: Glass(
        padding: const EdgeInsets.all(14),
        borderColor: fade(c, .35),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: fade(c, .12),
            ),
            child: Icon(p == null ? Icons.inventory_2_rounded : Icons.check_rounded, color: c),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name, style: context.type.headline),
              const SizedBox(height: 2),
              Text(
                'Maya ${_m(d.totalCost)}'
                '${d.sold ? ' · satış ${_m(d.sellAzn!)}' : ''} · ${d.daysHeld} gün'
                '${d.note.isEmpty ? '' : '\n${d.note}'}',
                style: context.type.footnote,
              ),
            ]),
          ),
          if (p != null)
            Text('${p >= 0 ? '+' : ''}${_m(p)}', style: context.type.priceM.copyWith(color: c))
          else
            TextButton(onPressed: () => openDealSheet(context, deal: d), child: const Text('Satdım')),
        ]),
      ),
    );
  }
}
