/// Axtarışın bütün axını: hər iki saytdan çək → median → filtr → detal → analiz.
library;

import 'analysis.dart';
import 'models.dart';
import 'sources.dart';

class SearchResult {
  SearchResult(this.items, this.scanned, this.errors, {List<Listing>? observedItems})
      : observedItems = observedItems ?? items;
  final List<Listing> observedItems;
  final List<Listing> items;
  final int scanned;
  final List<String> errors;
}

class SearchService {
  static Future<SearchResult> run(
    SearchFilters f, {
    int pages = 4,
    void Function(String)? onProgress,
  }) async {
    final errors = <String>[];
    final since = f.maxAgeHours > 0
        ? DateTime.now().subtract(Duration(hours: f.maxAgeHours))
        : null;

    onProgress?.call('Elanlar çəkilir...');
    final futures = <Future<List<Listing>>>[];
    if (f.sources.contains(Source.tapaz)) {
      // Median üçün mağazaları da çəkirik; onlyPrivate filtri lokal tətbiq olunur.
      futures.add(TapAz.search(
        minPrice: f.minPrice != null ? (f.minPrice! * 0.5).round() : null,
        maxPrice: f.maxPrice,
        onlyPrivate: false,
        pages: pages,
        notOlderThan: since,
        onPartial: (m) => errors.add('tap.az: $m'),
      ).catchError((Object _) {
        errors.add('tap.az: Elanları yükləmək mümkün olmadı');
        return <Listing>[];
      }));
    }
    if (f.sources.contains(Source.lalafo)) {
      futures.add(Lalafo.search(pages: pages, notOlderThan: since, onPartial: (m) => errors.add('lalafo: $m'))
          .catchError((Object _) {
        errors.add('lalafo: Elanları yükləmək mümkün olmadı');
        return <Listing>[];
      }));
    }
    final all = (await Future.wait(futures)).expand((e) => e).toList();

    // Təkrarları sil
    final seen = <String>{};
    all.retainWhere((l) => seen.add(l.uid));

    assignMedians(all);
    // Birinci keçid: açar söz hələ yoxlanmır (tap.az təsvirləri sonra yüklənir)
    final kw = f.keywords;
    f.keywords = '';
    final cand = all.where((l) => matchesFilters(l, f)).toList();
    f.keywords = kw;

    // tap.az namizədlərinin təsvirini və şəkillərini yüklə (paralel, 4-4)
    final needDetail = cand.where((l) => l.source == Source.tapaz).toList();
    for (var i = 0; i < needDetail.length; i += 3) {
      onProgress?.call('Təsvirlər oxunur ${i + 1}/${needDetail.length}...');
      await Future.wait(needDetail.skip(i).take(3).map((l) async {
        try {
          await TapAz.loadDetails(l);
        } on AdGoneException {
          l.warnings.add(warnAdGone);
        } catch (e) {
          l.warnings.add(warnDetailFailed);
        }
      }));
    }

    for (final l in cand) {
      final keep = List<String>.from(l.warnings);
      analyzeText(l);
      l.warnings.addAll(keep.where((w) => !l.warnings.contains(w)));
      scamCheck(l);
    }

    // Açar sözlər təsvirdə də axtarılsın deyə filtri yenidən tətbiq et
    final result = cand
        .where((l) => matchesFilters(l, f))
        .where((l) => !f.hideRedFlags || l.redFlags.isEmpty)
        .toList()
      ..sort((a, b) => (b.discount ?? 0).compareTo(a.discount ?? 0));

    return SearchResult(result, all.length, errors, observedItems: all);
  }
}
