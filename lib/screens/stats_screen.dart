import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/word_data.dart';
import '../services/accounts.dart';
import '../services/course.dart';
import '../services/profile.dart';
import '../services/review.dart';
import '../services/daily_plan.dart';
import '../widgets/level_progress_card.dart';

typedef ResultRow = Map<String,dynamic>;
class StatsScreen extends StatefulWidget {
 const StatsScreen({super.key,required this.active,this.profile});
 final bool active;
 final Profile? profile;
 @override State<StatsScreen> createState()=>_Stats();
}
class _Stats extends State<StatsScreen>{
 Future<List<ResultRow>>? history;
 int period=7;
 Future<List<ResultRow>> readHistory()async{
   await Course.load();
   await Review.load(wordBank,course:Course.data);
   final rows=<ResultRow>[];
   for(final kind in ['quiz','cards']){
     for(final raw in await Accounts.prefs.getStringList(Accounts.scoped('vocabmind.$kind.v1'))??<String>[]){
       try{
         final r=jsonDecode(raw);
         if(r is! Map||r['time'] is! int||r['wordId'] is! int)continue;
         if(kind=='quiz'&&r['correct'] is bool)rows.add(Map<String,dynamic>.from(r));
         if(kind=='cards'&&r['rating'] is int)rows.add({...Map<String,dynamic>.from(r),'mode':-1,'correct':r['rating']==2?true:r['rating']==0?false:null});
       }on FormatException{continue;}
     }
   }
   final exposure=await Accounts.prefs.getString(Review.exposureKey);
   if(exposure!=null){try{final parsed=jsonDecode(exposure);if(parsed is List)for(final r in parsed){if(r is Map&&r['time'] is int&&r['wordId'] is int)rows.add({...Map<String,dynamic>.from(r),'mode':-2,'correct':null});}}on FormatException{/* Keep quiz and card records. */}}
   return rows;
 }
 @override void initState(){super.initState();if(widget.active)history=readHistory();}
 @override void didUpdateWidget(StatsScreen oldWidget){super.didUpdateWidget(oldWidget);if(widget.active&&!oldWidget.active)history=readHistory();}
 Future<void> refresh()async{final f=readHistory();setState(()=>history=f);try{await f;}catch(_){}}
 DateTime day(DateTime d)=>DateTime.utc(d.year,d.month,d.day);
 DateTime rowDay(ResultRow r)=>day(DateTime.fromMillisecondsSinceEpoch(r['time'] as int));
 @override Widget build(BuildContext context){
   if(!widget.active)return const SizedBox.shrink();
   return FutureBuilder<List<ResultRow>>(future:history,builder:(ctx,s){
     if(s.hasError)return Center(child:TextButton(onPressed:refresh,child:const Text('Kayıtları yeniden yükle')));
     if(!s.hasData)return const Center(child:CircularProgressIndicator());
     return report(s.data!);
   });
 }
 Widget report(List<ResultRow> rows){
   final t=Theme.of(context).textTheme,c=Theme.of(context).colorScheme;
   final today=day(DateTime.now());
   final tracked=Review.tracked(wordBank);
   final mastered=tracked.where((w)=>Review.of(w)!.mastered).length;
   final quizzes=rows.where((r)=>r['mode']!=-1&&r['correct'] is bool).toList();
   final correct=quizzes.where((r)=>r['correct']==true).length;
   final days=<DateTime>{for(final r in rows)rowDay(r)};
   for(final d in (Course.data['days'] as List? ?? [])){
     if(d is String){final parsed=DateTime.tryParse(d);if(parsed!=null)days.add(day(parsed));}
   }
   days.removeWhere((d)=>d.isAfter(today));
   var cursor=days.contains(today)?today:today.subtract(const Duration(days:1));
   var streak=0;while(days.contains(cursor)){streak++;cursor=cursor.subtract(const Duration(days:1));}
   var longest=0,run=0;DateTime? previous;
   for(final d in days.toList()..sort()){
     run=previous!=null&&d.difference(previous).inDays==1?run+1:1;
     longest=math.max(longest,run);previous=d;
   }
   final filtered=rows.where((r)=>!rowDay(r).isAfter(today)&&(period==0||today.difference(rowDay(r)).inDays<period)).toList();
   final selectedQuiz=filtered.where((r)=>r['mode']!=-1&&r['correct'] is bool).toList();
   final selectedCorrect=selectedQuiz.where((r)=>r['correct']==true).length;
   
   
   final skillModes=[4,2,5,0,3];
   final skillLabels=['Dinleme','Yazma','Okuma','Kelime bilgisi','Boşluk doldurma'];
   final counts=<int>[];final rates=<double?>[];
   for(final mode in skillModes){
     final data=rows.where((r)=>(r['mode']==mode||(mode==0&&r['mode']==1))&&r['correct'] is bool).toList();
     counts.add(data.length);rates.add(data.isEmpty?null:data.where((r)=>r['correct']==true).length/data.length);
   }
   final measured=[for(int i=0;i<rates.length;i++)if(counts[i]>=5)i]..sort((a,b)=>rates[a]!.compareTo(rates[b]!));
   final level=widget.profile?.level??Course.data['planLevel']??'A1';
   LevelProgress progress(String l){final group=Course.levelWords(Profile(l,'Genel gelişim','Karışık'));final n=group.where((w)=>Review.of(w)?.mastered==true).length;return LevelProgress(group.length,n,group.where((w)=>Review.of(w)!=null).length-n);}
   Widget section(String label,List<Widget> children)=>Card(margin:const EdgeInsets.only(bottom:16),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(label,style:t.titleLarge),const SizedBox(height:12),...children])));
   Widget metric(String label,String value,IconData icon)=>Expanded(child:Container(margin:const EdgeInsets.all(4),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:c.surfaceContainerHighest,borderRadius:BorderRadius.circular(12)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Icon(icon,color:c.primary),const SizedBox(height:8),Text(value,style:t.headlineSmall?.copyWith(color:c.primary,fontWeight:FontWeight.bold)),Text(label,style:t.bodySmall)])));
   String fullDate(DateTime d)=>'${d.day.toString().padLeft(2,'0')}.${d.month.toString().padLeft(2,'0')}.${d.year}';
   String shortDate(DateTime d)=>fullDate(d).substring(0,5);
   Widget skill(int i){
     final rate=rates[i];final enough=counts[i]>=5;
     final text=rate==null?'Henüz çalışılmadı':!enough?'Az veri · ${counts[i]} soru':rate>=.8?'İyi · %${(rate*100).round()}':rate>=.6?'Orta · %${(rate*100).round()}':'Geliştirilmeli · %${(rate*100).round()}';
     final color=!enough?c.outline:(rate??0)>=.8?Colors.teal:(rate??0)>=.6?Colors.orange:Colors.redAccent;
     return Padding(padding:const EdgeInsets.symmetric(vertical:9),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Row(children:[Expanded(child:Text(skillLabels[i],style:t.titleSmall)),Text(text,style:t.bodySmall)]),const SizedBox(height:7),LinearProgressIndicator(value:rate??0,color:color,minHeight:9,borderRadius:BorderRadius.circular(8))]));
   }
   final first=days.isEmpty?today:(days.toList()..sort()).first;
   final span=period==0?math.max(1,today.difference(first).inDays+1):period;
   final buckets=math.min(span,period==7?7:10);
   final bins=List.generate(buckets,(_)=><int>{});
   for(final r in filtered){final age=today.difference(rowDay(r)).inDays;final index=((span-1-age)*buckets~/span).clamp(0,buckets-1).toInt();bins[index].add(r['wordId'] as int);}
   DateTime bucketStart(int i)=>today.subtract(Duration(days:span-1-((i*span+buckets-1)~/buckets)));
   DateTime bucketEnd(int i)=>today.subtract(Duration(days:span-((i+1)*span+buckets-1)~/buckets));
   String bucketLabel(int i)=>span==buckets?fullDate(bucketStart(i)):'${fullDate(bucketStart(i))} – ${fullDate(bucketEnd(i))}';
   final peak=bins.fold<int>(1,(n,b)=>math.max(n,b.length));
   final monthStart=DateTime.utc(today.year,today.month,1);
   final monthLength=DateTime.utc(today.year,today.month+1,0).day;
   final offset=monthStart.weekday-1;
   return Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:680),child:RefreshIndicator(onRefresh:refresh,child:ListView(physics:const AlwaysScrollableScrollPhysics(),padding:const EdgeInsets.all(16),children:[
     Row(children:[Expanded(child:Text('İstatistik',style:t.headlineMedium)),IconButton(onPressed:refresh,icon:const Icon(Icons.refresh),tooltip:'Yenile')]),const SizedBox(height:12),
     section('Genel durum',[
       Row(children:[metric('Öğrenilen kelime','$mastered',Icons.check_circle_outline),metric('Çözülen soru','${quizzes.length}',Icons.quiz_outlined)]),
       Row(children:[metric('Başarı oranı',quizzes.isEmpty?'—':'%${(100*correct/quizzes.length).round()}',Icons.track_changes),metric('Çalışma serisi','$streak gün',Icons.local_fire_department_outlined)]),
       const SizedBox(height:8),Text('${tracked.length} farklı kelime çalıştın. ${quizzes.length-correct} yanlış, $correct doğru cevap verdin.')]),
     section('Becerilerin',[
       for(int i=0;i<rates.length;i++)skill(i),
       const Text('Tüm çalışmaların. Değerlendirme için en az 5 cevap gerekir.',style:TextStyle(fontSize:12)),
       const SizedBox(height:12),Row(children:[Icon(Icons.lightbulb_outline,color:c.primary),const SizedBox(width:8),Expanded(child:Text('Sana öneri',style:t.titleMedium))]),const SizedBox(height:8),
       Text(measured.isEmpty?'Farklı becerilerde biraz daha çalış, öneriler burada görünsün.':rates[measured.first]!<.8?'${skillLabels[measured.first]} çalışmasına biraz daha ağırlık verebilirsin.':'Farklı becerilerde düzenli çalışmaya devam et.')]),
     section('Gelişimin',[
       Wrap(spacing:8,children:[for(final item in [(7,'7 gün'),(30,'30 gün'),(0,'Tüm zamanlar')])ChoiceChip(label:Text(item.$2),selected:period==item.$1,onSelected:(_)=>setState(()=>period=item.$1))]),
       Text('${selectedQuiz.length} soru · ${selectedQuiz.isEmpty?'Başarı henüz ölçülmedi':'%${(100*selectedCorrect/selectedQuiz.length).round()} başarı'}'),const SizedBox(height:12),
       Text('Çalışılan kelimeler',style:t.titleSmall),const SizedBox(height:8),
       SizedBox(height:140,child:Row(crossAxisAlignment:CrossAxisAlignment.end,children:[
         for(int i=0;i<buckets;i++)Expanded(child:Padding(padding:const EdgeInsets.symmetric(horizontal:2),child:Column(mainAxisAlignment:MainAxisAlignment.end,children:[
           Text('${bins[i].length}',style:t.bodySmall),const SizedBox(height:3),
           Container(height:85*bins[i].length/peak,decoration:BoxDecoration(color:c.primary,borderRadius:BorderRadius.circular(4))),
           FittedBox(fit:BoxFit.scaleDown,child:Text(shortDate(bucketStart(i)),style:t.bodySmall))
         ])))
       ])),
       const SizedBox(height:10),
       for(int i=0;i<buckets;i++)Padding(padding:const EdgeInsets.symmetric(vertical:5),child:Row(children:[Expanded(child:Text(bucketLabel(i),style:t.bodySmall)),Text('${bins[i].length} kelime')]))]),
     section('Kelime durumun',[
       Row(children:[metric('Öğreniliyor','${tracked.where((w)=>Review.of(w)!.status=="Öğreniliyor").length}',Icons.auto_stories_outlined),metric('Pekiştiriliyor','${tracked.where((w)=>Review.of(w)!.status=="Pekiştiriliyor").length}',Icons.refresh)]),
       Row(children:[metric('Öğrenildi','$mastered',Icons.check_circle_outline),metric('Tekrar bekliyor','${tracked.where((w)=>Review.of(w)!.isDue(DateTime.now())).length}',Icons.schedule)]),
       const Text('Tekrar bekleyen kelimeler diğer durumlara da dahil olabilir.',style:TextStyle(fontSize:12)),
       const SizedBox(height:10),Text('Seviyen: $level',style:t.titleMedium),LevelProgressRow(level:level,progress:progress(level)),const Text('İlerleme, uygulamadaki kelime bilgini gösterir.')]),
     section('Çalışma takvimi',[
       Row(children:[metric('Mevcut seri','$streak gün',Icons.local_fire_department_outlined),metric('En uzun seri','$longest gün',Icons.emoji_events_outlined)]),Text('${today.month}.${today.year}'),const SizedBox(height:8),
       GridView.count(crossAxisCount:7,shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisSpacing:4,mainAxisSpacing:4,children:[
         for(final d in ['Pt','Sa','Ça','Pe','Cu','Ct','Pa'])Center(child:Text(d,style:t.bodySmall)),
         for(int i=0;i<offset;i++)const SizedBox(),
         for(int i=1;i<=monthLength;i++)Container(decoration:BoxDecoration(color:days.contains(DateTime.utc(today.year,today.month,i))?c.primaryContainer:c.surfaceContainerHighest,borderRadius:BorderRadius.circular(6)),child:Center(child:Text('$i',style:TextStyle(color:days.contains(DateTime.utc(today.year,today.month,i))?c.onPrimaryContainer:c.onSurfaceVariant))))]),
       const SizedBox(height:8),const Text('Renkli günler, kayıtlı çalışma etkinliği olan günlerdir.')]),
   ]))));
 }
}
