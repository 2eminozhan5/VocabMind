import '../models/word.dart';
import 'practice.dart';

class QuizRound {
  static const listeningMode = 4;
  static const readingMode = 5;

  static String normalize(String value) =>
      value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static String prompt(Word word, int mode) => switch (mode) {
    0 => word.english,
    3 => "${Practice.blank(word.example, word.english) ?? ''}\n(${word.turkish})",
    listeningMode => 'Dinleme sorusu',
    readingMode => word.example,
    _ => word.turkish,
  };

  static String answer(Word word, int mode) =>
      mode == readingMode ? word.exampleTranslation : mode == 0 ? word.turkish : word.english;

  // The listening prompt is hidden in the UI, but each spelling is its own question.
  static String questionKey(Word word, int mode) => normalize(
      mode == listeningMode ? word.english : prompt(word, mode));

  static Map<String, String> validAnswers(Word word, int mode, Iterable<Word> pool) {
    if (mode == listeningMode) {
      return {normalize(word.english): word.english};
    }
    return {
      for (final item in [word,...pool])
        if (questionKey(item, mode) == questionKey(word, mode))
          normalize(answer(item, mode)): answer(item, mode),
    };
  }

  static List<Word> retryQuestions(
      Iterable<Word> questions, Iterable<Map<String, dynamic>> results) {
    final wrongIds = {
      for (final row in results)
        if (row['correct'] == false) row['wordId'],
    };
    return [for (final word in questions) if (wrongIds.contains(word.id)) word];
  }
}
