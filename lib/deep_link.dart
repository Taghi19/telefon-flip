/// Telegram bildirişindən tətbiqə keçid (deep link).
///
///   telefonflip://elan/tapaz/49475883
///   telefonflip://elan/lalafo/113875562
///
/// Telegram yalnız https linklərini açdığı üçün bot keçid səhifəsinə link verir:
///   https://taghi19.github.io/telefon-flip/o?s=tapaz&id=49475883
/// Səhifə tətbiqi yuxarıdakı sxemlə açır.
library;

import 'dart:async';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'analysis.dart';
import 'market_intel.dart';
import 'models.dart';
import 'screens/detail_screen.dart';
import 'screens/results_screen.dart' show GlassBackButton;
import 'sources.dart';
import 'ui.dart';

final appNavigatorKey = GlobalKey<NavigatorState>();

const _ua =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 '
    '(KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1';

class DeepLinks {
  static StreamSubscription<Uri>? _sub;
  static bool _gateLocked = true;
  static final Map<String, Uri> _pending = {};
  static final Set<String> _active = {};
  static String _key(Source source, String id) => '${source.name}:$id';
  static void setGateLocked(bool locked) {
    _gateLocked = locked;
    if (locked) return;
    final pending = _pending.values.toList();
    _pending.clear();
    for (final uri in pending) { _handle(uri); }
  }
  static void _release(Source source, String id) => _active.remove(_key(source, id));

  /// Tətbiq açılanda bir dəfə çağırılır. İlk link də bu axınla gəlir.
  static void init() {
    _sub ??= AppLinks().uriLinkStream.listen(_handle, onError: (Object _) {});
  }

  static ({Source source, String id})? parse(Uri u) {
    String? s, id;
    if (u.scheme == 'telefonflip' && u.host == 'elan' && u.pathSegments.length == 2) {
      s = u.pathSegments[0];
      id = u.pathSegments[1];
    } else if (u.scheme == 'https' && u.host == 'taghi19.github.io' &&
        const {'/telefon-flip/o', '/telefon-flip/o/', '/telefon-flip/o.html'}.contains(u.path)) {
      s = u.queryParameters['s'];
      id = u.queryParameters['id'];
    }
    if (id == null || !RegExp(r'^\d{1,12}$').hasMatch(id)) return null;
    final src = switch (s) {
      'tapaz' => Source.tapaz,
      'lalafo' => Source.lalafo,
      _ => null,
    };
    if (src == null) return null;
    return (source: src, id: id);
  }

  /// Push bildirişindən gələn linki açır (Android).
  static void open(Uri u) => _handle(u);

  static void _handle(Uri u) {
    final p = parse(u);
    if (p == null) return;
    final key = _key(p.source, p.id);
    if (_active.contains(key)) return;
    if (_gateLocked) { _pending[key] = u; return; }
    _active.add(key);
    var tries = 0;
    void go() {
      if (_gateLocked) { _active.remove(key); _pending[key] = u; return; }
      final nav = appNavigatorKey.currentState;
      if (nav == null) {
        if (tries++ < 50) { Future.delayed(const Duration(milliseconds: 200), go); }
        else { _active.remove(key); }
        return;
      }
      nav.push(fadeScaleRoute(DeepLinkScreen(source: p.source, id: p.id)));
    }

    go();
  }

  static String siteUrl(Source s, String id) =>
      s == Source.tapaz ? 'https://tap.az/elanlar/$id' : 'https://lalafo.az/azerbaijan/ads/id-$id';

  // ───────────── Elanı ID-yə görə yüklə ─────────────

  static Future<Listing> load(Source s, String id) async {
    final l = s == Source.tapaz ? await _tapaz(id) : await _lalafo(id);
    await MarketIntel.instance.load();
    final pm = parseModel(l.title);
    l.modelKey = pm?.key;
    if (pm != null) {
      l.median = MarketIntel.instance.model(pm.key)?.ask?.toDouble() ?? seedMedians[pm.key]?.toDouble();
    }
    final keep = List<String>.from(l.warnings);
    analyzeText(l);
    l.warnings.addAll(keep.where((w) => !l.warnings.contains(w)));
    scamCheck(l);
    return l;
  }

  static final _nextData = RegExp(
      r'<script id="__NEXT_DATA__" type="application/json">(.*?)</script>',
      dotAll: true);

