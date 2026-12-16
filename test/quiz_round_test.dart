import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/models/word.dart';
import 'package:vocabmind/services/quiz_round.dart';

Word word(int id, String english, String turkish) => Word(
  id: id, english: english, turkish: turkish, level: 'A1', type: '',
  example: 'I need $english.', exampleTranslation: '',
);

void main() {
  final water = word(1, 'water', 'su');
  final bread = word(2, 'bread', 'ekmek');
  final breadDuplicate = word(3, ' BREAD ', 'ekmek');
  const listening = QuizRound.listeningMode;

  test('Dinleme sorusu kelimeyi ekranda açığa çıkarmaz', () {
    expect(QuizRound.prompt(water, listening), 'Dinleme sorusu');
    expect(QuizRound.answer(water, listening), 'water');
    expect(QuizRound.questionKey(water, listening), isNot(QuizRound.questionKey(bread, listening)));
    expect(QuizRound.questionKey(bread, listening), QuizRound.questionKey(breadDuplicate, listening));
  });
  test('Dinleme yanıtında büyük harf ve dış boşluk kabul edilir', () {
    final valid = QuizRound.validAnswers(water, listening, [water, bread]);
    expect(valid.containsKey(QuizRound.normalize(' WATER ')), isTrue);
    expect(valid.containsKey('bread'), isFalse);
    expect(valid.containsKey('su'), isFalse);
  });
  test('Yanlışları tekrar çöz yalnızca yanlış yapılan soruları getirir', () {
    final retry = QuizRound.retryQuestions([water, bread, breadDuplicate], [
      {'wordId': 1, 'correct': true}, {'wordId': 2, 'correct': false},
      {'wordId': 3, 'correct': false},
    ]);
    expect(retry.map((w) => w.id), [2, 3]);
    expect(QuizRound.retryQuestions(retry, [
      {'wordId': 2, 'correct': true}, {'wordId': 3, 'correct': false},
    ]).map((w) => w.id), [3]);
  });
  test('Tam doğru turda tekrar sorusu oluşmaz', () {
    expect(QuizRound.retryQuestions([water], [{'wordId': 1, 'correct': true}]), isEmpty);
  });
  test('Önceki modlarda alternatif doğru anlamlar korunur', () {
    final alternate = word(4, 'water', 'sulamak');
    expect(QuizRound.validAnswers(water, 0, [water, alternate, bread]).keys,
      unorderedEquals(['su', 'sulamak']));
    expect(QuizRound.prompt(water, 3), 'I need _____.\n(su)');
    expect(QuizRound.prompt(water, 2), 'su');
  });
}
