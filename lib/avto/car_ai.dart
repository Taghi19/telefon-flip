/// Avto: VIN deşifrəsi (NHTSA, pulsuz) və Claude ilə "al/alma" + şəkil yoxlaması.
library;

import 'dart:convert';
import 'dart:ui' show Rect;

import 'package:http/http.dart' as http;

import 'car_models.dart';
import 'turbo.dart' show TurboAz;

// ───────────────────────── VIN ─────────────────────────

class VinInfo {
  VinInfo({this.make, this.model, this.year, this.country, this.body, this.engine, this.error});
  final String? make;
  final String? model;
  final int? year;
  final String? country;
  final String? body;
  final String? engine;
  final String? error;

  bool get ok => error == null && make != null && make!.isNotEmpty;
}

class VinCheck {
  /// NHTSA vPIC — ABŞ və əksər beynəlxalq VIN-ləri deşifrə edir (açar lazım deyil)
  static Future<VinInfo> decode(String vin) async {
    final r = await http
        .get(Uri.parse('https://vpic.nhtsa.dot.gov/api/vehicles/DecodeVinValues/$vin?format=json'))
        .timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) return VinInfo(error: 'VIN servisi cavab vermədi (${r.statusCode})');
    final res = ((jsonDecode(r.body) as Map)['Results'] as List).first as Map;
    String? s(String k) {
      final v = '${res[k] ?? ''}'.trim();
      return v.isEmpty || v == 'Not Applicable' ? null : v;
    }

    final code = s('ErrorCode') ?? '0';
    final liters = double.tryParse(s('DisplacementL') ?? '');
    return VinInfo(
      make: s('Make'),
      model: s('Model'),
      year: int.tryParse(s('ModelYear') ?? ''),
      country: s('PlantCountry'),
      body: s('BodyClass'),
      engine: [if (liters != null) '${liters.toStringAsFixed(1).replaceAll('.', ',')} L', s('FuelTypePrimary')].whereType<String>().join(' · '),
      error: code == '0' ? null : 'VIN məlumatı təsdiqlənmədi (kod $code)',
    );
  }

  /// Elanla VIN arasında uyğunsuzluqlar
  static List<String> mismatches(CarListing l, VinInfo v) {
    final out = <String>[];
    if (!v.ok) return out;
    final make = l.make.toLowerCase();
    final vm = v.make!.toLowerCase();
    final sameMake = make.contains(vm) ||
        vm.contains(make) ||
        (make.startsWith('mercedes') && vm.startsWith('mercedes')) ||
        (make == 'vaz' && vm.contains('lada'));
    if (!sameMake) out.add('VIN-ə görə marka ${v.make}, elanda ${l.make}');
    String norm(String x) => x.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    final decoded = norm(v.model ?? '');
    final listed = norm(l.model);
    if (sameMake && decoded.isNotEmpty && listed.isNotEmpty && decoded != listed) {
      out.add('VIN-ə görə model ${v.model}, elanda ${l.model}');
    }
    if (v.year != null && l.year != null && v.year != l.year) {
      out.add('VIN-ə görə il ${v.year}, elanda ${l.year}');
    }
    return out;
  }

  /// ABŞ auksion tarixçəsi (qəza şəkilləri) üçün linklər
  static Map<String, String> historyLinks(String vin) => {
        'Google (auksion şəkilləri)': 'https://www.google.com/search?q=${Uri.encodeQueryComponent('"$vin" copart OR iaai OR "bid.cars"')}',
        'stat.vin': 'https://stat.vin/cars/$vin',
      };
}

// ───────────────────────── AI ─────────────────────────

class CarFinding {
  CarFinding({required this.image, this.bbox, required this.sign, required this.weight});
  final int image;
  final List<double>? bbox;
  final String sign;
  final String weight; // low | medium | high

  Rect? get rect {
    final b = bbox;
    if (b == null || b.length != 4) return null;
    if (b.any((v) => v < 0 || v > 1) || b[2] <= 0 || b[3] <= 0) return null;
    return Rect.fromLTWH(b[0], b[1], b[2] > 1 - b[0] ? 1 - b[0] : b[2], b[3] > 1 - b[1] ? 1 - b[1] : b[3]);
  }

  int get points => weight == 'high' ? 3 : (weight == 'medium' ? 2 : 1);
}

class CarVerdict {
  CarVerdict({
    required this.verdict,
    this.maxPrice,
    required this.summary,
    required this.reasons,
    required this.questions,
    this.sellerMessage,
    required this.findings,
    required this.photoQuality,
    required this.photos,
  });

