import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/services/accounts.dart';
import 'package:vocabmind/services/course.dart';
import 'package:vocabmind/services/profile.dart';
import 'package:vocabmind/screens/home_screen.dart';
import 'guest_test.dart' show MemoryPrefs;

class _Prefs extends MemoryPrefs {
 final history=<String,List<String>>{};
 @override
 Future<List<String>?> getStringList(String key)async=>history[key];
 @override
 Future<void> setStringList(String key,List<String> value)async{history[key]=List.of(value);}
}
void main(){
 const p=Profile('A1','Genel gelişim','Karışık');
 setUp(()async{
   Accounts.prefs=_Prefs(); Accounts.enterGuest(); Course.data={};
   await Course.plan(p,10);
 });
 test('Öğret kaydı eski kurs kaydından geri yüklenir',()async{
   final ids=Course.ids('new');
   for(final id in ids){await Course.recordIntro(id);}
   expect(Course.stage,'daily');
   await Course.put({'intro':<int>[]});
   Course.data={};
   await Course.reloadToday();
   expect(Course.ids('intro').toSet(),ids.toSet());
   expect(Course.stage,'daily');
 });
 test('Ders kaydı diğer güne taşınmaz',()async{
   await Course.recordIntro(Course.ids('new').first);
   await Course.put({'day':'2000-01-01','intro':<int>[]});
   await Course.plan(p,10);
   // Önceki ders kaydı gerçek bugüne ait; farklı günün kaydını simüle et.
   await Accounts.prefs.setString(Course.introKey,'{"day":"2000-01-01","level":"A1","ids":[${Course.ids('new').first}]}');
   await Course.put({'intro':<int>[]});
   await Course.reloadToday();
   expect(Course.ids('intro'),isEmpty);
 });
 testWidgets('Günün dersini bitirince ana sayfa Pekiştir aşamasına geçer',(tester)async{
   tester.view.physicalSize=const Size(900,1600);
   tester.view.devicePixelRatio=1;
   addTearDown(tester.view.resetPhysicalSize);
   addTearDown(tester.view.resetDevicePixelRatio);
   await tester.pumpWidget(MaterialApp(home:Scaffold(body:HomeScreen(profile:p,name:'Misafir',goal:10,index:0,change:(_){},save:(_,__)async=>true))));
   await tester.pumpAndSettle();
   Future<void> tap(String text)async{
     final button=find.text(text);
     await tester.ensureVisible(button);
     await tester.tap(button);
     await tester.pumpAndSettle();
   }
   await tap('Günün dersine başla');
   await tap('Sonraki kelime');
   await tap('Önceki');
   expect(find.text('Kelime · 1 / 3'),findsOneWidget);
   await tap('Sonraki kelime');
   await tap('Sonraki kelime');
   expect(find.text('Kelime · 3 / 3'),findsOneWidget);
   expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator).last).value,1);
   await tap('Dersi bitir');
   expect(find.text('Günlük çalışma'),findsOneWidget);
   expect(Course.ids('intro').toSet(),Course.ids('new').toSet());
   expect(Course.ids('done'),isEmpty);
   expect(Course.stage,'daily');
   final planned=Course.ids('new').toSet();
   await tester.pageBack();
   await tester.pumpAndSettle();
   expect(find.text('Günlük çalışma'),findsNothing,reason:'Geri düğmesi çalışma ekranını kapatmalı.');
   expect(find.text('Bugünkü planın'),findsOneWidget,reason:'Ana sayfa görünür olmalı.');
   expect(Course.ids('new').toSet(),planned,reason:'Aynı günlük plan korunmalı.');
   expect(Course.ids('intro').toSet(),planned,reason:'Ders ilerlemesi korunmalı.');
   expect(Course.stage,'daily');
   final teachRow=find.byKey(const ValueKey('daily-stage-1. Öğret'));
   expect(teachRow,findsOneWidget);
   expect(find.descendant(of:teachRow,matching:find.text('3 / 3 kelime')),findsOneWidget);
   expect(find.text('Çalışmaya başla'),findsOneWidget);
   await tap('Çalışmaya başla');
   expect(find.text('Günlük çalışma'),findsOneWidget,reason:'Pekiştir kaldığı yerden açılmalı.');
 });
}
