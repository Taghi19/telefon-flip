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
      (median == null || median == 0) ? null : (median! - price) / median!;

  String get uid => '${source.name}:$id';

  Map<String, dynamic> toJson() => {
        'source': source.name,
        'id': id,
        'title': title,
        'price': price,
        'url': url,
        'isShop': isShop,
        'city': city,
        'updatedAt': updatedAt?.toIso8601String(),
        'thumb': thumb,
        'description': description,
        'photos': photos,
        'sim': sim,
        'modelKey': modelKey,
        'median': median,
        'redFlags': redFlags,
        'warnings': warnings,
      };

  static Listing fromJson(Map<String, dynamic> j) {
    List<String> list(String k) =>
        ((j[k] as List?) ?? const []).map((e) => '$e').toList();
    final l = Listing(
      source: Source.values.byName(j['source'] as String),
      id: '${j['id']}',
      title: (j['title'] as String?) ?? '',
      price: (j['price'] as num?)?.toInt() ?? 0,
      url: (j['url'] as String?) ?? '',
      isShop: (j['isShop'] as bool?) ?? false,
      city: (j['city'] as String?) ?? '',
      updatedAt: DateTime.tryParse((j['updatedAt'] as String?) ?? ''),
      thumb: j['thumb'] as String?,
      description: j['description'] as String?,
      photos: list('photos'),
      sim: j['sim'] as String?,
    );
    l.modelKey = j['modelKey'] as String?;
    l.median = (j['median'] as num?)?.toDouble();
    l.redFlags = list('redFlags');
    l.warnings = list('warnings');
    return l;
  }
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
