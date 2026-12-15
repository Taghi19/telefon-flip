import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../bid.dart';
import '../journal.dart';
import '../ui.dart';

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
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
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

  Widget _stat(String label, String value, Color c, {IconData? icon}) => Expanded(
        child: Glass(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          radius: 18,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (icon != null) ...[Icon(icon, size: 14, color: c), const SizedBox(width: 4)],
              Flexible(
                child: Text(label,
                    overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: context.palette.muted)),
              ),
            ]),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: c)),
            ),
          ]),
        ),
      );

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
                const FadeSlideIn(
                  child: GradientText('Jurnal',
                      style: TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -.5)),
                ),
                const SizedBox(height: 14),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 60),
                  child: Row(children: [
                    _stat('Bu ay qazanc', _m(month), month >= 0 ? context.palette.green : context.palette.red,
                        icon: Icons.calendar_month_rounded),
                    const SizedBox(width: 10),
                    _stat('Ümumi qazanc', _m(j.totalProfit), j.totalProfit >= 0 ? context.palette.green : context.palette.red,
                        icon: Icons.savings_rounded),
                  ]),
                ),
                const SizedBox(height: 10),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 120),
                  child: Row(children: [
                    _stat('ROI', '${j.roiPct.toStringAsFixed(0)}%', context.palette.cyan, icon: Icons.trending_up_rounded),
                    const SizedBox(width: 10),
                    _stat('Anbarda (${j.inStock.length})', _m(j.stockValue), context.palette.orange,
                        icon: Icons.inventory_2_rounded),
                    const SizedBox(width: 10),
                    _stat('Orta satış', '${j.avgDays.toStringAsFixed(0)} gün', context.palette.violet,
                        icon: Icons.timer_rounded),
                  ]),
                ),
                const SizedBox(height: 16),
                Row(children: [
                  GlowChip(
                      label: 'Anbarda (${j.inStock.length})',
                      selected: !_showSold,
                      onTap: () => setState(() => _showSold = false)),
                  const SizedBox(width: 8),
                  GlowChip(
                      label: 'Satılıb (${j.closed.length})',
                      selected: _showSold,
                      onTap: () => setState(() => _showSold = true)),
                ]),
                const SizedBox(height: 12),
                if (list.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Text(
                      _showSold ? 'Hələ satış yoxdur.' : 'Anbar boşdur. Aşağıdakı düymə ilə alış əlavə et.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: context.palette.muted),
                    ),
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
              gradient: LinearGradient(colors: [fade(c, .9), fade(c, .5)]),
            ),
            child: Icon(p == null ? Icons.inventory_2_rounded : Icons.check_rounded, color: AppColors.onPhoto),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 2),
              Text(
                'Maya ${_m(d.totalCost)}'
                '${d.sold ? ' · satış ${_m(d.sellAzn!)}' : ''} · ${d.daysHeld} gün'
                '${d.note.isEmpty ? '' : '\n${d.note}'}',
                style: TextStyle(color: context.palette.muted, fontSize: 12),
              ),
            ]),
          ),
          if (p != null)
            Text('${p >= 0 ? '+' : ''}${_m(p)}', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17, color: c))
          else
            GestureDetector(
              onTap: () => openDealSheet(context, deal: d),
              child: Pill('Satdım', color: context.palette.green, icon: Icons.sell_rounded),
            ),
        ]),
      ),
    );
  }
}
