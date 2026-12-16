import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/data/word_data.dart';
import 'package:vocabmind/data/word_details.dart';
import 'package:vocabmind/services/review.dart';
import 'package:vocabmind/services/accounts.dart';
import 'package:vocabmind/services/quiz_round.dart';
import 'review34_test.dart' show ReviewPrefs;

void main(){
 test('Yeni tanıtım hemen tekrar kuyruğuna girmez',(){
   final now=DateTime(2026,12,14,10);
   final m=ReviewMemory()..apply(ReviewEvent(1,-2,now,null));
   expect(m.isDue(now),isFalse);
   expect(m.isDue(now.add(const Duration(minutes:10))),isTrue);
 });
 test('Akıllı tekrar yalnız çalışılmış, zamanı gelmiş ve plan dışında olan kelimeleri seçer',()async{
   Accounts.prefs=ReviewPrefs();Accounts.enterGuest();
   final now=DateTime(2026,12,14,10);
   final words=wordBank.take(4).toList();
   final key=Accounts.scoped('vocabmind.quiz.v1');
   await Accounts.prefs.setStringList(key,[
     jsonEncode({'wordId':words[0].id,'mode':2,'correct':true,'time':now.subtract(const Duration(days:2)).millisecondsSinceEpoch}),
     jsonEncode({'wordId':words[1].id,'mode':2,'correct':true,'time':now.millisecondsSinceEpoch}),
     jsonEncode({'wordId':words[2].id,'mode':2,'correct':false,'time':now.subtract(const Duration(hours:1)).millisecondsSinceEpoch}),
   ]);
   await Review.load(words);
   expect(Review.scheduled(words,now,reserved:[words[2].id]),[words[0]]);
   expect(Review.scheduled(words,now,reserved:[words[0].id,words[2].id]),isEmpty);
 });
 test('40 yeni kayıt: eski kimlikler korunur ve her seviyeye 10 kelime eklenir',(){
   expect(addedUnits35.length,40);
   expect(wordBank.length,540);
   expect(wordBank.map((w)=>w.id).toSet().length,540);
   for(final level in ['A1','A2','B1','B2']){
     expect(wordBank.where((w)=>w.level==level).length,135);
   }
 });
 test('Farklı cümle ile okuma sorusu doğru çeviriyi kabul eder',(){
   final word=wordBank.firstWhere((w)=>w.english=='book');
   final variants=examplesFor(word);
   expect(variants.length,greaterThan(1));
   final variant=withExample(word,QuizRound.readingMode,1);
   expect(variant.id,word.id);
   expect(variant.example,isNot(word.example));
   expect(QuizRound.validAnswers(variant,QuizRound.readingMode,wordBank).containsKey(QuizRound.normalize(variant.exampleTranslation)),isTrue);
 });
}
