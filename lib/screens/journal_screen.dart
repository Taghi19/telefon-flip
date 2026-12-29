import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../bid.dart';
import '../journal.dart';
import '../ui.dart';
import 'detail_parts.dart';

String _m(double v) => '${v < 0 ? '−' : ''}${_amount(v.abs())} ₼';

String _amount(double? n) => n == null ? '' : n.toStringAsFixed(2).replaceFirst(RegExp(r'\.00$'), '').replaceAll('.', ',');

/// Alış əlavə et / redaktə et pəncərəsi. Bid ekranından da çağırılır.
Future<bool> openDealSheet(BuildContext context, {Deal? deal, String? name, double? buyUsd, double? costsAzn,
  double Function(double buyAzn)? calculateCosts, void Function(Deal)? onSaved}) async {
  final usdAzn = BidStore.instance.settings.usdAzn;
  final nameC = TextEditingController(text: deal?.name ?? name ?? '');
  var inUsd = deal == null && buyUsd != null;
  final initialBuy = deal?.buyAzn ?? buyUsd;
  final initialCost = deal?.costsAzn ?? costsAzn;
  final buyC = TextEditingController(text: _amount(initialBuy));
  final costC = TextEditingController(text: _amount(initialCost));
  var automaticCost = initialCost ?? 0.0;
  void updateCosts() {
    if (calculateCosts == null) return;
    final input = double.tryParse(buyC.text.trim().replaceAll(',', '.'));
    final current = double.tryParse(costC.text.trim().replaceAll(',', '.'));
    if (input == null || !input.isFinite || input <= 0 || current == null) return;
    final next = calculateCosts(input * (inUsd ? usdAzn : 1));
    if (!next.isFinite) return;
    costC.text = _amount(current - automaticCost + next);
    automaticCost = next;
  }
  final sellC = TextEditingController(text: _amount(deal?.sellAzn));
  String? error;
  bool saving = false;
  final noteC = TextEditingController(text: deal?.note ?? '');

  return await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, MediaQuery.viewInsetsOf(ctx).bottom + AppSpace.md),
        child: Glass(
          blur: true,
          padding: const EdgeInsets.all(AppSpace.lg),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(deal == null ? 'Yeni alış' : 'Redaktə et',
                  style: context.type.headline),
              const SizedBox(height: AppSpace.md),
              TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Nə aldın?')),
              const SizedBox(height: AppSpace.control),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: buyC,
                      onChanged: (_) => updateCosts(),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: 'Alış qiyməti', suffixText: inUsd ? '\$' : '₼'),
                  ),
                ),
                const SizedBox(width: AppSpace.sm),
                  GlowChip(label: '\$', selected: inUsd, onTap: () => setS(() { inUsd = true; updateCosts(); })),
                const SizedBox(width: AppSpace.compact),
                  GlowChip(label: '₼', selected: !inUsd, onTap: () => setS(() { inUsd = false; updateCosts(); })),
              ]),
              const SizedBox(height: AppSpace.control),
              TextField(
                controller: costC,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                    labelText: 'Əlavə xərclər (kargo, gömrük, IMEI, təmir)', suffixText: '₼'),
              ),
              const SizedBox(height: AppSpace.control),
              TextField(
                controller: sellC,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Satış qiyməti (satmamısansa boş)', suffixText: '₼'),
              ),
              const SizedBox(height: AppSpace.control),
              TextField(controller: noteC, decoration: const InputDecoration(labelText: 'Qeyd')),
              const SizedBox(height: AppSpace.inset),
              if (error != null) Text(error!, style: TextStyle(color: context.palette.red)),
              GradientButton(
                label: 'Yadda saxla',
                icon: Icons.check_rounded,
                height: AppSize.action,
                onTap: () async {
                  if (saving) return;
                  double? amount(TextEditingController c, double? original) {
                    final raw = c.text.trim();
                    if (original != null && raw == _amount(original) && original >= 0) return original;
                    if (!RegExp(r'^\d+(?:[.,]\d{1,2})?$').hasMatch(raw)) return null;
                    final v = double.tryParse(raw.replaceAll(',', '.'));
                    return v != null && v.isFinite ? v : null;
                  }
                  final input = amount(buyC, initialBuy);
                  final buy = (input ?? 0) * (inUsd ? usdAzn : 1);
                  final cost = costC.text.trim().isEmpty ? 0.0 : amount(costC, initialCost);
                  final sell = amount(sellC, deal?.sellAzn);
                  if (nameC.text.trim().isEmpty || !buy.isFinite || buy <= 0 || cost == null ||
                      (sellC.text.trim().isNotEmpty && sell == null)) {
                    setS(() => error = 'Adı və məbləğləri yoxla. Alış sıfırdan böyük olmalıdır. Nümunə 120,50');
                    return;
                  }
                    final adjustedCost = calculateCosts == null ? cost :
                        cost - automaticCost + calculateCosts(buy);
                    if (!adjustedCost.isFinite || adjustedCost < 0) {
                      setS(() => error = 'Əlavə xərcləri yoxla.');
                      return;
                    }
                    saving = true;
                  final d = deal ??
                      Deal(id: DateTime.now().microsecondsSinceEpoch.toString(), name: '', buyAzn: 0);
                  d
                    ..name = nameC.text.trim()
                    ..buyAzn = buy
                      ..costsAzn = adjustedCost
                    ..note = noteC.text.trim();
                  if (sell != null && d.sellAzn == null) d.soldAt = DateTime.now();
                  if (sell == null) d.soldAt = null;
                  d.sellAzn = sell;
                  await Journal.instance.upsert(d);
                    onSaved?.call(d);
                  if (!ctx.mounted) return;
                  HapticFeedback.mediumImpact();
                  Navigator.of(ctx).pop(true);
                },
              ),
            ]),
          ),
        ),
      ),
    ),
  ) ?? false;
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
    return Scaffold(
      body: ListenableBuilder(
        listenable: Journal.instance,
        builder: (context, _) {
          final j = Journal.instance;
          final list = (_showSold ? j.closed : j.inStock).toList();
          final month = j.profitIn(DateTime.now());
          return Column(children: [
            Expanded(child: ListView(
              padding: EdgeInsets.fromLTRB(AppSpace.lg, top + AppSpace.inset, AppSpace.lg, AppSpace.xl),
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
                    padding: const EdgeInsets.only(bottom: AppSpace.control),
                    child: FadeSlideIn(
                      delay: Duration(milliseconds: 40 * (i < 10 ? i : 2)),
                      child: Dismissible(
                        key: ValueKey(list[i].id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: AppSpace.xl),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.lg),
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
            )),
            BottomAction(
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
        padding: const EdgeInsets.all(AppSpace.inset),
        borderColor: fade(c, .35),
        child: Row(children: [
          Container(
            width: AppSize.badge,
            height: AppSize.badge,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              color: fade(c, .12),
            ),
            child: Icon(p == null ? Icons.inventory_2_rounded : Icons.check_rounded, color: c),
          ),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name, style: context.type.headline),
              const SizedBox(height: AppSpace.xxs),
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
