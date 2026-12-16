import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/models/word.dart';
import 'package:vocabmind/services/daily_exam.dart';
import 'package:vocabmind/services/spiral_plan.dart';

void main(){
  final bank=List.generate(20,(i)=>Word(id:i+1,english:'word$i',turkish:'kelime$i',
    level:'A1',type:'',example:'',exampleTranslation:''));
  test('Yalnızca planın 15 kelimesi, tekrarsız',(){
    final ids=List.generate(15,(i)=>i+1);
    final q=DailyExam.questions(bank,[...ids,1]);
    expect(q.map((w)=>w.id),unorderedEquals(ids));
  });
  test('Önce bugünkü kelimelerden üç farklı yanlış şık',(){
    final group=bank.take(4).toList();
    expect(DailyExam.distractors(group.first,group,bank),
      unorderedEquals(['kelime1','kelime2','kelime3']));
  });
  test('Tek soru için defterden üç farklı seçenek',(){
    final other=DailyExam.distractors(bank.first,[bank.first],bank);
    expect(other.toSet().length,3);
    expect(other.contains('kelime0'),isFalse);
  });
  test('Tamamlanan kelime sınavda kalır, sınav sarmalı ilerletmez',(){
    final now=DateTime(2026,12,14);
    final plan=SpiralPlan.build([1,2,3],[
      {'time':now.millisecondsSinceEpoch,'wordId':1,'spiral':true},
      {'time':now.millisecondsSinceEpoch,'wordId':2,'dailyExam':true},
    ],now,goal:6);
    expect(plan.remaining,[2]);
    expect(DailyExam.questions(bank,plan.ids).length,2);
  });
}
