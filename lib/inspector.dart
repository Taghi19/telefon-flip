/// AI Inspector — elan şəkillərində dəyişdirilmiş hissə (ekran, kamera, korpus...) əlamətləri.
/// Claude tool use ilə strukturlaşdırılmış JSON qaytarır, risk səviyyəsini tətbiq özü hesablayır.
/// Nəticələr jurnala yazılır; telefon əldə yoxlanandan sonra real nəticə qeyd olunur
/// və AI-nin dəqiqliyi hesablanır.
library;

import 'dart:convert';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

// ───────────────────────── Hissələr, statuslar ─────────────────────────

enum PartKind { display, frontCamera, housing, backGlass, cameraLens, screws }

extension PartKindX on PartKind {
  String get key => switch (this) {
        PartKind.display => 'display',
        PartKind.frontCamera => 'front_camera',
        PartKind.housing => 'housing',
        PartKind.backGlass => 'back_glass',
        PartKind.cameraLens => 'camera_lens',
        PartKind.screws => 'screws',
      };

  String get title => switch (this) {
        PartKind.display => 'Ekran',
        PartKind.frontCamera => 'Ön kamera',
        PartKind.housing => 'Korpus / çərçivə',
        PartKind.backGlass => 'Arxa şüşə',
        PartKind.cameraLens => 'Kamera lensi',
        PartKind.screws => 'Vintlər / açılma izləri',
      };
}

PartKind? partFromKey(String? k) {
  for (final p in PartKind.values) {
    if (p.key == k) return p;
  }
  return null;
}

enum PartStatus { ok, suspicious, likelyReplaced, notVisible }

extension PartStatusX on PartStatus {
  String get key => switch (this) {
        PartStatus.ok => 'ok',
        PartStatus.suspicious => 'suspicious',
        PartStatus.likelyReplaced => 'likely_replaced',
        PartStatus.notVisible => 'not_visible',
      };

  String get title => switch (this) {
        PartStatus.ok => 'Problem görünmür',
        PartStatus.suspicious => 'Şübhəli',
        PartStatus.likelyReplaced => 'Çox güman dəyişdirilib',
        PartStatus.notVisible => 'Şəkildə görünmür',
      };

  bool get flagged => this == PartStatus.suspicious || this == PartStatus.likelyReplaced;
}

PartStatus statusFromKey(String? k) {
  for (final s in PartStatus.values) {
    if (s.key == k) return s;
  }
  return PartStatus.notVisible;
}

enum EvidenceWeight { low, medium, high }

extension EvidenceWeightX on EvidenceWeight {
  int get points => index + 1; // low 1, medium 2, high 3
}

EvidenceWeight weightFromKey(String? k) => switch (k) {
      'high' => EvidenceWeight.high,
      'medium' => EvidenceWeight.medium,
      _ => EvidenceWeight.low,
    };

/// unknown < low < medium < high (index sırası ilə müqayisə olunur)
enum RiskLevel { unknown, low, medium, high }

extension RiskLevelX on RiskLevel {
  String get label => switch (this) {
        RiskLevel.unknown => 'Yoxlamaq mümkün deyil',
        RiskLevel.low => 'Aşağı risk',
        RiskLevel.medium => 'Orta risk',
        RiskLevel.high => 'Yüksək risk',
      };
}

RiskLevel _maxRisk(RiskLevel a, RiskLevel b) => a.index >= b.index ? a : b;

// ───────────────────────── Model ─────────────────────────

/// Şəkildə dairəyə alınacaq əlamət
class Evidence {
  Evidence({required this.image, this.bbox, required this.sign, required this.weight});

  final int image; // elanın neçənci şəkli (0-dan)
  final List<double>? bbox; // [x, y, w, h], 0–1 arası
  final String sign;
  final EvidenceWeight weight;