  static Future<Listing> _tapaz(String id) async {
    final r = await http.get(Uri.parse('https://tap.az/elanlar/$id'), headers: {
      'user-agent': _ua,
      'accept': 'text/html,application/xhtml+xml',
      'accept-language': 'az,en;q=0.8',
    }).timeout(const Duration(seconds: 20));
    if (r.statusCode == 404 || r.statusCode == 410) throw AdGoneException();
    if (r.statusCode != 200) throw Exception('tap.az ${r.statusCode}');
    final m = _nextData.firstMatch(utf8.decode(r.bodyBytes));
    if (m == null) throw Exception('tap.az səhifəsi oxunmadı');
    final state = jsonDecode(m.group(1)!)['props']?['pageProps']?['apolloState'] as Map?;
    final ad = findTapAd(state, id);
    if (ad == null || (ad['id'] == null && ad['legacyResourceId'] == null && ad['path'] == null)) {
      throw AdGoneException();
    }

    String? sim;
    for (final p in (ad['properties'] as List? ?? const [])) {
      if (p is Map && p['name'] == 'Sim-kart') sim = (p['value'] ?? '').toString().trim();
    }
    final photos = [
      for (final p in (ad['photos'] as List? ?? const []))
        if (p is Map && p['url'] is String) p['url'] as String,
    ];
    final path = (ad['path'] ?? '/elanlar/$id').toString();
    final l = Listing(
      source: Source.tapaz,
      id: id,
      title: (ad['title'] ?? '').toString(),
      price: num.tryParse('${ad['price'] ?? 0}')?.round() ?? 0,
      url: 'https://tap.az$path',
      isShop: ad['shop'] != null,
      city: (ad['region'] ?? '').toString(),
      updatedAt: DateTime.tryParse('${ad['updatedAt'] ?? ''}'),
      thumb: photos.isNotEmpty ? photos.first : null,
      description: (ad['body'] ?? '').toString(),
      photos: photos,
      sim: sim,
    );
    final st = ad['status']?.toString();
    if (st != null && st != 'APPROVED') l.warnings.add(warnAdGone);
    return l;
  }

  static Future<Listing> _lalafo(String id) async {
    final r = await http.get(Uri.parse('https://lalafo.az/api/search/v3/feed/details/$id?expand=url'), headers: {
      'device': 'pc',
      'country-id': '13',
      'language': 'az_AZ',
      'user-agent': _ua,
      'accept': 'application/json',
    }).timeout(const Duration(seconds: 20));
    if (r.statusCode == 404 || r.statusCode == 410) throw AdGoneException();
    if (r.statusCode != 200) throw Exception('lalafo ${r.statusCode}');
    final i = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    if (i['id'] != null && '${i['id']}' != id) throw AdGoneException();
    final pathId = RegExp(r'id-(\d+)(?:[/?#]|$)').firstMatch('${i['url'] ?? ''}')?.group(1);
    if (pathId != null && pathId != id) throw AdGoneException();
    final imgs = <String>[];
    for (final im in (i['images'] as List? ?? const [])) {
      if (im is Map) {
        final u = im['original_url'] ?? im['url'] ?? im['thumbnail_url'];
        if (u is String && u.isNotEmpty) imgs.add(u);
      } else if (im is String) {
        imgs.add(im);
      }
    }
    final ts = i['created_time'];
    final path = (i['url'] ?? '/ads/id-$id').toString();
    return Listing(
      source: Source.lalafo,
      id: id,
      title: (i['title'] ?? '').toString(),
      price: num.tryParse('${i['price']}')?.round() ?? 0,
      url: path.startsWith('http') ? path : 'https://lalafo.az$path',
      isShop: i['user']?['pro'] == true,
      city: (i['city'] ?? '').toString(),
      updatedAt: ts is num ? DateTime.fromMillisecondsSinceEpoch((ts * 1000).round()) : null,
      thumb: imgs.isNotEmpty ? imgs.first : null,
      description: (i['description'] ?? '').toString(),
      photos: imgs,
    );
  }
}

/// Linkdən gələn elanı yükləyir, sonra analiz səhifəsinə keçir.
class DeepLinkScreen extends StatefulWidget {
  const DeepLinkScreen({super.key, required this.source, required this.id});
  final Source source;
  final String id;

  @override
  State<DeepLinkScreen> createState() => _DeepLinkScreenState();
}

class _DeepLinkScreenState extends State<DeepLinkScreen> {
  String? _error;
  bool _replaced = false;
  @override
  void dispose() {
    if (!_replaced) DeepLinks._release(widget.source, widget.id);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final l = await DeepLinks.load(widget.source, widget.id);
      if (!mounted) return;
      final route = fadeScaleRoute(DetailScreen(
        listing: l,
        heroTag: 'dl${l.uid}',
        generic: l.modelKey == null,
      ));
      _replaced = true;
      route.popped.whenComplete(() => DeepLinks._release(widget.source, widget.id));
      Navigator.of(context).replace(oldRoute: ModalRoute.of(context)!, newRoute: route);
    } on AdGoneException {
      if (mounted) setState(() => _error = 'Elan saytdan silinib — çox güman satılıb.');
    } catch (e) {
      if (mounted) setState(() => _error = 'Elan yüklənmədi: ${'$e'.replaceFirst('Exception: ', '')}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Scaffold(
      body: Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.lg, pad.top + AppSpace.sm, AppSpace.lg, pad.bottom + AppSpace.lg),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Align(alignment: Alignment.centerLeft, child: GlassBackButton()),
          const Spacer(),
          if (_error == null) ...[
            const LoadingRows(count: 2),
            const SizedBox(height: AppSpace.md),
            Center(child: Text('${widget.source.label} elanı açılır...', style: context.type.footnote)),
          ] else ...[
            ErrorState(message: _error!, onRetry: _load),
            const SizedBox(height: AppSpace.md),
            GradientButton(
              label: '${widget.source.label}-da aç',
              icon: Icons.open_in_new_rounded,
              secondary: true,
              onTap: () => launchUrl(
                Uri.parse(DeepLinks.siteUrl(widget.source, widget.id)),
                mode: LaunchMode.externalApplication,
              ),
            ),
          ],
          const Spacer(flex: 2),
        ]),
      ),
    );
  }
}
