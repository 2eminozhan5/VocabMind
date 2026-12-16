import '../services/context_examples.dart';
import '../data/word_details.dart';
import '../services/daily_exam.dart';
import 'package:flutter/material.dart';
import '../data/word_data.dart';
import '../models/word.dart';
import '../services/course.dart';
import '../services/accounts.dart';
import '../services/word_store.dart';
import '../services/quiz_round.dart';
import '../services/practice.dart';
import '../services/review.dart';
import '../widgets/pronunciation_button.dart';

// Keep both daily stages on a single route. The HomeScreen reloads only
// when the entire route closes, never between teaching and practice.
class DailyLessonFlow extends StatefulWidget {
 final List<Word> newWords, planWords;
 const DailyLessonFlow({super.key,required this.newWords,required this.planWords});
 @override
 State<DailyLessonFlow> createState()=>_DailyLessonFlowState();
}
class _DailyLessonFlowState extends State<DailyLessonFlow> {
 bool practicing=false;
 @override
 Widget build(BuildContext context)=>practicing
   ? Lesson('Günlük çalışma','daily',widget.planWords,key:const ValueKey('daily-practice'))
   : Lesson('Günün dersi','teach',widget.newWords,key:const ValueKey('daily-teach'),
       onTeachingComplete:(){if(mounted)setState(()=>practicing=true);});
}

class Lesson extends StatefulWidget{
 final String kind,title;
 final List<Word> words;
 final int? unit,mode;
 final bool introduce;
 final Map<int,int>? modes;
 final VoidCallback? onTeachingComplete;
 const Lesson(this.title,this.kind,this.words,{super.key,this.unit,this.mode,this.introduce=false,this.modes,this.onTeachingComplete});
 @override
 State<Lesson> createState()=>_Lesson();
}
class _Lesson extends State<Lesson> with WidgetsBindingObserver{
 final input=TextEditingController();
 final queue=<(Word,int,int)>[];
 final results=<(Word,String,double)>[];
 final opened=Course.day;
 final questionTimer=Stopwatch();
 bool busy=false,finished=false;
 String error='';
 double? credit;
 List<String> options=[];
 int step=0;
 bool get exam=>['exam','unit','level'].contains(widget.kind);
 bool get teaching=>widget.kind=='teach'||widget.kind=='teachExtra';
 bool get dailyTeaching=>widget.kind=='teach';
 final visited=<int>{};
 int teachingIndex=0;
 Future<void> nextTeaching() async {
   if(busy||finished||widget.words.isEmpty)return;
   await run(()async{
     if(dailyTeaching&&opened!=Course.day)throw StateError('Gün değişti');
     final w=widget.words[teachingIndex];
     if(!visited.contains(w.id)){
       if(dailyTeaching)await Course.recordIntro(w.id);else await Review.expose(w.id);
       visited.add(w.id);
     }
     if(teachingIndex+1<widget.words.length){teachingIndex++;return;}
     if(dailyTeaching){
       await Course.reloadToday();
       if(Course.unseen.isNotEmpty)throw StateError('Ders henüz tamamlanmadı');
     }
     finished=true;
   });
   if(mounted&&finished&&error.isEmpty){
     final complete=widget.onTeachingComplete;
     if(complete!=null){complete();}
     else{Navigator.pop(context,dailyTeaching?'startDaily':'extraTaught');}
   }
 }

 bool multiple(int mode)=>mode==0||mode==1||mode==QuizRound.readingMode;
 bool get daily=>widget.kind=='daily';

