import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/services/course.dart';
import 'package:vocabmind/services/profile.dart';
import 'package:vocabmind/services/context_examples.dart';
import 'package:vocabmind/data/word_data.dart';
import 'package:vocabmind/services/accounts.dart';
import 'package:vocabmind/services/review.dart';
import 'review34_test.dart' show ReviewPrefs;
void main(){
 setUp(() async {
   Accounts.prefs=ReviewPrefs();
   Accounts.enterGuest();
   Course.data={};
   await Review.load(wordBank);
 });
 tearDown(() { Accounts.current=null; });
 for(final level in Profile.levels){
   test('$level · odak, ortak ve dengeli dağılım',(){
     final groups=tracks[Profile.levels.indexOf(level)];
     for(final goal in ['İş hayatı','Günlük konuşma','Akademik eğitim','Genel gelişim']){
       final p=Profile(level,goal,'Karışık');
       final batch=Course.freshWords(p,5);
       expect(batch.map((w)=>w.id).toSet().length,5);
       expect(batch.every((w)=>w.level==level),isTrue);
       final categories=batch.map((w)=>groups.indexOf(unitOf(w.id))).toList();
       if(Course.focus(p)==0){
         expect(categories.toSet(),containsAll([0,2,3,4]));
       }else{
         expect(categories.where((i)=>i==Course.focus(p)).length,3);
         expect(categories.where((i)=>i<=1).length,2);
       }
       expect(Course.order(p).toSet(),groups.toSet());
       expect(Course.freshWords(p,125).map((w)=>w.id).toSet().length,125);
     }
   });
 }
 test('prepare örneği amaca göre değişir',(){
   final w=wordBank.firstWhere((w)=>w.english=='prepare');
   expect(contextExample(w,'İş hayatı').$1,contains('report'));
   expect(contextExample(w,'Akademik eğitim').$1,contains('exam'));
 });
}