  /// Etibarlı bbox → normallaşdırılmış Rect (0–1)
  Rect? get rect {
    final b = bbox;
    if (b == null || b.length != 4) return null;
    if (b[0] >= 1 || b[1] >= 1 || b.any((v) => !v.isFinite || v < 0 || v > 1) || b[2] <= 0 || b[3] <= 0) return null;
    final w = b[2] > 1 - b[0] ? 1 - b[0] : b[2];
    final h = b[3] > 1 - b[1] ? 1 - b[1] : b[3];
    return Rect.fromLTWH(b[0], b[1], w, h);
  }

  Map<String, dynamic> toJson() => {
        'image': image,
        'bbox': bbox,
        'sign': sign,
        'weight': weight.name,
      };

  static Evidence? fromJson(dynamic j) {
    if (j is! Map) return null;
    final img = j['image'];
    final raw = j['bbox'];
    List<double>? bbox;
    if (raw is List && raw.length == 4 && raw.every((e) => e is num)) {
      bbox = raw.map((e) => (e as num).toDouble()).toList();
    }
    return Evidence(
      image: img is num && img.isFinite && img == img.truncate() ? img.toInt() : -1,
      bbox: bbox,
      sign: '${j['sign'] ?? ''}'.trim(),
      weight: weightFromKey(j['weight'] as String?),
    );
  }
}

class PartReport {
  PartReport({required this.part, required this.status, required this.evidence});

  final PartKind part;
  final PartStatus status;
  final List<Evidence> evidence;

  int get points =>
      evidence.fold<int>(0, (s, e) => s + e.weight.points) + (status == PartStatus.likelyReplaced ? 3 : 0);

  RiskLevel get risk => switch (status) {
        PartStatus.notVisible => RiskLevel.unknown,
        PartStatus.likelyReplaced => RiskLevel.high,
        PartStatus.suspicious => points >= 4 ? RiskLevel.high : RiskLevel.medium,
        PartStatus.ok => points >= 4 ? RiskLevel.medium : RiskLevel.low,
      };

  Map<String, dynamic> toJson() => {
        'part': part.key,
        'status': status.key,
        'evidence': evidence.map((e) => e.toJson()).toList(),
      };
}

class HistoryEntry {
  HistoryEntry(this.part, this.label);
  final String part; // "Display", "Battery", ...
  final String label; // genuine | unknown | used | serviced

  Map<String, dynamic> toJson() => {'part': part, 'label': label};
}

class Sign {
  Sign(this.part, this.evidence);
  final PartKind part;
  final Evidence evidence;
}

class Inspection {
  Inspection({
    required this.components,
    required this.historyFound,
    required this.history,
    required this.textFlags,
    required this.photoQuality,
    required this.recommendation,
  });

  final List<PartReport> components; // həmişə 6 hissə, PartKind sırası ilə
  final bool historyFound;
  final List<HistoryEntry> history;
  final List<String> textFlags;
  final String photoQuality; // good | limited | insufficient
  final String recommendation;

  /// Parts and Service History skrinşotunda "Unknown Part" — qəti sübut
  bool get hasUnknownPart => history.any((h) => h.label == 'unknown');

  PartReport part(PartKind k) => components.firstWhere((c) => c.part == k);

  RiskLevel get overallRisk {
    if (hasUnknownPart) return RiskLevel.high;
    final visible = components.where((c) => c.status != PartStatus.notVisible).toList();
    if (visible.any((c) => c.risk == RiskLevel.high)) return RiskLevel.high;
    // Ekran görünmürsə və skrinşot yoxdursa "aşağı risk" demirik
    if (part(PartKind.display).status == PartStatus.notVisible && !historyFound) return RiskLevel.unknown;
    if (visible.isEmpty) return RiskLevel.unknown;
    var level = visible.map((c) => c.risk).reduce(_maxRisk);
    if (textFlags.isNotEmpty) level = _maxRisk(level, RiskLevel.medium);
    return level;
  }

  /// Bütün əlamətlər, güclüdən zəifə
  List<Sign> get signs {
    final out = [
      for (final c in components)
        for (final e in c.evidence)
          if (e.sign.isNotEmpty) Sign(c.part, e),
    ];
    out.sort((a, b) => b.evidence.weight.points.compareTo(a.evidence.weight.points));
    return out;
  }

