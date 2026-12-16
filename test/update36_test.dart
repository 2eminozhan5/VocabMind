import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/data/word_data.dart';
import 'package:vocabmind/data/word_details.dart';
import 'package:vocabmind/services/course.dart';
import 'package:vocabmind/services/profile.dart';
import 'package:vocabmind/services/accounts.dart';
import 'package:vocabmind/services/review.dart';
import 'review34_test.dart' show ReviewPrefs;

void main(){
 test('540 kayıt ayrıntı sözlüğünde bulunur, örnekler korunur',(){
   expect(wordBank.length,540);
   expect({...details35.keys,...details36.keys}.length,540);
   for(final w in wordBank){
     expect(details35.containsKey(w.english)||details36.containsKey(w.english),isTrue,reason:w.english);
     expect(examplesFor(w),isNotEmpty,reason:w.english);
   }
   final book=wordBank.firstWhere((w)=>w.english=='book');
   expect(detailFor(book).family,isNotEmpty);
   expect(detailFor(book).usage,isNotEmpty);
   expect(detailFor(book).antonyms,isEmpty);
 });
 test('Özel hedef kaydedilir ve geri okunur',(){
   const p=Profile('A1','Genel gelişim','Karışık',newWords:7,repeatWords:2);
   final restored=Profile.read(jsonDecode(jsonEncode(p.toJson())))!;
   expect(restored.newWords,7);expect(restored.repeatWords,2);
   expect(restored.withLevel('A2').repeatWords,2);
 });
 test('Yeni ve tekrar kotaları bağımsızdır; boş tekrar yeri zorla dolmaz',()async{
   Accounts.prefs=ReviewPrefs();Accounts.enterGuest();Course.data={};
   const p=Profile('A1','Genel gelişim','Karışık',newWords:5,repeatWords:5);
   await Review.load(wordBank);
   await Course.plan(p,10);
   expect(Course.ids('new').length,5);
   expect(Course.ids('plan').length,5);
 });
 test('Önceki karttan geçiş ikinci bir tanıtım kaydı oluşturmaz',()async{
   Accounts.prefs=ReviewPrefs();Accounts.enterGuest();Course.data={};
   const p=Profile('A1','Genel gelişim','Karışık',newWords:3,repeatWords:3);
   await Review.load(wordBank);
   await Course.plan(p,6);
   final ids=Course.ids('new');
   await Course.recordIntro(ids.first);await Course.recordIntro(ids.first);
   for(final id in ids.skip(1)){await Course.recordIntro(id);}
   await Course.reloadToday();
   expect(Course.stage,'daily');
   final raw=await Accounts.prefs.getString(Review.exposureKey);
   expect((jsonDecode(raw!) as List).length,3);
 });
}