  final String verdict; // AL | ALMA | YOXLA
  final int? maxPrice;
  final String summary;
  final List<String> reasons;
  final List<String> questions;
  final String? sellerMessage;
  final List<CarFinding> findings; // şəkillərdə tapılan əlamətlər
  final String photoQuality;
  final List<String> photos; // findings[].image bu siyahıya uyğundur

  List<CarFinding> forImage(int i) => findings.where((f) => f.image == i && f.rect != null).toList();
}

class CarAdvisor {
  CarAdvisor({required this.apiKey, required this.model, this.maxImages = 10});
  final String apiKey;
  final String model;
  final int maxImages;

  Future<CarVerdict> evaluate(CarListing l, {VinInfo? vin}) async {
    if (!l.detailsLoaded) await TurboAz.loadDetails(l);
    final photos = l.photos.take(maxImages).toList();

    final info = StringBuffer()
      ..writeln('turbo.az elanı: ${l.url}')
      ..writeln('Ad: ${l.title}')
      ..writeln('Qiymət: ${l.price} AZN${l.approxPrice ? ' (xarici valyutadan çevrilib)' : ''}')
      ..writeln('Bazar ortası (eyni model, ±1 il, yürüşə görə düzəldilmiş): '
          '${l.median?.round() ?? 'məlum deyil'} AZN (${l.sampleSize} elan)')
      ..writeln(l.priceDrop != null ? 'Qiymət əvvəl ${l.previousPrice} AZN idi — endirilib.' : '')
      ..writeln('Satıcı: ${l.isSalon ? 'salon' : 'şəxsi'}${l.owner != null ? ' (${l.owner})' : ''}')
      ..writeln('Xüsusiyyətlər:');
    l.props.forEach((k, v) => info.writeln('- $k: $v'));
    if (l.vin != null) info.writeln('VIN: ${l.vin}');
    if (vin != null && vin.ok) {
      info.writeln('VIN deşifrəsi (NHTSA): ${vin.make} ${vin.model ?? ''} ${vin.year ?? ''}, ${vin.country ?? ''}');
    }
    if (l.labels.isNotEmpty) info.writeln('Etiketlər: ${l.labels.join(', ')}');
    if (l.redFlags.isNotEmpty) info.writeln('Avtomatik qırmızı bayraqlar: ${l.redFlags.join('; ')}');
    if (l.warnings.isNotEmpty) info.writeln('Avtomatik xəbərdarlıqlar: ${l.warnings.join('; ')}');
    info
      ..writeln('Təsvir:')
      ..writeln(l.description ?? '(yoxdur)')
      ..writeln()
      ..writeln('${photos.length} şəkil var (0-dan ${photos.isEmpty ? 0 : photos.length - 1}-ə qədər). '
          'Nəticəni report_car ilə qaytar.');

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
        'max_tokens': 3500,
        'system': _system,
        'tools': [_tool],
        'tool_choice': {'type': 'tool', 'name': 'report_car'},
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
    if (toolUse == null || toolUse['input'] is! Map) throw Exception('AI nəticə qaytarmadı. Yenidən yoxla.');
    final o = Map<String, dynamic>.from(toolUse['input'] as Map);

    List<String> strs(String k) =>
        ((o[k] as List?) ?? const []).map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList();
    final findings = <CarFinding>[];
    for (final f in (o['photo_findings'] as List? ?? const [])) {
      if (f is! Map) continue;
      final img = f['image'];
      final idx = img is num ? img.toInt() : -1;
      if (idx < 0 || idx >= photos.length) continue;
      final raw = f['bbox'];
      List<double>? bbox;
      if (raw is List && raw.length == 4 && raw.every((e) => e is num)) {
        bbox = raw.map((e) => (e as num).toDouble()).toList();
      }
      final sign = '${f['sign'] ?? ''}'.trim();
      if (sign.isEmpty) continue;
      findings.add(CarFinding(image: idx, bbox: bbox, sign: sign, weight: '${f['weight'] ?? 'low'}'));
    }
    findings.sort((a, b) => b.points.compareTo(a.points));

    return CarVerdict(
      verdict: const {'AL','ALMA','YOXLA'}.contains(o['verdict']) ? o['verdict'] as String : 'YOXLA',
      maxPrice: o['max_price'] is num && o['max_price'] > 0 ? (o['max_price'] as num).toInt() : null,
      summary: '${o['summary'] ?? ''}',
      reasons: strs('reasons'),
      questions: strs('questions'),
      sellerMessage: o['seller_message'] as String?,
      findings: findings,
      photoQuality: '${o['photo_quality'] ?? 'limited'}',
      photos: photos,
    );
  }

