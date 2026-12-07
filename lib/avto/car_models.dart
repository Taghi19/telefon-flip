/// Avto bölməsi: turbo.az elanı və axtarış filtrləri.
library;

class CarListing {
  CarListing({
    required this.id,
    required this.url,
    required this.title,
    required this.price,
    this.approxPrice = false,
    this.city = '',
    this.dateText = '',
    this.updatedAt,
    this.thumb,
    this.year,
    this.engineL,
    this.mileageKm,
    this.isSalon = false,
    this.toOrder = false,
    this.hasVinLabel = false,
  });

  final String id;
  final String url;
  final String title; // "Mercedes E 240"
  int price; // AZN (xarici valyutadırsa turbo.az-ın çevirdiyi ≈ qiymət)
  final bool approxPrice;
  final String city;
  final String dateText;
  final DateTime? updatedAt;
  final String? thumb;
  final int? year;
  final double? engineL;
  final int? mileageKm;
  final bool isSalon;
  final bool toOrder; // "Sifarişlə" — maşın hələ yoldadır
  final bool hasVinLabel;

  // ── Detal səhifəsindən ──
  bool detailsLoaded = false;
  Map<String, String> props = {};
  String? description;
  List<String> photos = [];
  String? vin;
  List<String> extras = [];
  List<String> labels = []; // Barter, Kredit
  String? owner;
  int? views;

  // ── Analiz ──
  double? median;
  int sampleSize = 0;
  List<String> redFlags = [];
  List<String> warnings = [];

  /// Qiymət tarixçəsi: əvvəllər görülən ən yüksək qiymət (endirim olubsa)
  int? previousPrice;
  DateTime? firstSeen;

  double? get discount => (median == null || median == 0) ? null : 1 - price / median!;

  int? get priceDrop => (previousPrice != null && previousPrice! > price) ? previousPrice! - price : null;

  /// Bazar müqayisəsi üçün açar: eyni ad (marka + model)
  String get nameKey => title.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

  String? get market => props['Hansı bazar üçün yığılıb'];
  String? get condition => props['Vəziyyəti'];
  String get make => props['Marka'] ?? title.split(' ').first;
  String get model => props['Model'] ?? title.split(' ').skip(1).join(' ');

  String get subtitle => [
        if (year != null) '$year',
        if (engineL != null) '${engineL!.toStringAsFixed(1)} L',
        if (mileageKm != null) '${_fmt(mileageKm!)} km',
      ].join(' · ');
}

String _fmt(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(' ');
    b.write(s[i]);
  }
  return b.toString();
}

String fmtNum(int n) => _fmt(n);

class CarMake {
  const CarMake(this.id, this.name);
  final String id;
  final String name;
}

class CarModel {
  const CarModel(this.id, this.name);
  final String id; // "145" və ya qrup üçün "group5"
  final String name;
  bool get isGroup => id.startsWith('group');
}

class CarFilters {
  CarFilters({
    this.make,
    Set<String>? modelIds,
    Map<String, String>? modelNames,
    this.yearFrom,
    this.yearTo,
    this.priceFrom,
    this.priceTo,
    this.mileageTo,
    this.notCrashed = true,
    this.notPainted = false,
    this.onlyPrivate = true,
    this.hideToOrder = true,
    this.minDiscount = 10,
    this.pages = 5,
  })  : modelIds = modelIds ?? {},
        modelNames = modelNames ?? {};

  CarMake? make;
  Set<String> modelIds;
  Map<String, String> modelNames; // id → ad (ekranda göstərmək üçün)
  int? yearFrom;
  int? yearTo;
  int? priceFrom;
  int? priceTo;
  int? mileageTo;
  bool notCrashed;
  bool notPainted;
  bool onlyPrivate;
  bool hideToOrder;
  int minDiscount;
  int pages;

  Map<String, dynamic> toJson() => {
        'makeId': make?.id,
        'makeName': make?.name,
        'modelIds': modelIds.toList(),
        'modelNames': modelNames,
        'yearFrom': yearFrom,
        'yearTo': yearTo,
        'priceFrom': priceFrom,
        'priceTo': priceTo,
        'mileageTo': mileageTo,
        'notCrashed': notCrashed,
        'notPainted': notPainted,
        'onlyPrivate': onlyPrivate,
        'hideToOrder': hideToOrder,
        'minDiscount': minDiscount,
        'pages': pages,
      };

  static CarFilters fromJson(Map<String, dynamic> j) => CarFilters(
        make: j['makeId'] == null ? null : CarMake('${j['makeId']}', '${j['makeName'] ?? ''}'),
        modelIds: ((j['modelIds'] as List?) ?? const []).map((e) => '$e').toSet(),
        modelNames: ((j['modelNames'] as Map?) ?? const {}).map((k, v) => MapEntry('$k', '$v')),
        yearFrom: j['yearFrom'] as int?,
        yearTo: j['yearTo'] as int?,
        priceFrom: j['priceFrom'] as int?,
        priceTo: j['priceTo'] as int?,
        mileageTo: j['mileageTo'] as int?,
        notCrashed: (j['notCrashed'] as bool?) ?? true,
        notPainted: (j['notPainted'] as bool?) ?? false,
        onlyPrivate: (j['onlyPrivate'] as bool?) ?? true,
        hideToOrder: (j['hideToOrder'] as bool?) ?? true,
        minDiscount: (j['minDiscount'] as int?) ?? 10,
        pages: (j['pages'] as int?) ?? 5,
      );
}

class CarSearchResult {
  CarSearchResult(this.items, this.scanned, this.errors);
  final List<CarListing> items; // filtrlənmiş, ən ucuzdan
  final int scanned;
  final List<String> errors;
}
