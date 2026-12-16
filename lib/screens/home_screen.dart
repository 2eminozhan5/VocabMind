import 'package:flutter/material.dart';
import '../services/course.dart';
import '../services/profile.dart';
import '../services/practice.dart';
import '../services/review.dart';
import '../services/quiz_round.dart';
import '../widgets/pronunciation_button.dart';
import '../data/word_data.dart';
import '../data/word_details.dart';
import '../models/word.dart';
import 'lesson.dart';
import 'cards_screen.dart';

class HomeScreen extends StatefulWidget{
 final Profile profile;
 final String name;
 final int goal,index;
 final ValueChanged<int> change;
 final Future<bool> Function(Profile,int) save;
 const HomeScreen({super.key,required this.profile,required this.name,required this.goal,required this.index,required this.change,required this.save});
 @override
 State<HomeScreen> createState()=>_Home();
}
class _Home extends State<HomeScreen> with WidgetsBindingObserver{
 Profile get p=>widget.profile;
 late Future<void> ready;
 bool lessonOpen=false;
 @override
 void initState(){
 super.initState();WidgetsBinding.instance.addObserver(this);
 ready = preparePlan();
 }
 Future<void> preparePlan() async {
   await Course.reloadToday();
   await Review.load(wordBank,course:Course.data);
   if(mounted)await Course.plan(p,widget.goal);
 }
 @override
 void dispose(){WidgetsBinding.instance.removeObserver(this);super.dispose();}
 @override
 void didChangeAppLifecycleState(AppLifecycleState state){if(state==AppLifecycleState.resumed&&mounted&&!lessonOpen)refresh();}
 void refresh(){setState(()=>ready=preparePlan());}
 Future<void> open(Widget page)async{
 if(lessonOpen)return;
 lessonOpen=true;
 try{
 await Navigator.push<String>(context,MaterialPageRoute<String>(builder:(_)=>page));
 if(!mounted)return;
 // Lesson writes are awaited before leaving the route. Show that state
 // immediately; do not replace the whole HomeScreen with a loading spinner.
 setState((){});
 await preparePlan();
 if(mounted)setState((){});
 }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Plan yüklenemedi. Ana sayfadan tekrar deneyebilirsin.')));}
 finally{lessonOpen=false;}
 }
 void lesson(String title,String kind,List<Word> list,[int? u]){
 if(Course.data['day']!=Course.day){refresh();return;}
 open(Lesson(title,kind,list,unit:u));
 }
 Widget free(String title,Widget child)=>Scaffold(appBar:AppBar(title:Text(title)),body:child);
 List<Word> get levelWords=>Course.levelWords(p);
 void practiceRound(String title,List<Word> candidates,{int? mode,bool cards=false,bool introduce=false,bool ordered=false,int limit=10}){
   final list=[...candidates];
   if(!ordered)list.shuffle();
   final eligible=list.where((w)=>mode==3?examplesFor(w).any((e)=>Practice.blank(e.$1,w.english)!=null):mode==QuizRound.readingMode?examplesFor(w).isNotEmpty:true).take(limit).toList();
   if(eligible.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Bu çalışma için henüz uygun kelime yok.')));return;}
   if(cards){open(free(title,CardsScreen(active:true,plannedIds:eligible.map((w)=>w.id).toList())));return;}
   open(Lesson(title,'extra',eligible,mode:mode,introduce:introduce));
 }
 Future<void> chooseSkill(String title,int? mode,{bool cards=false})async{
   final scope=await showModalBottomSheet<int>(context:context,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
     const Padding(padding:EdgeInsets.all(16),child:Text('Hangi kelimelerle çalışmak istersin?')),
     for(final item in [(0,'Seviyemdeki kelimeler'),(1,'Daha önce çalıştığım kelimeler'),(2,'Kendi eklediğim kelimeler'),(3,'Henüz çalışmadığım kelimeler')])
     ListTile(title:Text(item.$2),onTap:()=>Navigator.pop(ctx,item.$1))
   ])));
   if(!mounted||scope==null)return;
   final count=await chooseCount(title);
   if(!mounted||count==null)return;
   final words=switch(scope){0=>levelWords,1=>Review.tracked(wordBank),2=>wordBank.where((w)=>unitOf(w.id)==-1).toList(),_=>levelWords.where((w)=>Review.of(w)==null).toList()};
   practiceRound(title,words,mode:mode,cards:cards,limit:count);
 }
 Future<int?> chooseCount(String title)=>showModalBottomSheet<int>(context:context,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
   Padding(padding:const EdgeInsets.all(16),child:Text('$title · Kaç kelime?')),
   for(final n in [5,10,15,20])ListTile(title:Text('$n kelime'),onTap:()=>Navigator.pop(ctx,n))
 ])));
 Future<void> learnNew()async{
   final count=await chooseCount('Yeni kelimeler');if(!mounted||count==null)return;
   final reserved=Course.stage=='complete'?<int>[]:Course.ids('plan');
   final candidates=Course.freshWords(p,levelWords.length).where((w)=>!reserved.contains(w.id)).take(count).toList();
   if(candidates.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Yeni kelime yok veya kalan kelimeler günlük planında.')));return;}
   if(lessonOpen)return;
   lessonOpen=true;
   try{
     final result=await Navigator.push<String>(context,MaterialPageRoute<String>(builder:(_)=>Lesson('Öğrenme yolu','teachExtra',candidates)));
     if(!mounted)return;
     if(result=='extraTaught')await Navigator.push(context,MaterialPageRoute(builder:(_)=>Lesson('Pekiştir','extra',candidates,mode:0)));
     if(mounted){refresh();await ready;}
   }finally{lessonOpen=false;}
 }
 bool showUnits=false;
 Widget pathDetails(){
   final order=Course.order(p);
   final active=Course.current(p);
   final passed=Course.ids('passed');
   final i=Profile.levels.indexOf(p.level);
   final all=levelWords;
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     const Text('Ünite sınavında en az %80 alarak ilerle. Bu çalışma günlük planından ayrıdır.'),
     for(final u in order)unitTile(u,active==u,passed.contains(u)),
     if(active<0&&all.isNotEmpty)...[
       if(Course.data['level$i']!=true)FilledButton(onPressed:()=>lesson('${p.level} sınavı','level',([...all]..shuffle()).take(25).toList(),i),child:const Text('Seviye sınavını başlat'))
       else if(i<3)FilledButton(onPressed:()=>widget.save(p.withLevel(Profile.levels[i+1]),widget.goal),child:Text('${Profile.levels[i+1]} seviyesine geç'))
       else const Text('B2 tamamlandı!')]
   ]);
 }
 Widget learn(){
   final t=Theme.of(context).textTheme;
   final c=Theme.of(context).colorScheme;
   final words=levelWords;
   final learned=words.where((w)=>Review.of(w)?.mastered==true).length;
   final fresh=Course.freshWords(p,words.length).where((w)=>Course.stage=='complete'||!Course.ids('plan').contains(w.id)).toList();
   final unfinished=words.where((w)=>Review.of(w)?.mastered!=true).toList()..sort((a,b)=>(Review.of(a)?.score??0).compareTo(Review.of(b)?.score??0));
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     Text('Öğren',style:t.headlineMedium),const Text('Bilgini geliştir, öğrendiklerini kalıcı hale getir.'),const SizedBox(height:24),
     Text('Öğrenme yolun',style:t.titleLarge),
     Card(color:c.primaryContainer,child:Padding(padding:const EdgeInsets.all(18),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
       Text('Mevcut seviyen: ${p.level}',style:t.titleLarge),const SizedBox(height:10),
       Text('$learned öğrenilen · ${words.length-learned} kalan kelime'),const SizedBox(height:10),
       LinearProgressIndicator(value:words.isEmpty?0:learned/words.length,minHeight:8),const SizedBox(height:8),
       Text('$learned / ${words.length} kelime · %${words.isEmpty?0:(100*learned/words.length).round()}'),
       const SizedBox(height:10),Text(unfinished.isEmpty?'Seviyendeki kelimeleri tamamladın. Ünite sınavlarına geçebilirsin.':'Önce ${p.level} seviyendeki kelimelerle ilerlemeni öneriyoruz.'),
       if(fresh.isNotEmpty)Text('Sıradaki: ${fresh.take(3).map((w)=>w.english).join(' · ')}'),
       const SizedBox(height:12),FilledButton.icon(onPressed:fresh.isEmpty?null:learnNew,icon:const Icon(Icons.play_arrow),label:const Text('Yeni kelimeler öğren')),
       TextButton(onPressed:()=>open(Scaffold(appBar:AppBar(title:Text('${p.level} kelimeleri')),body:ListView.builder(itemCount:words.length,itemBuilder:(_,i){final w=words[i];return ListTile(title:Text(w.english),subtitle:Text('${w.turkish} · ${w.type} · ${Review.of(w)?.status??'Yeni kelime'}'),trailing:PronunciationButton(english:w.english));}))),child:const Text('Seviyemdeki tüm kelimeleri gör')),
       TextButton(onPressed:()=>setState(()=>showUnits=!showUnits),child:Text(showUnits?'Üniteleri gizle':'Üniteler ve seviye sınavı')),
       if(showUnits)pathDetails()
     ]))),const SizedBox(height:24),
     Text('Beceri geliştirme',style:t.titleLarge),const Text('İstediğin beceriyi seç, kendi hızında çalış.'),const SizedBox(height:10),
     LayoutBuilder(builder:(context,constraints){final cols=constraints.maxWidth<290?1:2;final width=(constraints.maxWidth-(cols-1)*8)/cols;return Wrap(spacing:8,runSpacing:8,children:[
       for(final item in [('Dinleme','Dinle ve yaz',Icons.headphones,4),('Yazma','İngilizcesini yaz',Icons.edit_outlined,2),('Okuma','Cümleyi oku ve anla',Icons.menu_book_outlined,5),('Çoktan seçmeli','Doğru anlamı seç',Icons.checklist,0),('Kelime kartları','Hafızanı güçlendir',Icons.style_outlined,-1),('Boşluk doldurma','Cümleyi tamamla',Icons.short_text,3)])
       SizedBox(width:width,child:Card(margin:EdgeInsets.zero,clipBehavior:Clip.antiAlias,child:InkWell(onTap:()=>chooseSkill(item.$1,item.$4<0?null:item.$4,cards:item.$4<0),child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(item.$3,color:c.primary,size:28),const SizedBox(height:10),Text(item.$1,style:t.titleMedium),Text(item.$2,style:t.bodySmall)])))))
     ]);}),const SizedBox(height:24),
   ]);
 }
 List<int> get reservedReview=>Course.stage=='complete'?<int>[]:Course.ids('plan');
 Future<void> startReview(String title,List<Word> pool,{bool dueOnly=true}) async {
   pool=Review.scheduled(pool,DateTime.now(),reserved:reservedReview,limit:pool.length);
   if(pool.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Şu anda tekrar zamanı gelen uygun kelime yok.')));return;}
   final count=await showModalBottomSheet<int>(context:context,builder:(ctx)=>SafeArea(child:Column(mainAxisSize:MainAxisSize.min,children:[
     Padding(padding:const EdgeInsets.all(16),child:Text('$title · ${pool.length} uygun kelime')),
     for(final n in [5,15,30])ListTile(leading:const Icon(Icons.play_circle_outline),title:Text('$n kelime · ${n==5?'Hızlı':n==15?'Normal':'Yoğun'} tekrar'),subtitle:Text('${pool.length<n?pool.length:n} kelime sorulacak'),onTap:()=>Navigator.pop(ctx,n))
   ])));
   if(!mounted||count==null)return;
   final selected=Review.scheduled(pool,DateTime.now(),reserved:reservedReview,limit:count);
   if(selected.isEmpty){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Şu anda tekrar zamanı gelen kelime yok.')));return;}
   final modes={for(final w in selected)w.id:Review.of(w)!.recommendedMode(w)};
   await open(Lesson(title,'review',selected,modes:modes));
 }
 String dateLabel(DateTime? date)=>date==null?'Bilinmiyor':'${date.day.toString().padLeft(2,'0')}.${date.month.toString().padLeft(2,'0')}.${date.year} ${date.hour.toString().padLeft(2,'0')}:${date.minute.toString().padLeft(2,'0')}';
 Widget wordHistory(List<Word> pool,{String title='Tüm çalıştığım kelimeler'}){
   final list=Review.select(pool,DateTime.now(),limit:pool.length,dueOnly:false);
   return Scaffold(appBar:AppBar(title:Text(title)),body:ListView.builder(padding:const EdgeInsets.all(16),itemCount:list.length,itemBuilder:(ctx,i){
     final w=list[i],m=Review.of(list[i])!;
     return Card(child:ExpansionTile(title:Text('${w.english} · ${w.turkish}'),subtitle:Text('${m.status} · ${m.score}/100 · ${m.correct} doğru / ${m.wrong} yanlış'),children:[
       Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
         LinearProgressIndicator(value:m.score/100),const SizedBox(height:10),
         Text('${m.encounters} kayıtlı karşılaşma · ${m.stage}/7 tekrar kademesi'),
         Text('Son karşılaşma: ${dateLabel(m.last)}'),Text('Sonraki tekrar: ${dateLabel(m.due)}'),
         const SizedBox(height:10),
         for(final mode in [-1,0,1,2,3,4,5])if(m.skills[mode]!=null)...[
           Text('${Review.skillName(mode)} · ${m.skills[mode]!.correct}/${m.skills[mode]!.total} doğru'),
           LinearProgressIndicator(value:m.skills[mode]!.ratio),const SizedBox(height:8)],
         if(m.skills.isEmpty)const Text('Henüz ölçülmüş cevap yok.'),
         Text('Önerilen çalışma: ${Review.skillName(m.recommendedMode(w))}'),
         const Text('Puan ve unutma riski tahminidir; kart puanı öz değerlendirmeye dayanır.'),
         PronunciationButton(english:w.english),
         Text(m.isDue(DateTime.now())&&!reservedReview.contains(w.id)?'Tekrar zamanı geldi. Akıllı tekrar oturumunda çalışabilirsin.':'Bir sonraki tekrar zamanını bekle.')
       ]))
     ]));
   }));
 }
 Widget reviewCenter(){
   final t=Theme.of(context).textTheme;
   final c=Theme.of(context).colorScheme;
   final now=DateTime.now();
   final all=Review.tracked(wordBank);
   final due=Review.scheduled(all,now,reserved:reservedReview,limit:all.length);
   final weak=all.where((w)=>Review.of(w)!.weak).toList();
   final high=due.where((w)=>Review.of(w)!.risk(now)==2).toList();
   
   Widget metric(String label,int n,IconData icon,List<Word> pool,{bool history=false})=>Expanded(child:Card(child:InkWell(borderRadius:BorderRadius.circular(12),onTap:pool.isEmpty?null:()=>open(wordHistory(pool,title:label)),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:c.primary),Text('$n',style:t.headlineSmall),Text(label,style:t.bodySmall)])))));
   return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
     const SizedBox(height:24),Row(children:[Icon(Icons.psychology_outlined,color:c.primary),const SizedBox(width:8),Expanded(child:Text('Akıllı Tekrar Merkezi',style:t.titleLarge)),IconButton(tooltip:'Tekrar durumunu yenile',onPressed:refresh,icon:const Icon(Icons.refresh))]),
     const Text('Tüm çalışmalarından biriken kelimeler, kişisel tekrar planın.'),const SizedBox(height:8),
     Row(children:[metric('Çalışılan kelimeler',all.length,Icons.menu_book,all,history:true),metric('Tekrar zamanı gelenler',due.length,Icons.schedule,due)]),
     Row(children:[metric('Zorlanılan kelimeler',weak.length,Icons.flag_outlined,weak),metric('Unutma riski yüksek',high.length,Icons.error_outline,high)]),
     Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
       if(due.isEmpty)...[
         Icon(Icons.check_circle_outline,color:c.primary,size:36),const SizedBox(height:8),
         Text(all.isEmpty?'Henüz çalışılan kelime yok':'Şimdilik tekrarın yok!',style:t.titleMedium,textAlign:TextAlign.center),
         const Text('Tekrar zamanı gelen kelimeler burada görünecek.',textAlign:TextAlign.center)
       ]else...[Text('${due.length} kelime tekrar bekliyor.',style:t.titleMedium),const SizedBox(height:12),
       FilledButton.icon(onPressed:()=>startReview('Akıllı karma tekrar',due),icon:const Icon(Icons.play_arrow),label:const Text('Akıllı tekrara başla'))]
     ]))),
   ]);
 }
 Widget unitTile(int u,bool active,bool passed){
 final list=Course.unit(u);
 final n=list.where((w)=>Course.dates(w.id).isNotEmpty).length;
 return Card(child:ExpansionTile(leading:Icon(passed?Icons.check_circle:active?Icons.play_circle:Icons.menu_book),title:Text(unitNames[u]),subtitle:Text('$n / ${list.length} kelime${active?" · Sıradaki":""}'),children:[
 if(list.isNotEmpty)TextButton(onPressed:()=>open(free(unitNames[u],CardsScreen(active:true,plannedIds:list.map((w)=>w.id).toList()))),child:const Text('Kartlarla çalış')),
 if(active&&list.isNotEmpty)FilledButton(onPressed:()=>lesson('Ünite sınavı','unit',list,u),child:const Text('Ünite sınavına gir'))
 ]));
 }
 Widget stageRow(IconData icon,String title,String subtitle,bool active,bool complete){
 final c=Theme.of(context).colorScheme;
 return Padding(padding:const EdgeInsets.only(bottom:8),child:DecoratedBox(
 decoration:BoxDecoration(color:active?c.surface:c.primaryContainer,borderRadius:BorderRadius.circular(12),
 border:Border.all(color:active?c.primary:c.outlineVariant)),
 child:ListTile(key:ValueKey('daily-stage-$title'),dense:true,leading:Icon(icon,color:c.onPrimaryContainer),title:Text(title),subtitle:Text(subtitle),
 trailing:Icon(complete?Icons.check_circle_outline:active?Icons.play_circle_outline:Icons.lock_outline,color:c.primary))));
 }
 Widget home(){
 final t=Theme.of(context).textTheme;
 final c=Theme.of(context).colorScheme;
 final u=Course.current(p);
 final list=Course.words(Course.ids('plan'));
 final fresh=list.where((w)=>Course.ids('new').contains(w.id)).length;
 final left=list.where((w)=>!Course.ids('done').contains(w.id)).toList();
 final n=list.length-left.length;
 final done=list.isNotEmpty&&left.isEmpty&&Course.words(Course.ids('retry')).isEmpty;
 final exam=Course.data['exam']==true;
 final suggest=Course.suggestion(p);
 final stage=Course.stage;
 final unseen=Course.unseen;
 final taught=fresh-unseen.length;
 final examCount=Course.examCount;
 final label=switch(stage){
 'teach'=>Course.ids('intro').isEmpty?'Günün dersine başla':'Derse devam et',
 'daily'=>n==0?'Çalışmaya başla':'Çalışmaya devam et',
 'exam'=>(Course.data['examLog'] as Map?)?.isNotEmpty==true?'Sınava devam et':'Günün sınavını çöz',
 'complete'=>'Öğrenmeye devam et',
 _=>'Öğrenme yoluna git'};
 return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 Text('Merhaba, ${widget.name}!',style:t.headlineSmall),
 const SizedBox(height:8),Text('${p.level}   ·   ${u<0?"Seviye sınavı":unitNames[u]}   ·   ${Course.streak} günlük seri'),
 const SizedBox(height:22),
 Card(color:c.primaryContainer,child:Padding(padding:const EdgeInsets.all(22),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 Text('Bugünkü planın',style:t.titleLarge),const SizedBox(height:16),
 if(list.isNotEmpty)...[
 Text(switch(stage){
 'teach'=>'Ders · $taught / $fresh',
 'exam'=>'Sınav · $examCount / ${list.length}',
 'complete'=>'Günü tamamladın 🎉',
 _=>'$n / ${list.length} kelime'},style:t.headlineMedium),
 const SizedBox(height:12),LinearProgressIndicator(value:stage=="teach"?taught/fresh:stage=="exam"?examCount/list.length:stage=="complete"?1.0:n/list.length,minHeight:9,borderRadius:BorderRadius.circular(8)),const SizedBox(height:14),
 Text('$fresh yeni  ·  ${list.length-fresh} tekrar'),
 const SizedBox(height:16),
 stageRow(Icons.menu_book_outlined,'1. Öğret',fresh==0?'Yeni kelime yok':'$taught / $fresh kelime',stage=='teach',unseen.isEmpty),
 stageRow(Icons.edit_note,'2. Pekiştir','$n / ${list.length} kelime',stage=='daily',done),
 stageRow(Icons.fact_check_outlined,'3. Ölç','$examCount / ${list.length} soru',stage=='exam',exam),
 if(stage=='daily'&&n==list.length)const Text('Son adım · Yanlışlarını tekrar et.'),
 if(stage=='complete')...[Text('$n / ${list.length} kelime · Sınav tamamlandı'),const SizedBox(height:12),Text('Günlük hedefini tamamladın!',style:t.titleLarge),const Text('Yeni kelimeler öğrenmek veya becerilerini geliştirmek için Öğren bölümüne geçebilirsin.')] ]
 else const Text('Sıradaki adım için öğrenme yoluna bak.'),
 const SizedBox(height:20),
 FilledButton(onPressed:(){
 if(stage=='path'){widget.change(1);return;}
 if(stage=='complete'){widget.change(1);return;}
 if(stage=='teach'){
   if(Course.data['day']!=Course.day){refresh();return;}
   open(DailyLessonFlow(newWords:Course.words(Course.ids('new')),planWords:list));
   return;
 }
 if(stage=='exam'){lesson('Günün sınavı','exam',list);return;}
 lesson('Günlük çalışma','daily',list);
 },child:Text(label))
 ]))),
 if(!done&&stage!='complete'&&stage!='path')Padding(padding:const EdgeInsets.all(10),child:Text(stage=='teach'?
 'Önce yeni kelimeleri tanı. Ardından günlük çalışmaya geç.':'Günün sınavı çalışmayı bitirince açılır.')),
 if(done)Padding(padding:const EdgeInsets.all(12),child:Text(Course.advice(p))),
 if(suggest!=null)Card(child:ListTile(title:Text('Son üç sınava göre $suggest seviyesini deneyebilirsin.'),trailing:TextButton(onPressed:()=>widget.save(p.withLevel(suggest),widget.goal),child:const Text('Geç')))),
 reviewCenter()
 ]);
 }
 @override
 Widget build(BuildContext context)=>FutureBuilder<void>(future:ready,builder:(context,s){
 if(s.hasError)return Center(child:TextButton(onPressed:refresh,child:const Text('Planı yeniden yükle')));
 if(s.connectionState!=ConnectionState.done)return const Center(child:CircularProgressIndicator());
 return Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:620),child:ListView(padding:const EdgeInsets.all(18),children:[widget.index==0?home():learn()])));
 });
}
