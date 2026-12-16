import '../models/word.dart';

class Practice {
  static final last = <int, DateTime>{};
  static void visit(int id, int milliseconds) {
    final time = DateTime.fromMillisecondsSinceEpoch(milliseconds);
    if (last[id] == null || time.isAfter(last[id]!)) last[id] = time;
  }

  static String? blank(String sentence, String english) {
    final word = english.trim();
    if (word.isEmpty || sentence.trim().isEmpty) return null;
    final pattern = RegExp(r'(?<![a-zA-Z0-9_])' + RegExp.escape(word) +
      r'(?![a-zA-Z0-9_])', caseSensitive: false);
    if (!pattern.hasMatch(sentence)) return null;
    final text = sentence.replaceAll(pattern,'_____').trim();
    return text.replaceAll('_____','').contains(RegExp('[a-zA-Z]')) ? text : null;
  }

  static int risk(Word w, int score, {DateTime? now}) {
    final seen = last[w.id];
    if (seen == null) return -1;
    final days = (now ?? DateTime.now()).difference(seen).inDays;
    final wait = days >= 7 ? 3 : days >= 3 ? 2 : days >= 1 ? 1 : 0;
    final difficulty = score < 40 ? 2 : score < 70 ? 1 : 0;
    final due = w.nextReview;
    final points = wait + difficulty + (due != null && !due.isAfter(now ?? DateTime.now()) ? 2 : 0);
    return points >= 4 ? 2 : points >= 2 ? 1 : 0;
  }

  static (List<int>,List<int>) week(Iterable<Map<String,dynamic>> rows, DateTime now) {
    DateTime date(DateTime d) => DateTime.utc(d.year,d.month,d.day);
    final totals = List<int>.filled(7,0);
    final hits = List<int>.filled(7,0);
    for (final row in rows) {
      final time = DateTime.fromMillisecondsSinceEpoch(row['time'] as int);
      final age = date(now).difference(date(time)).inDays;
      if (age < 0 || age > 6) continue;
      totals[6-age]++;
      if (row['correct'] == true) hits[6-age]++;
    }
    return (totals,hits);
  }
}
