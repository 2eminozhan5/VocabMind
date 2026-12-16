import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/models/word.dart';
import 'package:vocabmind/services/daily_plan.dart';
import 'package:vocabmind/services/practice.dart';
import 'package:vocabmind/services/smart_study.dart';

Word item(int id, {String level = 'A1'}) => Word(id: id, english: 'word$id',
  turkish: 'kelime$id', level: level, type: '', example: '', exampleTranslation: '');

void main() {
  final now = DateTime(2026, 12, 14, 12);
  test('Plan tekrar, zayıf, yeni ve pekiştirmeyi sıralar; çakışanları tek sayar', () {
    final due = item(9001)..nextReview = now.subtract(const Duration(hours: 1));
    final weak = item(9002)..wrongCount = 1;
    final fresh = item(9003);
    final reinforce = item(9004)..correctCount = 3;
    final today = item(9005);
    Practice.visit(today.id, now.millisecondsSinceEpoch);
    final plan = DailyPlan.build([fresh, weak, due, reinforce, today, due], goal: 10, studied: 0, now: now);
    expect(plan.map((e) => e.word.id).toList(), [9001, 9002, 9003, 9004]);
    expect(plan.map((e) => e.kind).toList(), PlanKind.values);
  });
  test('Kalan hedefe uyar; her tur en fazla 10 kart ve hedef sonrası ek tur', () {
    final words = List.generate(15, (i) => item(9100 + i));
    expect(DailyPlan.build(words, goal: 20, studied: 18, now: now).length, 2);
    expect(DailyPlan.build(words, goal: 20, studied: 0, now: now).length, 10);
    expect(DailyPlan.build(words, goal: 20, studied: 20, now: now).length, 10);
    expect(DailyPlan.build([], goal: 20, studied: 0, now: now), isEmpty);
  });
  test('Yeni kelimelerde temel seviye önce gelir', () {
    final words = [item(9200, level: 'B2'), item(9201), item(9202, level: 'A2')];
    expect(DailyPlan.build(words, goal: 2, studied: 0, now: now).map((e) => e.word.id).toList(), [9201, 9202]);
  });
  test('Seviye ilerlemesi yalnızca ilgili seviyeyi ölçer ve boş seviyeyi işler', () {
    final learned = item(9300)..correctCount = 3;
    final studying = item(9301);
    SmartStudy.record(studying.id, true);
    final visited = item(9302);
    Practice.visit(visited.id, now.millisecondsSinceEpoch);
    final words = [learned, studying, visited, item(9303), item(9304, level: 'A2')];
    final progress = LevelProgress.calculate(words, 'A1');
    expect([progress.total, progress.learned, progress.studying, progress.untouched], [4, 1, 2, 1]);
    expect(progress.ratio, 0.25);
    expect(LevelProgress.calculate(words, 'B2').ratio, 0.0);
  });
}
