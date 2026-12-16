import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:vocabmind/services/translation_service.dart';

void main() {
  test('İngilizce metin doğru dil çiftiyle gönderilir ve Türkçe yanıt alınır', () async {
    final client = MockClient((request) async {
      expect(request.url.scheme, 'https');
      expect(request.url.host, 'api.mymemory.translated.net');
      expect(request.url.queryParameters['q'], 'achieve');
      expect(request.url.queryParameters['langpair'], 'en|tr');
      return http.Response.bytes(utf8.encode(jsonEncode({
        'responseStatus':200, 'responseData':{'translatedText':'başarmak'},
      })), 200);
    });
    expect(await TranslationService.suggest(' achieve ', client: client), 'başarmak');
  });
  test('Limit dolduğunda hata mesajı kelime anlamı olarak dönmez', () async {
    final client = MockClient((_) async => http.Response(jsonEncode({
      'responseStatus':429, 'quotaFinished':true,
      'responseData':{'translatedText':'quota exceeded'},
    }), 200));
    await expectLater(TranslationService.suggest('word', client: client), throwsFormatException);
  });
  test('Boş giriş ve değişmemiş yanıt kabul edilmez', () async {
    final client = MockClient((_) async => http.Response(jsonEncode({
      'responseStatus':200, 'responseData':{'translatedText':'word'},
    }), 200));
    await expectLater(TranslationService.suggest(' ', client: client), throwsFormatException);
    await expectLater(TranslationService.suggest('word', client: client), throwsFormatException);
  });
}
