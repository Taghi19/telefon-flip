/// Claude API ilə "al / alma" məsləhəti. Şəkillər də göndərilir.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'analysis.dart';
import 'models.dart';

class AiVerdict {
  AiVerdict({
    required this.verdict,
    required this.summary,
    required this.reasons,
    required this.questions,
    this.maxPrice,
    this.resalePrice,
    this.sellerMessage,
  });

  final String verdict; // AL | ALMA | YOXLA
  final String summary;
  final List<String> reasons;
  final List<String> questions;
  final int? maxPrice;
  final int? resalePrice;
  final String? sellerMessage;
}

class AiAdvisor {
  AiAdvisor({required this.apiKey, required this.model});

  final String apiKey;
  final String model;

  static const _system = '''
Sən Bakıda işlənmiş iPhone alıb-satan (flip) bir adama kömək edən ekspertsən. Onun öz telefon mağazası var.
Məqsəd: elanın problemsiz ("zavod") olub-olmadığını və qazanclı olub-olmadığını qiymətləndirmək.
Azərbaycan dilində, qısa və konkret yaz.

Bu bazarda tez-tez rast gəlinən tələlər (hamısını yoxla — mətndə və ŞƏKİLLƏRDƏ):
- "Parçalar ve Servis / Parts and Service History" ekranında "Bilinmeyen / Unknown part", "yeni kamera algılandı" → hissə dəyişib, ALMA.
- "Operatör Kilidi / Блокировка оператором" ekranında "SIM kilitli / SIM-карта заблокирована" → operator kilidi, ALMA. "SIM sınırlaması yok / Нет ограничений SIM" yaxşıdır.
- Model nömrəsi LL/A (ABŞ) və iPhone 14+ → yalnız eSIM, satmaq çətin. VC/A (Kanada) adətən unlocked-dir.
- Pil ekranında "Servis" xəbərdarlığı, pil < 80% → endirim səbəbi.
- Arxa/ön şüşədə çat, ekranda xətt və ya ləkə.
- "Bəyan olunmayıb / qeydiyyatsız" → IMEI qeydiyyatı lazımdır (rüsum + gömrük riski).
- "Kreditdən bağlanıb", "imeisi deaktiv", "xaricdə işləyir" → Azərbaycanda şəbəkə bloklu ola bilər.
- Bazardan 40%+ ucuz, şablon mətn, "yalnız WhatsApp", eyni satıcıda bir neçə ucuz flaqman → fırıldaq (beh tələbi).
- "Dubai" telefon → replika.
- iPhone Air hər yerdə yalnız eSIM-dir — bu normaldır.
Qazanc hesabı: satış qiyməti ≈ şəxsi satıcıların orta qiyməti; mağaza zəmanəti ilə bir az yuxarı. Qazanc < 80 AZN-dirsə, risk dəyməz.

YALNIZ bu JSON formatında cavab ver, başqa heç nə yazma:
{"verdict":"AL"|"ALMA"|"YOXLA","summary":"1-2 cümlə","reasons":["..."],"max_price":int|null,"resale_price":int|null,"questions":["satıcıdan soruşulacaq/istəniləcək şeylər"],"seller_message":"satıcıya göndəriləcək qısa mesaj (Azərbaycan dilində) və ya null"}''';

  Future<AiVerdict> evaluate(Listing l) async {
    final pm = parseModel(l.title);
    final newP = pm == null ? null : newPrices[pm.family];
    final info = StringBuffer()
      ..writeln('Sayt: ${l.source.label}')
      ..writeln('Başlıq: ${l.title}')
      ..writeln('Qiymət: ${l.price} AZN')
      ..writeln('Model açarı: ${l.modelKey ?? "?"}')
      ..writeln('Bazarda orta qiymət (şəxsi satıcılar): ${l.median?.round() ?? "məlum deyil"} AZN')
      ..writeln('Yeni (mağaza) qiyməti: ${newP ?? "məlum deyil"} AZN')
      ..writeln('Şəhər: ${l.city}')
      ..writeln('SIM növü (sayt xüsusiyyəti): ${l.sim ?? "məlum deyil"}')
      ..writeln('Satıcı mağazadır: ${l.isShop ? "bəli" : "xeyr"}')
      ..writeln('Avtomatik filtr qırmızı bayraqlar: ${l.redFlags.isEmpty ? "yoxdur" : l.redFlags.join(", ")}')
      ..writeln('Xəbərdarlıqlar: ${l.warnings.isEmpty ? "yoxdur" : l.warnings.join(", ")}')
      ..writeln('Şəkil sayı: ${l.photos.length}')
      ..writeln('Təsvir:')
      ..writeln(l.description ?? '(yoxdur)');

    final content = <Map<String, dynamic>>[
      for (final u in l.photos.take(8))
        {
          'type': 'image',
          'source': {'type': 'url', 'url': u},
        },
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
        'max_tokens': 1200,
        'system': _system,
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
    try {
    final j = jsonDecode(body) as Map<String, dynamic>;
    final text = ((j['content'] as List)
            .where((b) => b['type'] == 'text')
            .map((b) => b['text'] as String)
            .join())
        .trim();
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start < 0 || end <= start) {
      return AiVerdict(verdict: 'YOXLA', summary: text, reasons: const [], questions: const []);
    }
    final d = jsonDecode(text.substring(start, end + 1)) as Map<String, dynamic>;
    List<String> strs(dynamic v) => (v as List? ?? const []).map((e) => '$e').toList();
    int? toInt(dynamic v) {
      final n = num.tryParse('$v');
      return n != null && n.isFinite && n > 0 ? n.round() : null;
    }
    final verdict = '${d['verdict']}'.trim().toUpperCase();
    return AiVerdict(
      verdict: const {'AL', 'ALMA', 'YOXLA'}.contains(verdict) ? verdict : 'YOXLA',
      summary: '${d['summary'] ?? ''}',
      reasons: strs(d['reasons']),
      questions: strs(d['questions']),
      maxPrice: toInt(d['max_price']),
      resalePrice: toInt(d['resale_price']),
      sellerMessage: d['seller_message'] is String ? d['seller_message'] as String : null,
    );
    } on FormatException {
      throw Exception('AI cavabı oxunmadı. Yenidən yoxla.');
    } on TypeError {
      throw Exception('AI cavabının formatı uyğun deyil.');
    }
  }
}
