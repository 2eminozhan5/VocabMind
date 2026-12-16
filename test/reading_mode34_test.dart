import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/models/word.dart';
import 'package:vocabmind/services/quiz_round.dart';

void main() {
  test('Okuma modu cümleyi sorar ve Türkçe çeviriyi kabul eder', () {
    final word = Word(id: 1, english: 'water', turkish: 'su',
      level: 'A1', type: 'noun', example: 'I drink water.',
      exampleTranslation: 'Su içerim.');
    final other = Word(id: 2, english: 'bread', turkish: 'ekmek',
      level: 'A1', type: 'noun', example: 'I eat bread.',
      exampleTranslation: 'Ekmek yerim.');
    const mode = QuizRound.readingMode;
    expect(mode, 5);
    expect(QuizRound.prompt(word, mode), 'I drink water.');
    expect(QuizRound.answer(word, mode), 'Su içerim.');
    final valid = QuizRound.validAnswers(word, mode, [word, other]);
    expect(valid.containsKey(QuizRound.normalize('Su içerim.')), isTrue);
    expect(valid.containsKey(QuizRound.normalize('Ekmek yerim.')), isFalse);
  });
}
