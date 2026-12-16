import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/services/course.dart';
import 'package:vocabmind/services/profile.dart';
import 'package:vocabmind/services/accounts.dart';
import 'package:vocabmind/data/word_data.dart';
import 'guest_test.dart' show MemoryPrefs;

class _Store extends MemoryPrefs {
 final history=<String,List<String>>{};
 @override
 Future<List<String>?> getStringList(String key)async=>history[key];
 @override
 Future<void> setStringList(String key,List<String> value)async{history[key]=List.of(value);}
}
void main(){
 const p=Profile('A2','İş hayatı','Karışık');
 setUp(()async{
   Accounts.prefs=_Store();
   Accounts.enterGuest();
   Course.data={};
   await Course.plan(p,15);
 });
 test('Ders kaldığı yerden devam eder ve çalışma ayrı başlar',()async{
   expect(Course.stage,'teach');
   final first=Course.unseen.first;
   await Course.put({'intro':[first.id]});
   Course.data={};
   await Course.reloadToday();
   expect(Course.unseen.length,4);
   await Course.put({'intro':Course.ids('new')});
   expect(Course.stage,'daily');
   expect(Course.remaining.length,5);
 });
 test('4 doğru ve 1 yanlış, 5 çalışma · kapanış ve sayaç onarımı',()async{
   final batch=Course.words(Course.ids('plan'));
   await Course.put({'intro':Course.ids('new')});
   for(int i=0;i<5;i++){
     await Course.answer(batch[i],i==4?0.0:1.0,0,'cevap','daily');
   }
   expect(Course.ids('done').length,5);
   expect(Course.stage,'daily');
   await Course.put({'retry':[],'retryResolved':Course.ids('done')});
   await Course.reloadToday();
   expect(Course.stage,'exam');
   await Course.put({'done':[],'days':[],'dailyLog':{}});
   Course.data={};
   await Course.reloadToday();
   await Course.plan(p,15);
   expect(Course.ids('done').length,5);
   expect(Course.streak,1);
   expect(Course.stage,'exam');
   for(final w in batch){await Course.answer(w,1.0,0,w.turkish,'exam');}
   await Course.reloadToday();
   expect(Course.stage,'complete');
 });
 test('Serbest pratik günlük planı tamamlamaz',()async{
   await Course.answer(Course.unseen.first,1.0,0,'örnek','extra');
   await Course.reloadToday();
   expect(Course.ids('done'),isEmpty);
 });
 test('540 farklı örnek ve çeviri',(){
   expect(wordBank.map((w)=>w.example).toSet().length,540);
   expect(wordBank.map((w)=>w.exampleTranslation).toSet().length,540);
   for(final w in wordBank){
     expect(w.example.toLowerCase(),contains(w.english.toLowerCase()));
     expect(w.type,isNotEmpty);
   }
 });
}
