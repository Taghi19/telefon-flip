/// Bakı metrosunun işləyən stansiyaları və ən yaxın stansiyanın hesablanması.
/// Koordinatlar OpenStreetMap-dən götürülüb (2026-12).
library;

import 'dart:math' as math;

class MetroStation {
  const MetroStation(this.name, this.lat, this.lng);
  final String name;
  final double lat, lng;
}

const bakuMetro = <MetroStation>[
  MetroStation('İçərişəhər', 40.36596, 49.83165),
  MetroStation('Sahil', 40.37173, 49.84457),
  MetroStation('28 May', 40.37986, 49.84864),
  MetroStation('Cəfər Cabbarlı', 40.37965, 49.84895),
  MetroStation('Gənclik', 40.39988, 49.85096),
  MetroStation('Nəriman Nərimanov', 40.40282, 49.87064),
  MetroStation('Bakmil', 40.41414, 49.87880),
  MetroStation('Ulduz', 40.41496, 49.89143),
  MetroStation('Koroğlu', 40.42086, 49.91809),
  MetroStation('Qara Qarayev', 40.41761, 49.93396),
  MetroStation('Neftçilər', 40.41116, 49.94257),
  MetroStation('Xalqlar Dostluğu', 40.39689, 49.95299),
  MetroStation('Əhmədli', 40.38556, 49.95395),
  MetroStation('Həzi Aslanov', 40.37304, 49.95357),
  MetroStation('Nizami', 40.37927, 49.83003),
  MetroStation('Elmlər Akademiyası', 40.37511, 49.81550),
  MetroStation('İnşaatçılar', 40.38908, 49.80231),
  MetroStation('20 Yanvar', 40.40418, 49.80768),
  MetroStation('Memar Əcəmi', 40.41068, 49.81391),
  MetroStation('Nəsimi', 40.42452, 49.82515),
  MetroStation('Azadlıq prospekti', 40.42598, 49.84293),
  MetroStation('Dərnəgül', 40.42544, 49.86179),
  MetroStation('Avtovağzal', 40.42151, 49.79522),
  MetroStation('8 Noyabr', 40.40187, 49.82051),
  MetroStation('Xocəsən', 40.42119, 49.77897),
  MetroStation('Şah İsmayıl Xətai', 40.38326, 49.87214),
];

class MetroDistance {
  const MetroDistance(this.station, this.meters);
  final MetroStation station;

  /// Düz xətt üzrə məsafə
  final double meters;

  /// Piyada vaxtı: küçələr düz getmədiyi üçün məsafə ×1.3, sürət ~4.8 km/saat
  int get walkMinutes => (meters * 1.3 / 80).ceil();

  String get distanceText =>
      meters < 1000 ? '${(meters / 10).round() * 10} m' : '${(meters / 1000).toStringAsFixed(1)} km';

  /// 25 dəqiqədən uzun yol piyada sayılmır
  bool get walkable => walkMinutes <= 25;

  String walkUrl(double fromLat, double fromLng) => 'https://www.google.com/maps/dir/?api=1'
      '&origin=$fromLat,$fromLng&destination=${station.lat},${station.lng}&travelmode=walking';
}

double _haversine(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(a.toDouble()));
}

/// Ən yaxın [count] stansiya. Bakıdan çox uzaqdırsa (>15 km) boş siyahı.
List<MetroDistance> nearestMetro(double lat, double lng, {int count = 2}) {
  if (count <= 0 || !lat.isFinite || !lng.isFinite || lat.abs() > 90 || lng.abs() > 180) return const [];
  final all = [
    for (final s in bakuMetro) MetroDistance(s, _haversine(lat, lng, s.lat, s.lng)),
  ]..sort((a, b) => a.meters.compareTo(b.meters));
  if (all.isEmpty || all.first.meters > 15000) return const [];
  // 28 May / Cəfər Cabbarlı kimi keçid stansiyaları bir dəfə göstər
  final out = <MetroDistance>[];
  for (final d in all) {
    if (out.any((o) => _haversine(o.station.lat, o.station.lng, d.station.lat, d.station.lng) < 250)) continue;
    out.add(d);
    if (out.length == count) break;
  }
  return out;
}