  List<Sign> signsForImage(int i) =>
      signs.where((s) => s.evidence.image == i && s.evidence.rect != null).toList();

  Map<String, dynamic> toJson() => {
        'components': components.map((c) => c.toJson()).toList(),
        'parts_history_screenshot': {
          'found': historyFound,
          'entries': history.map((h) => h.toJson()).toList(),
        },
        'text_flags': textFlags,
        'photo_quality': photoQuality,
        'recommendation': recommendation,
      };

  /// Modelin (və ya jurnalın) JSON-unu oxuyur; mövcud olmayan şəkil nömrələrini atır,
  /// çatışmayan hissələri "not_visible" kimi əlavə edir.
  static Inspection fromJson(Map<String, dynamic> j, {required int imageCount}) {
    final byPart = <PartKind, PartReport>{};
    for (final c in (j['components'] as List? ?? const [])) {
      if (c is! Map) continue;
      final p = partFromKey(c['part'] as String?);
      if (p == null) continue;
      final ev = [
        for (final e in (c['evidence'] as List? ?? const []))
          if (Evidence.fromJson(e) case final x? when x.image >= 0 && x.image < imageCount) x,
      ];
      final next = PartReport(part: p, status: statusFromKey(c['status'] as String?), evidence: ev);
      final prev = byPart[p];
      if (prev == null || next.risk.index > prev.risk.index ||
          (next.risk == prev.risk && next.points > prev.points)) byPart[p] = next;
    }
    final h = j['parts_history_screenshot'];
    final entries = <HistoryEntry>[];
    if (h is Map) {
      for (final e in (h['entries'] as List? ?? const [])) {
        if (e is Map) entries.add(HistoryEntry('${e['part'] ?? ''}', '${e['label'] ?? ''}'));
      }
    }
    return Inspection(
      components: [
        for (final p in PartKind.values)
          byPart[p] ?? PartReport(part: p, status: PartStatus.notVisible, evidence: const []),
      ],
      historyFound: h is Map && h['found'] == true,
      history: entries,
      textFlags: (j['text_flags'] as List? ?? const []).map((e) => '$e').where((e) => e.isNotEmpty).toList(),
      photoQuality: '${j['photo_quality'] ?? 'limited'}',
      recommendation: '${j['recommendation'] ?? ''}',
    );
  }
}

// ───────────────────────── Claude çağırışı ─────────────────────────

class PartsInspector {
  PartsInspector({required this.apiKey, required this.model, this.maxImages = 10});

  final String apiKey;
  final String model;
  final int maxImages;

  Future<Inspection> inspect(Listing l) async {
    final photos = l.photos.take(maxImages).toList();
    if (photos.isEmpty) throw Exception('Elanda şəkil yoxdur.');

    final info = StringBuffer()
      ..writeln('Elan məlumatı:')
      ..writeln('Başlıq: ${l.title}')
      ..writeln('Model açarı: ${l.modelKey ?? "?"}')
      ..writeln('Qiymət: ${l.price} AZN (bazar ortası: ${l.median?.round() ?? "məlum deyil"} AZN)')
      ..writeln('Təsvir:')
      ..writeln(l.description ?? '(yoxdur)')
      ..writeln()
      ..writeln('Yuxarıdakı ${photos.length} şəkli (0-dan ${photos.length - 1}-ə qədər) yoxla '
          'və nəticəni report_inspection ilə qaytar.');

    final content = <Map<String, dynamic>>[
      for (var i = 0; i < photos.length; i++) ...[
        {'type': 'text', 'text': 'Şəkil $i:'},
        {
          'type': 'image',
          'source': {'type': 'url', 'url': photos[i]},
        },
      ],
      {'type': 'text', 'text': info.toString()},
    ];

    final r = await http.post(
      Uri.parse('https://api.anthropic.com/v1/messages'),
      headers: {
        'x-api-key': apiKey,
        'anthropic-version': '2023-06-01',
        'content-type': 'application/json',
      },
      body: jsonEncode({
        'model': model,
        'max_tokens': 3000,
        'system': _system,
        'tools': [_tool],
        'tool_choice': {'type': 'tool', 'name': 'report_inspection'},
        'messages': [
          {'role': 'user', 'content': content}
        ],
      }),
    ).timeout(const Duration(seconds: 45)).timeout(const Duration(seconds: 45));
    final body = utf8.decode(r.bodyBytes);
    if (r.statusCode != 200) {
      if (body.contains('credit balance')) {
        throw Exception('Anthropic balansı bitib. console.anthropic.com → Billing → Buy credits.');
      }
      if (r.statusCode == 401) throw Exception('API açarı səhvdir. Ayarlarda yenisini yaz.');
      if (r.statusCode == 429) throw Exception('Çox sorğu göndərilib. Bir az sonra yenidən yoxla.');
      throw Exception('AI xidməti cavab vermədi. Sonra yenidən yoxla.');
    }
    final j = jsonDecode(body) as Map<String, dynamic>;
    final toolUse = (j['content'] as List).firstWhere(
      (b) => b is Map && b['type'] == 'tool_use',
      orElse: () => null,
    );
    if (toolUse == null || toolUse['input'] is! Map) {
      throw Exception('AI nəticə qaytarmadı. Yenidən yoxla.');
    }
    return Inspection.fromJson(
      Map<String, dynamic>.from(toolUse['input'] as Map),
      imageCount: photos.length,
    );
  }

