import 'package:flutter/material.dart';

import '../avto/car_store.dart';
import '../bina/bina.dart';
import '../favorites.dart';
import '../search_service.dart';
import '../settings.dart';
import '../ui.dart';
import 'avto_screen.dart';
import 'bina_screen.dart';
import 'detail_parts.dart';
import 'product_screen.dart';
import 'results_screen.dart';
import 'search_screen.dart';

typedef DiscoveryLoader = Future<SearchResult> Function();

/// Existing search/data services own filtering and analysis. This screen only
/// presents their results, and never manufactures offers or market statistics.
class DiscoveryScreen extends StatefulWidget {
  const DiscoveryScreen({super.key, required this.onFollowing, this.loader});
  final VoidCallback onFollowing;
  final DiscoveryLoader? loader;

  @override
  State<DiscoveryScreen> createState() => _DiscoveryScreenState();
}

class _DiscoveryScreenState extends State<DiscoveryScreen> {
  final _query = TextEditingController();
  SearchResult? _result;
  bool _busy = false;
  String? _error;
  String _progress = 'Uyğun elanlar axtarılır…';

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() { _busy = true; _error = null; });
    try {
      final SearchResult result;
      if (widget.loader != null) {
        result = await widget.loader!();
      } else {
        final filters = await AppSettings.loadFilters();
        result = await SearchService.run(filters, pages: await AppSettings.pages(),
          onProgress: (value) {
            if (mounted) setState(() => _progress = value);
          });
      }
      await Favorites.instance.refreshFrom(result.observedItems);
      if (!mounted) return;
      // Keep the last usable feed visible when both sources are unavailable.
      if (result.scanned == 0 && result.errors.isNotEmpty && _result != null) {
        setState(() => _error = 'Yenilənmə alınmadı. Əvvəlki nəticələr göstərilir.');
      } else {
        setState(() => _result = result);
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Elanlar yüklənmədi. Yenidən yoxla.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _phoneFilters() async {
    await openFeature(context, 'Telefon', const SearchScreen());
    if (mounted) _refresh();
  }

  void _search(String value) {
    FocusScope.of(context).unfocus();
    openFeature(context, 'Axtar', ProductScreen(initialQuery: value.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final items = _result?.items ?? [];
    return SafeArea(bottom: false, child: Center(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: AppSize.feedWidth),
        child: RefreshIndicator(onRefresh: _refresh, child: CustomScrollView(
          key: const PageStorageKey('discovery-feed'),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(padding: const EdgeInsets.fromLTRB(AppSpace.gutter, AppSpace.sm, AppSpace.gutter, 0),
              sliver: SliverToBoxAdapter(child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text.rich(TextSpan(children: [
                      const TextSpan(text: 'Telefon '),
                      TextSpan(text: 'Flip', style: TextStyle(color: context.palette.green)),
                    ]), style: context.type.title)),
                    SquareIconButton(icon: Icons.notifications_none_rounded,
                      label: 'Qiymət dəyişiklikləri', onTap: widget.onFollowing),
                  ]),
                  const SizedBox(height: AppSpace.xl),
                  Text('Yaxşı seçim buradan başlayır.', style: context.type.largeTitle),
                  const SizedBox(height: AppSpace.xl),
                  Row(children: [
                    Expanded(child: TextField(controller: _query,
                      textInputAction: TextInputAction.search,
                      onSubmitted: _search,
                      decoration: InputDecoration(hintText: 'Nə axtarırsan?',
                        prefixIcon: IconButton(tooltip: 'Axtar',
                          onPressed: () => _search(_query.text), icon: const Icon(Icons.search_rounded))),
                    )),
                    const SizedBox(width: AppSpace.sm),
                    SquareIconButton(icon: Icons.tune_rounded, label: 'Telefon filtrləri', onTap: _phoneFilters),
                  ]),
                  const SizedBox(height: AppSpace.lg),
                  Wrap(spacing: AppSpace.sm, runSpacing: AppSpace.sm, children: [
                    FilledButton(onPressed: _phoneFilters,
                      style: FilledButton.styleFrom(minimumSize: const Size(0, AppSize.tap),
                        backgroundColor: context.palette.green, foregroundColor: context.palette.onGreen,
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.inset),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm))),
                      child: const Text('Telefon')),
                    GlowChip(label: 'Avto', selected: false,
                      onTap: () => openFeature(context, 'Avto', const AvtoScreen())),
                    GlowChip(label: 'Ev', selected: false,
                      onTap: () => openFeature(context, 'Bina', const BinaScreen())),
                    GlowChip(label: 'Digər', selected: false,
                      onTap: () => _search(_query.text)),
                  ]),
                  ListenableBuilder(listenable: Listenable.merge([
                    Favorites.instance, CarStore.instance, HomeStore.instance,
                  ]), builder: (context, _) {
                    final count = savedPriceDrops;
                    if (count == 0) return const SizedBox(height: AppSpace.sm);
                    return Padding(padding: const EdgeInsets.only(top: AppSpace.lg),
                      child: Material(color: context.palette.accentSurface,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: ListTile(onTap: widget.onFollowing,
                          leading: Icon(Icons.trending_down_rounded, color: context.palette.green),
                          title: Text('İzlədiyin $count elanın qiyməti düşüb', style: context.type.callout),
                          trailing: const Icon(Icons.chevron_right_rounded)),
                      ));
                  }),
                  const SizedBox(height: AppSpace.lg),
                  Row(children: [
                    Expanded(child: Text('Baxmağa dəyər', style: context.type.title)),
                    TextButton(onPressed: _result == null ? _phoneFilters : () =>
                      Navigator.of(context).push(fadeScaleRoute(ResultsScreen(result: _result!))),
                      child: const Text('Hamısı')),
                  ]),
                  Text(_busy ? _progress : 'Telefon · seçdiyin filtrlərə uyğun', style: context.type.caption),
                  const SizedBox(height: AppSpace.lg),
                  if (_error != null) ErrorState(message: _error!, onRetry: _busy ? null : _refresh),
                  if (_result != null) for (final error in _result!.errors)
                    Padding(padding: const EdgeInsets.only(bottom: AppSpace.sm),
                      child: ErrorState(message: error, onRetry: _busy ? null : _refresh)),
                  if (!_busy && _error == null && items.isEmpty)
                    EmptyState(icon: Icons.travel_explore_rounded,
                      title: 'Uyğun elan hələ yoxdur',
                      message: 'Filtrləri dəyiş və ya başqa məhsul axtar.'),
                  if (!_busy && items.isEmpty)
                    TextButton(onPressed: _phoneFilters, child: const Text('Filtrləri dəyiş')),
                ])),
            ),
            if (_busy && items.isEmpty)
              SliverPadding(padding: const EdgeInsets.symmetric(horizontal: AppSpace.gutter),
                sliver: SliverToBoxAdapter(child: Column(children: [
                  const AspectRatio(aspectRatio: AppSize.listingAspect, child: Skeleton()),
                  const SizedBox(height: AppSpace.md),
                  const Skeleton(height: AppSize.largeIcon),
                  const SizedBox(height: AppSpace.sm),
                  const Skeleton(height: AppSize.inlineIcon),
                ]))),
            SliverPadding(padding: const EdgeInsets.fromLTRB(AppSpace.gutter, 0, AppSpace.gutter, AppSpace.xl),
              sliver: SliverList(delegate: SliverChildBuilderDelegate((context, index) =>
                Padding(padding: const EdgeInsets.only(bottom: AppSpace.lg),
                  child: ListingCard(l: items[index], heroPrefix: 'discover-', featured: true)),
                childCount: items.length > 12 ? 12 : items.length))),
          ],
        )),
      ),
    ));
  }
}

int get savedPriceDrops =>
    Favorites.instance.items.where((e) => e.listing.price > 0 && e.listing.price < e.savedPrice).length +
    CarStore.instance.favorites.where((e) => e.drop != null).length +
    HomeStore.instance.favorites.where((e) => HomeStore.instance.dropOf(e) != null).length;

/// Existing feature screens remain intact, with an explicit way back to the hub.
Future<void> openFeature(BuildContext context, String title, Widget screen) async {
  await Navigator.of(context).push(fadeScaleRoute(Scaffold(
    appBar: AppBar(title: Text(title, style: context.type.headline)),
    body: screen,
  )));
}