 @override
 void initState(){
 super.initState();
 WidgetsBinding.instance.addObserver(this);
 final list=[...widget.words];
 if(teaching){
   if(dailyTeaching){visited.addAll(Course.ids('intro'));visited.addAll(Course.ids('done'));}
   final first=list.indexWhere((w)=>!visited.contains(w.id));
   teachingIndex=first<0?0:first;
   return;
 }
 if(daily){
   final log=Map<String,dynamic>.from(Course.data['dailyLog']??{});
   for(final w in widget.words){
     if(!Course.ids('done').contains(w.id))continue;
     final entry=log['${w.id}'];
     if(entry!=null)results.add((w,entry[0] as String,(entry[1] as num).toDouble()));
     list.remove(w);step++;
   }
 }
 if(widget.kind=='exam'){
 final log=Map<String,dynamic>.from(Course.data['examLog']??{});
 for(final w in widget.words){
 final entry=log[w.id.toString()];
 if(entry!=null){results.add((w,entry[0] as String,(entry[1] as num).toDouble()));list.remove(w);step++;}
 }
 }
 list.shuffle();
 if(widget.introduce)for(final w in list){queue.add((w,-1,0));}
 for(int i=0;i<list.length;i++){
 final w=list[i];
 var mode=exam?0:widget.modes?[w.id]??widget.mode??(i+DateTime.now().day)%5;
 final variant=withExample(w,mode,Review.of(w)?.encounters??0);
 if(mode==3&&Practice.blank(variant.example,w.english)==null)mode=2;
 queue.add((variant,mode,0));
 }
 if(daily)for(final w in Course.words(Course.ids('retry'))){queue.add((w,1,Course.ids('second').contains(w.id)?2:1));}
 prepare();
 }
 @override
 void didChangeAppLifecycleState(AppLifecycleState state){
   if(state!=AppLifecycleState.resumed){questionTimer.stop();}
   else if(queue.isNotEmpty&&queue.first.$2>=0&&credit==null&&!busy){questionTimer.start();}
 }
 @override
 void dispose(){WidgetsBinding.instance.removeObserver(this);questionTimer.stop();input.dispose();super.dispose();}
 void prepare(){
 questionTimer..stop()..reset();
 if(queue.isNotEmpty&&queue.first.$2>=0)questionTimer.start();
 credit=null;input.clear();options=[];
 if(queue.isEmpty)return;
 final (w,m,_)=queue.first;
 if(!multiple(m))return;
 if(exam){
 options=[w.turkish,...DailyExam.distractors(w,widget.words,wordBank)]..shuffle();return;
 }
 final valid=QuizRound.validAnswers(w,m,wordBank);
 final pool=[...wordBank]..shuffle();
 final choices=<String>{};
 for(final other in pool){
 final option=QuizRound.answer(other,m);
 if(option.trim().isNotEmpty&&!valid.containsKey(QuizRound.normalize(option))&&!choices.any((v)=>QuizRound.normalize(v)==QuizRound.normalize(option)))choices.add(option);
 if(choices.length==3)break;
 }
 options=[QuizRound.answer(w,m),...choices]..shuffle();
 }
 Future<void> run(Future<void> Function() f)async{
 if(busy)return;
 setState((){busy=true;error='';});Accounts.writes++;
 try{await f();}catch(_){error='Kayıt tamamlanamadı. Yeniden dene.';}
 finally{Accounts.writes--;if(mounted)setState(()=>busy=false);}
 }
 Future<void> advance()async{
 final (w,m,r)=queue.first;
 if(opened!=Course.day){if(mounted)Navigator.pop(context);return;}
 if(teaching)await Course.recordIntro(w.id);
 else if(m<0)await Review.expose(w.id);
 if(queue.length==1){
 final pass=results.isNotEmpty&&results.where((x)=>x.$3==1).length/results.length>=.8;
 if(daily||widget.kind=='unit'||widget.kind=='level')await Course.put({
 if(daily)'retry':<int>[],
 if(daily)'retryResolved':{...Course.ids('retryResolved'),...Course.ids('done')}.toList(),
 if(widget.kind=='unit'&&pass)'passed':{...Course.ids('passed'),widget.unit!}.toList(),
 if(widget.kind=='level'&&pass)'level${widget.unit}':true,
 });
 finished=true;
 }
 queue.removeAt(0);step++;prepare();
 }
 void submit(String value)=>run(()async{
 if(credit!=null||queue.isEmpty)return;
 if(opened!=Course.day){if(mounted)Navigator.pop(context);return;}
 if(value.trim().isEmpty){error='Bir cevap yaz.';return;}
 final (w,m,r)=queue.first;
 questionTimer.stop();
 input.text=value;
 final right=QuizRound.validAnswers(w,m,wordBank).containsKey(QuizRound.normalize(value));
 final double points=right?1.0:multiple(m)?0.0:Course.grade(value,QuizRound.answer(w,m),synonyms:m==2);
 if(r==0){
 await Course.answer(w,points,m,value,widget.kind,elapsedSeconds:questionTimer.elapsed.inSeconds.clamp(0,120).toInt());
 results.add((w,value,points));
 }else{
 await Course.answer(w,points,m,value,'retry',elapsedSeconds:questionTimer.elapsed.inSeconds.clamp(0,120).toInt());
 }
 if(daily&&r>0){
 final retry=Course.ids('retry')..remove(w.id);
 if(points<1&&r<2)retry.add(w.id);
 await Course.put({'retry':retry,
   if(points<1&&r==1)'second':{...Course.ids('second'),w.id}.toList(),
   if(points==1||r>=2)'retryResolved':{...Course.ids('retryResolved'),w.id}.toList()});
 }
 if(!exam&&widget.kind!='review'&&points<1&&r<2){
 final at=queue.length<4?queue.length:4;
 queue.insert(at,(w,m==0?2:0,r+1));
 if(r==1)queue.insert(at,(w,-1,2));
 }
 credit=points;
 if(exam)await advance();
 });
 @override
 Widget build(BuildContext context){
 final t=Theme.of(context).textTheme;
 final c=Theme.of(context).colorScheme;
 const gap=SizedBox(height:18);
 final right=results.where((x)=>x.$3==1).length;
 final pct=results.isEmpty?0:100*right/results.length;
 final widgets=<Widget>[];
 if(teaching&&!finished&&widget.words.isNotEmpty){
 final w=widget.words[teachingIndex];
 final detail=detailFor(w);
 widgets.addAll([
 Text('Kelime · ${teachingIndex+1} / ${widget.words.length}'),
 LinearProgressIndicator(value:(teachingIndex+1)/widget.words.length),gap,
 Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 Row(children:[Expanded(child:Text(w.english,style:t.headlineSmall)),PronunciationButton(english:w.english),IconButton(onPressed:busy?null:()=>run(()async{w.toggleFavorite();try{await WordStore.save();}catch(_){w.toggleFavorite();rethrow;}}),icon:Icon(w.isFavorite?Icons.star:Icons.star_border))]),
 Text('${w.level} · ${w.type}'),const SizedBox(height:8),Text('Türkçe karşılığı',style:t.titleMedium),Text(w.turkish,style:t.headlineSmall?.copyWith(color:c.primary)),
 const Divider(),Text('Örnek cümleler',style:t.titleMedium),
 for(final e in examplesFor(w))...[const SizedBox(height:8),Row(children:[Expanded(child:Text(e.$1)),PronunciationButton(english:e.$1)]),Text(e.$2,style:t.bodyMedium?.copyWith(color:c.onSurfaceVariant))],
 for(final field in [('Eş ve yakın anlamlılar',detail.synonyms),('Zıt anlamlılar',detail.antonyms),('Diğer halleri',detail.family),('Yaygın kullanım kalıpları',detail.usage)])...[const Divider(),Text(field.$1,style:t.titleMedium),Text(field.$2.isEmpty?'Bu anlam için kayıtlı ek bilgi yok.':field.$2,style:field.$2.isEmpty?t.bodySmall?.copyWith(color:c.onSurfaceVariant):t.bodyMedium)],
 ])))
 ]);
 }else if(finished||queue.isEmpty){
 widgets.addAll([
 Text(teaching?'Ders tamamlandı':exam?'Sınav sonucu':'Tur tamamlandı',style:t.headlineSmall),
 if(teaching)Text('${Course.ids("new").length} yeni kelimeyi gördün. Şimdi pekiştirelim!'),
 if(daily)Text('${widget.words.where((w)=>Course.ids('done').contains(w.id)).length} / ${widget.words.length} kelime çalışıldı.'),
 if(results.isNotEmpty)Text('$right / ${results.length} doğru · %${pct.round()}',style:t.titleLarge),
 if(widget.kind=='unit'||widget.kind=='level')Text(pct>=80?'Geçtin!':'Geçmek için %80 gerekiyor. Tekrar deneyebilirsin.'),
 for(final x in results)if(x.$3<1)Card(child:ListTile(title:Text('${x.$1.english} · ${x.$1.turkish}'),subtitle:Text('Yanıtın · ${x.$2}'),trailing:PronunciationButton(english:x.$1.english))),
 if(right<results.length&&widget.kind!='review')OutlinedButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>Lesson('Yanlışlarım','extra',[for(final x in results)if(x.$3<1)x.$1]))),child:const Text('Yanlışları çalış')),
 if(widget.kind=='review')const Text('Yanlış kelimeler daha erken, doğru kelimeler planlanan tarihte tekrar karşına çıkacak.'),
 if(teaching)FilledButton(onPressed:(){
   if(Course.day!=opened){Navigator.pop(context);return;}
   Navigator.pop(context,'startDaily');
 },child:const Text('Çalışmaya başla')),
 FilledButton(onPressed:()=>Navigator.pop(context,teaching?'lessonFinished':null),child:Text(teaching?'Ana sayfaya dön':'Tamam'))]);
 }else{
 final (w,m,r)=queue.first;
 final card=m<0;
 final detail=detailFor(w);
 final (example,translation)=(teaching||daily)&&m!=3
   ? contextExample(w, Course.data['purpose'] as String? ?? '')
   : (w.example,w.exampleTranslation);
 widgets.addAll([
 Text(teaching?'Yeni kelime · ${Course.ids('new').length-queue.length+1} / ${Course.ids('new').length}':card?(r==0?'Yeni kelime':'Bir kez daha bakalım'):r>0?'Tekrar dene':'${results.length+(credit==null?1:0)} / ${widget.words.length}'),
 LinearProgressIndicator(value:step/(step+queue.length)),gap,
 if(!card)Text(['Türkçesini seç','İngilizcesini seç','İngilizcesini yaz','Boşluğu doldur','Dinle ve yaz','Cümlenin Türkçe anlamını seç'][m]),
 if(!card)Padding(padding:const EdgeInsets.symmetric(vertical:20),child:m==4?PronunciationButton(english:w.english):Text(QuizRound.prompt(w,m),style:t.headlineSmall)),
 if(!card&&credit==null)...[
 if(multiple(m))for(final option in options)Padding(padding:const EdgeInsets.only(bottom:10),child:OutlinedButton(onPressed:busy?null:()=>submit(option),child:Text(option)))
 else ...[
 TextField(controller:input,enabled:!busy,autocorrect:false,enableSuggestions:false,onSubmitted:submit,decoration:const InputDecoration(labelText:'Cevabın')),
 gap,FilledButton(onPressed:busy?null:()=>submit(input.text),child:const Text('Kontrol et')),
 TextButton(onPressed:busy?null:()=>submit('—'),child:const Text('Bilmiyorum'))]
 ]else if(!exam)...[
 if(!card&&credit!=1)Text('Yanıtın · ${input.text.isEmpty?"Tekrar çalış":input.text}'),
 if(!card)Text(credit==1?'Doğru!':credit==.7?'Neredeyse doğru! Küçük bir yazım farkı var.':credit==.5?'Yakın anlamlı. Aradığımız kelimeye bakalım.':r==2?'Bu kelimeyi tekrar listene aldık.':'Birlikte gözden geçirelim.',style:t.titleMedium),
 Card(child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
 Row(children:[Expanded(child:Text(w.english,style:t.headlineSmall)),PronunciationButton(english:w.english),IconButton(onPressed:busy?null:()=>run(()async{final original=wordBank.firstWhere((x)=>x.id==w.id,orElse:()=>w);original.toggleFavorite();w.isFavorite=original.isFavorite;try{await WordStore.save();}catch(_){original.toggleFavorite();w.isFavorite=original.isFavorite;rethrow;}}),icon:Icon(w.isFavorite?Icons.star:Icons.star_border))]),
 Text('${w.level} · ${w.type}'),
 Text(w.turkish,style:t.titleLarge?.copyWith(color:c.primary)),
 if(example.isNotEmpty)...[const Divider(),Row(children:[Expanded(child:Text(example)),PronunciationButton(english:example)]),Text(translation)],
 if(card)...[
 for(final e in examplesFor(w).where((e)=>e.$1!=example).take(2))... [const Divider(),Row(children:[Expanded(child:Text(e.$1)),PronunciationButton(english:e.$1)]),Text(e.$2)],
 if(detail.synonyms.isNotEmpty)...[const Divider(),const Text('Eş / yakın anlamlılar'),Text(detail.synonyms)],
 if(detail.antonyms.isNotEmpty)...[const Divider(),const Text('Zıt anlamlılar'),Text(detail.antonyms)],
 if(detail.family.isNotEmpty)...[const Divider(),const Text('Kelime ailesi / diğer biçimler'),Text(detail.family)],
 if(detail.usage.isNotEmpty)...[const Divider(),const Text('Yaygın kullanım'),Text(detail.usage)]
 ]
 ]))),gap,FilledButton(onPressed:busy?null:()=>run(advance),child:Text(teaching?(queue.length==1?'Dersi bitir':'Sonraki kelime'):'Devam et'))
 ]else if(!busy)FilledButton(onPressed:()=>run(advance),child:const Text('Sonucu kaydet'))
 ]);
 }
 return PopScope(canPop:!busy,child:Scaffold(appBar:AppBar(title:Text(widget.title),leading:Navigator.canPop(context)?BackButton(onPressed:(){if(!busy)Navigator.pop(context);}):null),body:ListView(key:ValueKey(teaching?teachingIndex:step),padding:const EdgeInsets.all(22),children:[...widgets,if(!teaching&&error.isNotEmpty)Text(error)]),bottomNavigationBar:teaching&&!finished&&widget.words.isNotEmpty?SafeArea(child:Padding(padding:const EdgeInsets.fromLTRB(22,8,22,12),child:Column(mainAxisSize:MainAxisSize.min,children:[if(error.isNotEmpty)Text(error,style:TextStyle(color:c.error)),Row(children:[Expanded(child:OutlinedButton.icon(onPressed:busy||teachingIndex==0?null:()=>setState(()=>teachingIndex--),icon:const Icon(Icons.arrow_back),label:const Text('Önceki'))),const SizedBox(width:8),Expanded(child:FilledButton(onPressed:busy?null:nextTeaching,child:Text(teachingIndex+1==widget.words.length?'Dersi bitir':'Sonraki kelime')))])]))):null));
 }
}