  static const _system = '''
Sən işlənmiş iPhone-ların elan şəkillərini yoxlayan ekspertsən. Məqsəd: dəyişdirilmiş (qeyri-orijinal)
hissələrin vizual əlamətlərini tapmaq. Bütün "sign" və "recommendation" mətnlərini Azərbaycan dilində,
qısa və konkret yaz.

Hər hissə üçün yoxla:
- display: OLED əvəzinə incell/LCD əlamətləri — qalın və ya qeyri-bərabər çərçivə (bezel), ağ rəngin
  göyümtül/sarımtıl çalarda olması, tünd fonda qaranın boz görünməsi, Dynamic Island / notch ətrafında
  qeyri-səliqəli kəsim, ekranla korpus arasında boşluq və ya yapışqan izi.
- front_camera: ön kamera dəliyinin yerində sürüşmə, kəsimin fərqli forması.
- housing: çərçivədə əzik, rəng fərqi, ekranın korpusdan qalxması.
- back_glass: arxa şüşədə qabarcıq, kənarlarda yapışqan, logonun sürüşməsi, kamera çıxıntısı ətrafında boşluq.
- camera_lens: lens halqasının mərkəzdən sürüşməsi, lens altında toz, çat.
- screws: alt hissədəki pentalobe vintlərdə cızıq və ya yalanmış başlıq.

Qaydalar:
1. Yalnız şəkildə həqiqətən gördüyünü yaz. Təxmin etmə, əlamət uydurma.
2. Hissə şəkillərdə görünmürsə və ya qərar vermək üçün aydın deyilsə (ekran sönülüdür, bucaq uyğun
   deyil, şəkil bulanıqdır) status = "not_visible" ver — "ok" vermə.
3. "ok" yalnız hissə aydın görünür və heç bir əlamət yoxdursa verilir.
4. İşıq, əks olunma, ekran qoruyucusu (plyonka), örtük (chexol) və ya kamera effekti ilə izah oluna bilən
   şeyləri əlamət sayma və ya weight = "low" ver.
5. Hər əlamət üçün bbox ver: [x, y, w, h], HƏMİN şəklin ölçüsünə nisbətən 0–1 arası, sol yuxarı
   küncdən. Yeri dəqiq göstərə bilmirsənsə bbox yazma.
6. Şəkillərdən birində "Parts and Service History" / "Parçalar ve Servis Geçmişi" / "Детали и
   обслуживание" skrinşotu varsa, onu oxu və parts_history_screenshot-a yaz ("Genuine Apple Part" →
   genuine, "Unknown Part" / "Bilinmeyen" → unknown, "Used" → used, Apple servisi → serviced).
   Bu, vizual əlamətlərdən daha güclü sübutdur.
7. Elan mətnində ekran/hissə dəyişdirilməsinə işarə edən sözləri ("ekran dəyişilib", "copy",
   "incell", "servis görüb", "orijinal deyil", "ekranı açılıb") text_flags-ə yaz.
8. photo_quality: "good" — ekran yanılı, ön və arxa aydın görünür; "limited" — bəzi hissələr
   görünmür; "insufficient" — qərar vermək üçün yetərli deyil.
9. recommendation: alıcıya bir konkret növbəti addım. Skrinşot yoxdursa, Parts and Service History
   skrinşotunu satıcıdan istəməyi tövsiyə et.
10. Ümumi faiz və ya bal yazma — onu tətbiq özü hesablayır.''';