  static const _system = '''
Sən Bakıda turbo.az-dan ucuz maşın alıb sataraq qazanc edən alıcının köməkçisisən. Məqsəd: elanın
sərfəli olub-olmadığını və maşında gizli problem olub-olmadığını müəyyən etmək. Bütün mətnləri
Azərbaycan dilində, qısa və konkret yaz.

Şəkilləri yoxla və photo_findings-ə yaz:
- Boya: qonşu detallar arasında rəng/parıltı fərqi (rənglənmiş qapı, kapot, bamper), boya axıntısı.
- Boşluqlar: kapot, qapı, baqaj, fara ətrafında qeyri-bərabər aralıqlar — qəza və ya detal dəyişməsi.
- Qəza izləri: əzik, cızıq, çat, deformasiya, şüşədə çat, fara içində nəm.
- Pas, korroziya, altda yağ izi (görünürsə).
- Salon: sükan, ötürmə qolu, oturacaqların aşınması yürüşlə uyğun gəlirmi (az yürüşdə çox aşınma —
  yürüş bükülmüş ola bilər).
- Panel: yanan xəbərdarlıq lampaları (Check Engine, airbag, ABS), göstərilən yürüş elandakı ilə eynidirmi.
- Təkərlər: qeyri-bərabər yeyilmə.

Qaydalar:
1. Yalnız şəkildə həqiqətən gördüyünü yaz. İşıq, əks olunma, kir, yağış damcısı ilə izah oluna bilən
   şeyləri əlamət sayma və ya weight = "low" ver.
2. Hər əlamət üçün bbox ver: [x, y, w, h], HƏMİN şəklin ölçüsünə nisbətən 0–1 arası, sol yuxarı
   küncdən. Yeri dəqiq göstərə bilmirsənsə bbox yazma.
3. verdict: "AL" — qiymət bazardan aşağıdır və ciddi risk görünmür; "ALMA" — qəza/sənəd/ciddi
   texniki risk var və ya qiymət baha; "YOXLA" — sərfəli ola bilər, amma əvvəl yoxlanmalıdır.
4. max_price: alıcı yenidən satıb ~15-20% qazanc etmək üçün ən çox neçəyə almalıdır (AZN).
   Bazar ortası məlum deyilsə, öz bilgin əsasında ehtiyatlı təxmin ver.
5. ABŞ bazarı (Amerika) üçün yığılmış maşınlar çox vaxt auksiondan, qəzalı gəlir — bunu nəzərə al və
   VIN tarixçəsini yoxlamağı tövsiyə et.
6. questions: satıcıdan soruşulmalı konkret suallar (servis tarixçəsi, rənglənmiş detallar, VIN,
   sənədlər, kredit/həbs, diaqnostika). seller_message: satıcıya göndəriləcək qısa, nəzakətli mesaj.
7. photo_quality: "good" — maşın hər tərəfdən, salon və panel görünür; "limited" — bəzi hissələr
   görünmür; "insufficient" — qərar vermək üçün az şəkil.''';

  static final Map<String, dynamic> _tool = {
    'name': 'report_car',
    'description': 'Maşın elanının qiymətləndirilməsi və şəkil yoxlaması',
    'input_schema': {
      'type': 'object',
      'properties': {
        'verdict': {
          'type': 'string',
          'enum': ['AL', 'ALMA', 'YOXLA'],
        },
        'max_price': {'type': 'integer', 'description': 'AZN'},
        'summary': {'type': 'string'},
        'reasons': {
          'type': 'array',
          'items': {'type': 'string'},
        },
        'questions': {
          'type': 'array',
          'items': {'type': 'string'},
        },
        'seller_message': {'type': 'string'},
        'photo_findings': {
          'type': 'array',
          'items': {
            'type': 'object',
            'properties': {
              'image': {'type': 'integer'},
              'bbox': {
                'type': 'array',
                'items': {'type': 'number'},
                'minItems': 4,
                'maxItems': 4,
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
        'photo_quality': {
          'type': 'string',
          'enum': ['good', 'limited', 'insufficient'],
        },
      },
      'required': ['verdict', 'summary', 'reasons', 'questions', 'photo_findings', 'photo_quality'],
    },
  };
}
