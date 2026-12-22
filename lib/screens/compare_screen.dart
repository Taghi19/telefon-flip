import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../avto/car_models.dart';
import '../avto/car_analysis.dart';
import '../avto/car_store.dart';
import '../avto/turbo.dart';
import '../models.dart';
import '../recent.dart';
import '../ui.dart';
import 'avto_detail_screen.dart';
import 'detail_screen.dart';
import 'results_screen.dart' show ago, GlassBackButton;

/// Cədvəldə bir sətir: hər sütun üçün mətn, istəyə görə rəqəm (ən yaxşısını vurğulamaq üçün)
class CompareRow {
  const CompareRow(this.label, this.cells, {this.values, this.lowerIsBetter = true});
  final String label;
  final List<String> cells;
  final List<num?>? values;
  final bool lowerIsBetter;

  int? get bestIndex {
    final v = values;
    if (v == null) return null;
    final nums = [for (final x in v) if (x != null) x];
    if (nums.length < 2) return null;
    final best = nums.reduce((a, b) => lowerIsBetter ? (a < b ? a : b) : (a > b ? a : b));
    if (nums.where((x) => x == best).length > 1) return null;
    return v.indexOf(best);
  }
}

class CompareColumn {
  const CompareColumn({required this.title, this.thumb, required this.onOpen, required this.onRemove});
  final String title;
  final String? thumb;
  final VoidCallback onOpen;
  final VoidCallback onRemove;
}

class _CompareTable extends StatelessWidget {
  const _CompareTable({required this.title, required this.columns, required this.rows, this.loading = false});
  final String title;
  final List<CompareColumn> columns;
  final List<CompareRow> rows;
  final bool loading;