  static final Map<String, dynamic> _tool = {
    'name': 'report_inspection',
    'description': 'iPhone elanının hissə-hissə yoxlama nəticəsi',
    'input_schema': {
      'type': 'object',
      'properties': {
        'components': {
          'type': 'array',
          'description': 'Hər 6 hissə üçün bir element',
          'items': {
            'type': 'object',
            'properties': {
              'part': {
                'type': 'string',
                'enum': [for (final p in PartKind.values) p.key],
              },
              'status': {
                'type': 'string',
                'enum': [for (final s in PartStatus.values) s.key],
              },
              'evidence': {
                'type': 'array',
                'items': {
                  'type': 'object',
                  'properties': {
                    'image': {'type': 'integer', 'description': 'Şəklin nömrəsi (0-dan)'},
                    'bbox': {
                      'type': 'array',
                      'items': {'type': 'number'},
                      'minItems': 4,
                      'maxItems': 4,
                      'description': '[x, y, w, h], 0–1 arası',
                    },
                    'sign': {'type': 'string'},
                    'weight': {
                      'type': 'string',
                      'enum': ['low', 'medium', 'high'],
                    },
                  },
                  'required': ['image', 'sign', 'weight'],
                },
              },
            },
            'required': ['part', 'status', 'evidence'],
          },
        },
        'parts_history_screenshot': {
          'type': 'object',
          'properties': {
            'found': {'type': 'boolean'},
            'image': {'type': 'integer'},
            'entries': {
              'type': 'array',
              'items': {
                'type': 'object',
                'properties': {
                  'part': {'type': 'string'},
                  'label': {
                    'type': 'string',
                    'enum': ['genuine', 'unknown', 'used', 'serviced'],
                  },
                },
                'required': ['part', 'label'],
              },
            },
          },
          'required': ['found'],
        },
        'text_flags': {
          'type': 'array',
          'items': {'type': 'string'},
        },
        'photo_quality': {
          'type': 'string',
          'enum': ['good', 'limited', 'insufficient'],
        },
        'recommendation': {'type': 'string'},
      },
      'required': ['components', 'parts_history_screenshot', 'text_flags', 'photo_quality', 'recommendation'],
    },
  };
}

// ───────────────────────── Jurnal + dəqiqlik ─────────────────────────

/// Telefon əldə yoxlananda hissənin real vəziyyəti
enum Outcome { original, replaced }

class InspectionRecord {
  InspectionRecord({
    required this.listingUid,
    required this.title,
    required this.url,
    required this.price,
    required this.photos,
    required this.inspection,
    DateTime? date,
    Map<String, Outcome>? verified,
  })  : date = date ?? DateTime.now(),
        verified = verified ?? {};

  final String listingUid;
  final String title;
  final String url;
  final int price;
  final List<String> photos;
  final Inspection inspection;
  final DateTime date;
  final Map<String, Outcome> verified; // PartKind.key → nəticə

  Map<String, dynamic> toJson() => {
        'listingUid': listingUid,
        'title': title,
        'url': url,
        'price': price,
        'photos': photos,
        'date': date.toIso8601String(),
        'inspection': inspection.toJson(),
        'verified': verified.map((k, v) => MapEntry(k, v.name)),
      };

