import '../models/word.dart';
import 'practice.dart';
import 'smart_study.dart';

enum PlanKind { review, weak, fresh, reinforce }

class PlanEntry {
  final Word word;
  final PlanKind kind;
  const PlanEntry(this.word, this.kind);
}

class DailyPlan {
  // Her tur en fazla 10 kart; günlük hedef daha büyükse yeni tur oluşturulur.
  static List<PlanEntry> build(Iterable<Word> words, {
    required int goal, required int studied, DateTime? now,
  }) {
    final time = now ?? DateTime.now();
    final remaining = goal - studied;
    final limit = (remaining > 0 ? remaining : 10).clamp(0, 10).toInt();
    final unique = <int, PlanEntry>{};
    for (final w in words) {
      final seen = Practice.last[w.id];
      final today = seen != null && seen.year == time.year &&
          seen.month == time.month && seen.day == time.day;
      if (today || unique.containsKey(w.id)) continue;
      final due = w.nextReview != null && !w.nextReview!.isAfter(time);
      final risk = Practice.risk(w, SmartStudy.score(w), now: time);
      final kind = due || risk == 2 ? PlanKind.review
          : SmartStudy.weak(w) ? PlanKind.weak
          : seen == null && SmartStudy.attempts(w) == 0 && w.nextReview == null
              ? PlanKind.fresh : PlanKind.reinforce;
      unique[w.id] = PlanEntry(w, kind);
    }
    final entries = unique.values.toList()..sort((a, b) {
      final category = a.kind.index.compareTo(b.kind.index);
      if (category != 0) return category;
      if (a.kind == PlanKind.fresh) {
        const levels = ['A1', 'A2', 'B1', 'B2'];
        int rank(String level) => levels.contains(level) ? levels.indexOf(level) : levels.length;
        final order = rank(a.word.level).compareTo(rank(b.word.level));
        if (order != 0) return order;
      } else {
        final risk = Practice.risk(b.word, SmartStudy.score(b.word), now: time)
            .compareTo(Practice.risk(a.word, SmartStudy.score(a.word), now: time));
        if (risk != 0) return risk;
        final score = SmartStudy.score(a.word).compareTo(SmartStudy.score(b.word));
        if (score != 0) return score;
      }
      return a.word.id.compareTo(b.word.id);
    });
    return entries.take(limit).toList();
  }
}

class LevelProgress {
  final int total, learned, studying;
  const LevelProgress(this.total, this.learned, this.studying);
  int get untouched => total - learned - studying;
  double get ratio => total == 0 ? 0.0 : learned / total;
  static LevelProgress calculate(Iterable<Word> words, String level) {
    final group = words.where((w) => w.level == level).toList();
    final learned = group.where((w) => SmartStudy.score(w) >= 90).length;
    final studying = group.where((w) => SmartStudy.score(w) < 90 &&
        (SmartStudy.attempts(w) > 0 || Practice.last.containsKey(w.id) || w.nextReview != null)).length;
    return LevelProgress(group.length, learned, studying);
  }
}