  static const _labelW = 104.0;
  static const _colW = 150.0;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.fromLTRB(AppSpace.lg, top + AppSpace.sm, AppSpace.lg, AppSpace.footer),
        children: [
          Row(children: [
            const GlassBackButton(),
            const SizedBox(width: AppSpace.inset),
            Expanded(
              child: GradientText(title, style: const TextStyle(fontSize: AppFont.title, fontWeight: FontWeight.w900)),
            ),
            if (loading) const LoadingMark(),
          ]),
          const SizedBox(height: AppSpace.lg),
          if (columns.length < 2)
            Padding(
              padding: EdgeInsets.only(top: AppSpace.xxl),
              child: Text(
                'Müqayisə üçün ən az 2 elan seç.\nElanın səhifəsində ⇄ düyməsinə toxun.',
                style: TextStyle(color: context.palette.muted, height: AppFont.leading),
              ),
            ),
          if (columns.isNotEmpty)
            Glass(
              padding: const EdgeInsets.all(AppSpace.control),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Başlıq: şəkil + ad
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const SizedBox(width: _labelW),
                    for (final c in columns)
                      SizedBox(
                        width: _colW,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Stack(children: [
                              GestureDetector(
                                onTap: c.onOpen,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(AppRadius.sm),
                                  child: SizedBox(width: _colW - 10, height: AppSize.compareImage, child: netImage(c.thumb)),
                                ),
                              ),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    c.onRemove();
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(AppSpace.xs),
                                    decoration: const BoxDecoration(color: AppColors.scrim, shape: BoxShape.circle),
                                    child: const Icon(Icons.close_rounded, size: AppSize.inlineIcon, color: AppColors.onPhoto),
                                  ),
                                ),
                              ),
                            ]),
                            const SizedBox(height: AppSpace.compact),
                            Text(c.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.footnote)),
                          ]),
                        ),
                      ),
                  ]),
                  const SizedBox(height: AppSpace.sm),
                  for (var r = 0; r < rows.length; r++) _row(context, rows[r], r.isEven),
                ]),
              ),
            ),
          if (columns.length >= 2)
            Padding(
              padding: EdgeInsets.only(top: AppSpace.control),
              child: Text('Yaşıl — həmin sətirdə ən yaxşısı', style: TextStyle(color: context.palette.muted, fontSize: AppFont.caption)),
            ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, CompareRow row, bool shaded) {
    final best = row.bestIndex;
    return Container(
      color: shaded ? fade(context.palette.text, .04) : null,
      padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: _labelW,
          child: Padding(
            padding: const EdgeInsets.only(left: AppSpace.xs, right: AppSpace.compact),
            child: Text(row.label, style: TextStyle(color: context.palette.muted, fontSize: AppFont.footnote)),
          ),
        ),
        for (var i = 0; i < row.cells.length; i++)
          SizedBox(
            width: _colW,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xs),
              child: Text(
                row.cells[i].isEmpty ? '—' : row.cells[i],
                style: TextStyle(
                  fontSize: AppFont.footnote,
                  fontWeight: best == i ? FontWeight.w800 : FontWeight.w500,
                  color: best == i ? context.palette.green : context.palette.text,
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

// ───────────────────────── Maşın müqayisəsi ─────────────────────────

class CarCompareScreen extends StatefulWidget {
  const CarCompareScreen({super.key});

  @override
  State<CarCompareScreen> createState() => _CarCompareScreenState();
}

class _CarCompareScreenState extends State<CarCompareScreen> {
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadMissing());
  }

  Future<void> _loadMissing() async {
    final todo = carCompare.items.where((l) => !l.detailsLoaded).toList();
    if (todo.isEmpty) return;
    setState(() => _loading = true);
    for (final l in todo) {
      try {
        await TurboAz.loadDetails(l);
        analyzeCar(l);
        await CarStore.instance.refreshFrom([l]);
      } catch (_) {}
      if (mounted) setState(() {});
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: carCompare,
        builder: (context, _) {
          final cars = carCompare.items;
          String p(CarListing l, String k) => l.props[k] ?? '';
          return _CompareTable(
            title: 'Müqayisə',
            loading: _loading,
            columns: [
              for (final l in cars)
                CompareColumn(
                  title: l.title,
                  thumb: l.thumb,
                  onOpen: () => Navigator.of(context).push(fadeScaleRoute(AvtoDetailScreen(listing: l))),
                  onRemove: () => carCompare.remove(l),
                ),
            ],
            rows: [
              CompareRow('Qiymət', [for (final l in cars) '${l.approxPrice ? '≈ ' : ''}${fmtNum(l.price)} ₼'],
                  values: [for (final l in cars) l.price]),
              CompareRow('Bazar ortası', [for (final l in cars) l.median == null ? '' : '~${fmtNum(l.median!.round())} ₼']),
              CompareRow('Bazara görə',
                  [for (final l in cars) l.discount == null ? '' : _pct(l.discount!)],
                  values: [for (final l in cars) l.discount], lowerIsBetter: false),
              CompareRow('İl', [for (final l in cars) l.year?.toString() ?? ''],
                  values: [for (final l in cars) l.year], lowerIsBetter: false),
              CompareRow('Yürüş', [for (final l in cars) l.mileageKm == null ? '' : '${fmtNum(l.mileageKm!)} km'],
                  values: [for (final l in cars) l.mileageKm]),
              CompareRow('Mühərrik', [for (final l in cars) p(l, 'Mühərrik').isNotEmpty ? p(l, 'Mühərrik') : (l.engineL == null ? '' : '${l.engineL!.toStringAsFixed(1)} L')]),
              CompareRow('Yanacaq', [for (final l in cars) p(l, 'Yanacaq növü')]),
              CompareRow('Sürətlər qutusu', [for (final l in cars) p(l, 'Sürətlər qutusu')]),
              CompareRow('Ötürücü', [for (final l in cars) p(l, 'Ötürücü')]),
              CompareRow('Ban növü', [for (final l in cars) p(l, 'Ban növü')]),
              CompareRow('Rəng', [for (final l in cars) p(l, 'Rəng')]),
              CompareRow('Vəziyyəti', [for (final l in cars) p(l, 'Vəziyyəti')]),
              CompareRow('Bazar', [for (final l in cars) p(l, 'Hansı bazar üçün yığılıb')]),
              CompareRow('Şəhər', [for (final l in cars) l.city]),
              CompareRow('Satıcı', [for (final l in cars) l.isSalon ? 'salon' : 'şəxsi']),
              CompareRow('VIN', [for (final l in cars) !l.detailsLoaded ? 'Yoxlanılmayıb' : l.vin == null ? 'yoxdur' : 'var']),
              CompareRow('Risk', [for (final l in cars) !l.detailsLoaded ? 'Yoxlanılmayıb' : _risk(l.redFlags.length, l.warnings.length)],
                  values: [for (final l in cars) l.detailsLoaded ? l.redFlags.length * 10 + l.warnings.length : null]),
            ],
          );
        },
      );
}

// ───────────────────────── Telefon müqayisəsi ─────────────────────────

class PhoneCompareScreen extends StatelessWidget {
  const PhoneCompareScreen({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: phoneCompare,
        builder: (context, _) {
          final ps = phoneCompare.items;
          return _CompareTable(
            title: 'Müqayisə',
            columns: [
              for (final l in ps)
                CompareColumn(
                  title: l.modelKey ?? l.title,
                  thumb: l.thumb,
                  onOpen: () => Navigator.of(context)
                      .push(fadeScaleRoute(DetailScreen(listing: l, heroTag: 'cmp${l.uid}'))),
                  onRemove: () => phoneCompare.remove(l),
                ),
            ],
            rows: [
              CompareRow('Qiymət', [for (final l in ps) '${l.price} ₼'], values: [for (final l in ps) l.price]),
              CompareRow('Bazar ortası', [for (final l in ps) l.median == null ? '' : '~${l.median!.round()} ₼']),
              CompareRow('Bazara görə', [for (final l in ps) l.discount == null ? '' : _pct(l.discount!)],
                  values: [for (final l in ps) l.discount], lowerIsBetter: false),
              CompareRow('Elan', [for (final l in ps) l.title]),
              CompareRow('Mənbə', [for (final l in ps) l.source.label]),
              CompareRow('Şəhər', [for (final l in ps) l.city]),
              CompareRow('Satıcı', [for (final l in ps) l.isShop ? 'mağaza' : 'şəxsi']),
              CompareRow('Yenilənib', [for (final l in ps) ago(l.updatedAt)]),
              CompareRow('Şəkil', [for (final l in ps) l.photos.isEmpty ? '' : '${l.photos.length}']),
              CompareRow('Risk', [for (final l in ps) _risk(l.redFlags.length, l.warnings.length)],
                  values: [for (final l in ps) l.redFlags.length * 10 + l.warnings.length]),
            ],
          );
        },
      );
}

String _pct(double d) => d >= .995 && d < 1 ? '99%-dən çox ucuz' : d >= 0 ? '${(d * 100).round()}% ucuz' : '${(-d * 100).round()}% baha';

String _risk(int red, int warn) {
  if (red == 0 && warn == 0) return 'yoxdur';
  return [if (red > 0) '$red risk', if (warn > 0) '$warn xəbərdarlıq'].join(', ');
}

/// Detal səhifələrinin başlığında ⇄ düyməsi
class CompareToggle<T> extends StatelessWidget {
  const CompareToggle({super.key, required this.list, required this.item, required this.screen});
  final CompareList<T> list;
  final T item;
  final Widget Function() screen;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: list,
        builder: (context, _) {
          final on = list.contains(item);
          return IconButton(
            tooltip: on ? 'Müqayisədən çıxar' : 'Müqayisəyə əlavə et',
            onPressed: () {
              HapticFeedback.lightImpact();
              final r = list.toggle(item);
              final m = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
              if (r == null) {
                m.showSnackBar(const SnackBar(content: Text('Maksimum 3 elan müqayisə olunur')));
              } else if (r && list.count >= 2) {
                m.showSnackBar(SnackBar(
                  content: Text('Müqayisədə ${list.count} elan'),
                  action: SnackBarAction(
                    label: 'Müqayisə et',
                    textColor: context.palette.cyan,
                    onPressed: () => Navigator.of(context).push(fadeScaleRoute(screen())),
                  ),
                ));
              } else {
                m.showSnackBar(SnackBar(
                  duration: const Duration(milliseconds: 1400),
                  content: Text(r ? 'Müqayisəyə əlavə olundu — daha birini seç' : 'Müqayisədən çıxarıldı'),
                ));
              }
            },
            icon: Icon(Icons.balance_rounded, color: on ? context.palette.green : context.palette.text),
          );
        },
      );
}
