import 'package:vocabmind/services/practice.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/models/word.dart';
import 'package:vocabmind/services/smart_study.dart';

Word item(int id) => Word(id: id, english: 'word$id', turkish: 'kelime$id',
    level: 'A1', type: '', example: '', exampleTranslation: '');

void main() {
  test('İlk iki doğru cevapla öğrenilmiş sayılmaz', () {
    final w = item(301);
    for (final expected in [60,85,100]) {
      SmartStudy.record(w.id,true);
      expect(SmartStudy.score(w),expected);
    }
  });
  test('Dört zayıf, üç tekrar, iki yeni ve bir öğrenilmiş', () {
    final words = List.generate(16,item);
    for (final w in words.take(5)) {
      SmartStudy.record(w.id,false);
    }
    for (final w in words.skip(5).take(4)) {
      w.nextReview = DateTime.now().subtract(const Duration(days: 1));
      SmartStudy.record(w.id,true);
    }
    for (final w in words.skip(9).take(3)) {
      for (var i=0;i<3;i++) {
        SmartStudy.record(w.id,true);
      }
    }
    final test = SmartStudy.choose(words,onlyWeak:false);
    expect(test.map((w)=>w.id).toSet().length,10);
    expect(test.where(SmartStudy.weak).length,4);
    expect(test.where((w)=>w.id>=5 && w.id<9).length,3);
    expect(test.where((w)=>w.id>=12).length,2);
    expect(test.where((w)=>SmartStudy.score(w)>=90).length,1);
    final weak = SmartStudy.choose(words,onlyWeak:true);
    expect(weak.length,5);
    expect(weak.every(SmartStudy.weak),isTrue);
  });
  test('Seviye önerisi için yeterli ve çeşitli yanıt gerekir', () {
    final words = List.generate(10,(i)=>item(400+i))..add(item(420)..level='A2');
    for (var i=0;i<19;i++) {
      SmartStudy.record(400+i%10,true);
    }
    expect(SmartStudy.advice(words),isNot(contains('A2')));
    SmartStudy.record(409,true);
    expect(SmartStudy.advice(words),contains('A2'));
  });
  test('Boşluk yalnızca tam kelimeyi gizler', () {
    expect(Practice.blank('Book a book.', 'book'), '_____ a _____.');
    expect(Practice.blank('A notebook.', 'book'), isNull);
    expect(Practice.blank('', 'book'), isNull);
  });
  test('Geçmiş yoksa risk gösterilmez, süre artınca risk artar', () {
    final w = item(808);
    final now = DateTime(2026,12,14,12);
    expect(Practice.risk(w,50,now: now),-1);
    Practice.visit(w.id,now.millisecondsSinceEpoch);
    expect(Practice.risk(w,50,now: now),0);
    expect(Practice.risk(w,50,now: now.add(const Duration(days: 7))),2);
  });

  test('Haftalık grafik yedi gün öncesini hariç tutar', () {
    final now = DateTime(2026,12,14,12);
    final (counts,hits) = Practice.week([
      for (final age in [0,0,6,7])
        {'time':now.subtract(Duration(days:age)).millisecondsSinceEpoch,'correct':age == 0}
    ],now);
    expect(counts,[1,0,0,0,0,0,2]);
    expect(hits,[0,0,0,0,0,0,2]);
  });
}
