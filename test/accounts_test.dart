import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/services/accounts.dart';
import 'package:vocabmind/services/word_store.dart';
import 'package:vocabmind/data/word_data.dart';

void main() {
  tearDown(() { Accounts.current = null; });
  test('İlk hesap eski veri yollarını korur', () {
    Accounts.current = {'id':'first'};
    expect(Accounts.scoped('vocabmind.db'),'vocabmind.db');
    expect(WordStore.key,'vocabmind.words.v1');
    expect(Accounts.scoped('vocabmind.quiz.v1'),'vocabmind.quiz.v1');
  });
  test('İki hesap aynı defteri veya geçmişi kullanmaz', () {
    for(final key in ['vocabmind.db','vocabmind.words.v1','vocabmind.quiz.v1','vocabmind.cards.v1','vocabmind.settings.v1']) {
      Accounts.current = {'id':'a'};
      final first = Accounts.scoped(key);
      Accounts.current = {'id':'b'};
      expect(Accounts.scoped(key),isNot(first));
    }
  });
  test('Yeni hesap başlangıç kelimelerinin bağımsız kopyasını alır', () async {
    await WordStore.reset();
    final before = wordBank.first.isFavorite;
    wordBank.first.toggleFavorite();
    await WordStore.reset();
    expect(wordBank.first.isFavorite,before);
  });
  test('Şifre özeti karşılaştırması farklı değerleri reddeder', () {
    expect(Accounts.same('abc','abc'),isTrue);
    expect(Accounts.same('abc','abd'),isFalse);
    expect(Accounts.same('abc','abcd'),isFalse);
  });
}
