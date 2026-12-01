/// Elan və axtarış filtrləri üçün modellər.
library;

enum Source { tapaz, lalafo }

extension SourceName on Source {
  String get label => this == Source.tapaz ? 'tap.az' : 'lalafo';
}

class Listing {
  Listing({
    required this.source,
    required this.id,
    required this.title,
    required this.price,
    required this.url,
    required this.isShop,
    this.city = '',
    this.updatedAt,
    this.thumb,
    this.description,
    this.photos = const [],
    this.sim,
  });

  final Source source;
  final String id;
  final String title;
  final int price;
  final String url;
  final bool isShop;
  final String city;
  final DateTime? updatedAt;
  final String? thumb;

  /// Detal səhifəsindən sonradan doldurulur (tap.az üçün).
  String? description;
  List<String> photos;
  String? sim;

  /// Analizdən sonra doldurulur.
  String? modelKey;
  double? median;
  List<String> redFlags = [];
  List<String> warnings = [];

  double? get discount =>
      (median == null || median == 0) ? null : 1 - price / median!;

  String get uid => '${source.name}:$id';
}

class SearchFilters {
  SearchFilters({
    Set<Source>? sources,
    Set<String>? generations,
    Set<String>? variants,
    Set<String>? storages,
    this.minPrice,
    this.maxPrice,
    this.minDiscount = 15,
    this.onlyPrivate = true,
    this.hideRedFlags = true,
    this.maxAgeHours = 48,
    this.keywords = '',
  })  : sources = sources ?? {Source.tapaz, Source.lalafo},
        generations = generations ?? {'13', '14', '15', '16', '17'},
        variants = variants ?? {'', 'Pro', 'Pro Max', 'Plus', 'Air'},
        storages = storages ?? {};

  Set<Source> sources;

  /// '13', '14' ... '18'
  Set<String> generations;

  /// '' (adi), 'Pro', 'Pro Max', 'Plus', 'Air', 'mini'
  Set<String> variants;

  /// '128GB', '256GB' ... boşdursa hamısı
  Set<String> storages;
  int? minPrice;
  int? maxPrice;
  int minDiscount;
  bool onlyPrivate;
  bool hideRedFlags;
  int maxAgeHours;
  String keywords;
}
