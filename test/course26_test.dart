import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/services/course.dart';
import 'package:vocabmind/services/profile.dart';
import 'package:vocabmind/services/mini.dart';
import 'package:vocabmind/data/word_data.dart';
import 'package:vocabmind/services/accounts.dart';
import 'guest_test.dart' show MemoryPrefs;
void main(){
 setUp((){
 Accounts.prefs=MemoryPrefs();Accounts.enterGuest();Course.data={};
 });
 const p=Profile('A1','Genel gelişim','Karışık');
 test('20 ünite, benzersiz 540 kayıt',(){
 expect(wordBank.length,540);
 expect(wordBank.map((w)=>w.id).toSet().length,540);
 expect(wordBank.map((w)=>w.english.toLowerCase()).toSet().length,540);
 for(final i in activeUnits){
 expect(Course.unit(i).length,27);
 expect(Course.unit(i).every((w)=>w.level==Profile.levels[i~/10]),isTrue);
 }
 });
 test('Tempo ve üç günlük sarmal',()async{
 expect([10,15,20].map(Course.quota),[3,5,8]);
 String date(int n)=>DateTime.parse(Course.day).subtract(Duration(days:n)).toIso8601String().substring(0,10);
 for(int d=0;d<3;d++){
 Course.data={'d0':[],for(int i=1;i<=d*5;i++)'d$i':[date(1)]};
 await Course.plan(p,15);
 expect(Course.ids('plan').toSet().length,(d+1)*5);
 }
 Course.data={'d1':[date(3),date(2),date(1)],'weak1':true};
 expect(Course.due(wordBank.first)!.isAfter(DateTime.parse(Course.day)),isTrue);
 });
 test('Seviye kontrolünde 6 beceri ve 4 zorluk',(){
 expect(Mini.bank.length,6);
 for(final group in Mini.bank){
 expect(group.length,4);
 for(final item in group){expect(item.split('|').length,5);}
 }
 });
 test('Yakın anlam ve yazım puanı',(){
 expect(Course.grade(' BOOK ','book'),1);
 expect(Course.grade('bike','bicycle'),1);
 expect(Course.grade('home','house'),.5);
 expect(Course.grade('frend','friend'),.7);
 expect(Course.grade('cat','car'),0);
 });
 test('Kişisel odak ilk üniteyi değiştirir',(){
 expect(Course.order(p).first,0);
 expect(Course.order(const Profile('A1','Günlük konuşma','Karışık')).first,1);
 });
}
