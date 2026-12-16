import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:vocabmind/models/word.dart';
import 'package:vocabmind/services/review.dart';
import 'package:vocabmind/services/accounts.dart';
import 'package:vocabmind/services/course.dart';
import 'package:vocabmind/services/profile.dart';
import 'package:vocabmind/screens/home_screen.dart';
import 'guest_test.dart' show MemoryPrefs;

class ReviewPrefs extends MemoryPrefs {
  final lists=<String,List<String>>{};
  @override
  Future<List<String>?> getStringList(String key)async=>lists[key];
  @override
  Future<void> setStringList(String key,List<String> value)async{lists[key]=List.of(value);}
  @override
  Future<void> remove(String key)async{await super.remove(key);lists.remove(key);}
}
Word item(int id)=>Word(id:id,english:'book',turkish:'kitap',level:'A1',type:'noun',example:'Read a book.',exampleTranslation:'Bir kitap oku.');
void main(){
 final now=DateTime(2026,12,14,12);
 test('Aynı gün sınırsız doğru, yalnızca bir tekrar kademesi',(){
   final m=ReviewMemory();
   for(var i=0;i<20;i++){m.apply(ReviewEvent(1,2,now.add(Duration(minutes:i)),1));}
   expect(m.correct,20);expect(m.stage,1);expect(m.score,10);
   expect(m.due,now.add(const Duration(days:1)));
 });
 test('Zamanı geldikçe 1,3,7,14,30,60,90 gün',(){
   final m=ReviewMemory();var time=now;
   for(final days in [1,3,7,14,30,60,90]){
     m.apply(ReviewEvent(1,2,time,1));
     expect(m.due,time.add(Duration(days:days)));time=m.due!;
   }
   expect(m.stage,7);expect(m.correct,7);
 });
 test('Erken tekrar aralığı şişirmez; yanlış geçmişi silmez',(){
   final m=ReviewMemory();m.apply(ReviewEvent(1,2,now,1));
   m.apply(ReviewEvent(1,2,now.add(const Duration(hours:12)),1));
   expect(m.stage,1);
   final next=m.due!;m.apply(ReviewEvent(1,2,next,1));expect(m.stage,2);
   final wrong=next.add(const Duration(minutes:1));m.apply(ReviewEvent(1,4,wrong,0));
   expect(m.correct,3);expect(m.wrong,1);expect(m.stage,1);
   expect(m.due,wrong.add(const Duration(minutes:10)));
   expect(m.recommendedMode(item(1)),4);
 });
 test('Tanıtım ve kararsız kart yanlış ya da doğru sayılmaz',(){
   final m=ReviewMemory();m.apply(ReviewEvent(1,-2,now,null));
   m.apply(ReviewEvent(1,-1,now,0.5));
   expect(m.encounters,2);expect(m.correct,0);expect(m.wrong,0);expect(m.score,0);
   expect(m.due,now.add(const Duration(hours:1)));
 });
 test('Yazma puanı çoktan seçmeli ve öz değerlendirmeden yüksek',(){
   int score(int mode){final m=ReviewMemory();m.apply(ReviewEvent(1,mode,now,1));return m.score;}
   expect(score(2),10);expect(score(0),5);expect(score(-1),2);
 });
 test('Birikimli kayıtlar, hesap izolasyonu, eski kartların sayımı',()async{
   final prefs=ReviewPrefs();Accounts.prefs=prefs;Accounts.enterGuest();
   final w=item(1)..correctCount=3;final unseen=item(2);
   final key=Accounts.scoped('vocabmind.quiz.v1');
   await prefs.setStringList(key,[for(int i=0;i<12;i++)jsonEncode({'wordId':1,'mode':2,'correct':true,'time':now.add(Duration(minutes:i)).millisecondsSinceEpoch})]);
   await prefs.setStringList(Accounts.scoped('vocabmind.cards.v1'),[jsonEncode({'wordId':1,'rating':2,'time':now.millisecondsSinceEpoch})]);
   await Review.load([w,unseen]);
   expect(Review.tracked([w,unseen]),[w]);expect(Review.of(w)!.correct,15);
   expect(Review.of(w)!.skills[-1]!.correct,3);
   expect(Review.select([w,unseen],now.add(const Duration(hours:1))),isEmpty);
   expect(Review.select([w,unseen],now.add(const Duration(days:2))),[w]);
   Accounts.current={'id':'other'};
   expect(Review.of(w),isNull);
   await Review.load([item(1),unseen]);expect(Review.tracked([unseen]),isEmpty);
 });
 testWidgets('Akıllı merkez yalnızca ana sayfada; Öğren iki bölüm',(tester)async{
   Accounts.prefs=ReviewPrefs();Accounts.enterGuest();Course.data={};
   const profile=Profile('A1','Genel gelişim','Karışık');
   tester.view.physicalSize=const Size(1000,2400);tester.view.devicePixelRatio=1;
   addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
   Widget screen(int index)=>MaterialApp(home:Scaffold(body:HomeScreen(key:ValueKey(index),profile:profile,name:'Test',goal:10,index:index,change:(_){},save:(_,__)async=>true)));
   await tester.pumpWidget(screen(0));await tester.pumpAndSettle();
   expect(find.text('Akıllı Tekrar Merkezi'),findsOneWidget);
   await tester.pumpWidget(screen(1));await tester.pumpAndSettle();
   expect(find.text('Akıllı Tekrar Merkezi'),findsNothing);
   expect(find.text('Öğrenme yolun'),findsOneWidget);expect(find.text('Beceri geliştirme'),findsOneWidget);
 });
}
