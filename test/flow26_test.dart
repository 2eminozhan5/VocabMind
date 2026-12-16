import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/main.dart' show MyApp;
import 'package:vocabmind/screens/setup_screen.dart';
void main(){
 testWidgets('Seviyeyi bilen üç adımda planı bitirir',(tester)async{
 expect(const MyApp(),isA<Widget>());
 tester.view.physicalSize=const Size(1200,2400);tester.view.devicePixelRatio=1;addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
 String saved='';
 await tester.pumpWidget(MaterialApp(home:SetupScreen(initial:null,goal:10,save:(p,n)async{saved='${p.level} $n ${p.newWords}/${p.repeatWords}';return true;})));
 Future<void> tap(String s)async{
 final f=find.text(s);
 await tester.ensureVisible(f);
 await tester.tap(f);
 await tester.pumpAndSettle();
 }
 await tap('Günlük konuşma');
 await tap('Devam et');
 await tap('Sıfırdan başlıyorum');
 expect(find.text('Seçilen seviye · A1'),findsOneWidget);
 await tap('A2');
 expect(find.text('Seçilen seviye · A2'),findsOneWidget);
 await tap('Devam et');
 await tap('Hafif · 3 yeni + 3 tekrar');
 final field=find.byType(TextField).first;
 final repeat=find.byType(TextField).last;
 expect(tester.widget<TextField>(field).controller!.text,'3');
 await tester.enterText(field,'35');
 await tester.pumpAndSettle();
 expect(find.textContaining('seni zorlayabilir'),findsOneWidget);
 await tester.enterText(field,'5');
 await tester.enterText(repeat,'5');
 await tester.pumpAndSettle();
 expect(find.text('Dengeli · 5 yeni + 5 tekrar (Önerilen)'),findsOneWidget);
 await tap('Planımı kaydet');
 expect(saved,'A2 10 5/5');
 });
}