  static InspectionRecord? fromJson(dynamic j) {
    if (j is! Map) return null;
    try {
      final photos = (j['photos'] as List? ?? const []).map((e) => '$e').toList();
      final ver = <String, Outcome>{};
      (j['verified'] as Map? ?? const {}).forEach((k, v) {
        for (final o in Outcome.values) {
          if (o.name == v) ver['$k'] = o;
        }
      });
      return InspectionRecord(
        listingUid: '${j['listingUid']}',
        title: '${j['title'] ?? ''}',
        url: '${j['url'] ?? ''}',
        price: (j['price'] as num?)?.toInt() ?? 0,
        photos: photos,
        date: DateTime.tryParse('${j['date']}'),
        inspection: Inspection.fromJson(
          Map<String, dynamic>.from(j['inspection'] as Map),
          imageCount: photos.length,
        ),
        verified: ver,
      );
    } catch (_) {
      return null;
    }
  }
}

class PartAccuracy {
  int found = 0; // AI şübhələndi → dəyişdirilmiş çıxdı
  int falseAlarm = 0; // AI şübhələndi → orijinal çıxdı
  int correctOk = 0; // AI "ok" dedi → orijinal çıxdı
  int missed = 0; // AI "ok" dedi → dəyişdirilmiş çıxdı (ən təhlükəlisi)
  int notVisible = 0; // AI "görünmür" dedi
  int get total => found + falseAlarm + correctOk + missed;
}

class InspectionLog extends ChangeNotifier {
  InspectionLog._();
  static final instance = InspectionLog._();

  static const _key = 'inspections_v1';
  static const _maxRecords = 300;

  final List<InspectionRecord> records = [];
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    final s = (await SharedPreferences.getInstance()).getString(_key);
    if (s == null) return;
    try {
      for (final j in jsonDecode(s) as List) {
        final r = InspectionRecord.fromJson(j);
        if (r != null) records.add(r);
      }
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _save() async {
    if (records.length > _maxRecords) records.removeRange(_maxRecords, records.length);
    await (await SharedPreferences.getInstance())
        .setString(_key, jsonEncode(records.map((r) => r.toJson()).toList()));
  }

  /// Bu elanın son yoxlaması (elanı yenidən açanda göstərmək üçün)
  InspectionRecord? latestFor(String listingUid) {
    for (final r in records) {
      if (r.listingUid == listingUid) return r;
    }
    return null;
  }

  Future<InspectionRecord> add(Listing l, Inspection insp) async {
    // Eyni elanın köhnə yoxlamasındakı əl ilə qeyd olunmuş nəticələri saxla
    final old = latestFor(l.uid);
    final rec = InspectionRecord(
      listingUid: l.uid,
      title: l.title,
      url: l.url,
      price: l.price,
      photos: l.photos.take(10).toList(),
      inspection: insp,
      verified: old == null ? null : Map.of(old.verified),
    );
    records.insert(0, rec);
    await _save();
    notifyListeners();
    return rec;
  }

  Future<void> setOutcome(InspectionRecord rec, PartKind part, Outcome? o) async {
    if (o == null) {
      rec.verified.remove(part.key);
    } else {
      rec.verified[part.key] = o;
    }
    await _save();
    notifyListeners();
  }

  /// Yalnız hər elanın ən son yoxlaması sayılır
  Map<PartKind, PartAccuracy> accuracy() {
    final res = {for (final p in PartKind.values) p: PartAccuracy()};
    final seen = <String>{};
    for (final r in records) {
      if (!seen.add(r.listingUid)) continue;
      for (final p in PartKind.values) {
        final o = r.verified[p.key];
        if (o == null) continue;
        final st = r.inspection.part(p).status;
        final a = res[p]!;
        if (st == PartStatus.notVisible) {
          a.notVisible++;
        } else if (st.flagged) {
          o == Outcome.replaced ? a.found++ : a.falseAlarm++;
        } else {
          o == Outcome.original ? a.correctOk++ : a.missed++;
        }
      }
    }
    return res;
  }

  /// Prompt-u yaxşılaşdırmaq üçün: yoxlanmış qeydlər JSON kimi
  String exportVerified() => const JsonEncoder.withIndent('  ')
      .convert(records.where((r) => r.verified.isNotEmpty).map((r) => r.toJson()).toList());
}
