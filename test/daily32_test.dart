import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/services/course.dart';
import 'package:vocabmind/services/profile.dart';
import 'package:vocabmind/services/accounts.dart';
import 'guest_test.dart' show MemoryPrefs;

class _HistoryPrefs extends MemoryPrefs {
 final history=<String,List<String>>{};
 @override
 Future<List<String>?> getStringList(String key)async=>history[key];
 @override
 Future<void> setStringList(String key,List<String> value)async{history[key]=List.of(value);}
}
void main(){
 const profile=Profile('A2','İş hayatı','Karışık');
 setUp(()async{
   Accounts.prefs=_HistoryPrefs();
   Accounts.enterGuest();
   Course.data={};
   await Course.plan(profile,15);
   await Course.put({'intro':Course.ids('new')});
 });
 test('Ani kapanış: geçmişteki yanlış günlük yanıt tekrar sırasına geri gelir',()async{
   final w=Course.remaining.first;
   final key=Accounts.scoped('vocabmind.quiz.v1');
   await Accounts.prefs.setStringList(key,[jsonEncode({'kind':'daily','wordId':w.id,'time':DateTime.now().millisecondsSinceEpoch,'given':'—','credit':0,'correct':false})]);
   await Course.reloadToday();
   expect(Course.ids('done'),contains(w.id));
   expect(Course.ids('retry'),contains(w.id));
   await Course.put({'retry':<int>[],'retryResolved':[w.id]});
   await Course.reloadToday();
   expect(Course.ids('retry'),isEmpty);
 });
 test('Sınavın kısmi ve son cevapları geçmişten geri yüklenir',()async{
   final batch=Course.words(Course.ids('plan'));
   for(final w in batch){await Course.answer(w,1.0,0,w.turkish,'daily');}
   expect(Course.stage,'exam');
   await Course.answer(batch.first,1.0,0,batch.first.turkish,'exam');
   await Course.put({'examLog':{}});
   await Course.reloadToday();
   expect(Course.examCount,1);
   expect(Course.stage,'exam');
   for(final w in batch.skip(1)){await Course.answer(w,1.0,0,w.turkish,'exam');}
   await Course.put({'examLog':{},'exam':false});
   await Course.reloadToday();
   expect(Course.examCount,batch.length);
   expect(Course.stage,'complete');
 });
}
