import 'dart:convert';
import 'package:http/http.dart' as http;

class TranslationService {
  static Future<String> suggest(String english, {http.Client? client}) async {
    final text = english.trim();
    if (text.isEmpty || utf8.encode(text).length > 200) {
      throw const FormatException('1–200 bayt arası İngilizce metin gir.');
    }
    final uri = Uri.https('api.mymemory.translated.net', '/get', {
      'q': text, 'langpair': 'en|tr',
    });
    final transport = client ?? http.Client();
    try {
      final response = await transport.get(uri).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw const FormatException('Çeviri servisi yanıt vermedi.');
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map || data['responseStatus'].toString() != '200' || data['quotaFinished'] == true) {
        throw const FormatException('Çeviri servisi veya günlük limit kullanılamıyor.');
      }
      final payload = data['responseData'];
      final result = payload is Map ? payload['translatedText'] : null;
      if (result is! String || result.trim().isEmpty || result.trim().toLowerCase() == text.toLowerCase()) {
        throw const FormatException('Güvenilir bir anlam önerisi bulunamadı.');
      }
      return result.trim().replaceAll('&quot;', '"').replaceAll('&#39;', "'")
          .replaceAll('&apos;', "'").replaceAll('&amp;', '&');
    } finally {
      if (client == null) transport.close();
    }
  }
}
