import 'dart:convert';
import '../data/word_data.dart';
import '../models/word.dart';
import 'accounts.dart';
import 'profile.dart';
import 'smart_study.dart';
import 'practice.dart';
import 'quiz_round.dart';
import 'review.dart';

class Course {
 static String get key=>Accounts.scoped('vocabmind.course.v1');
 static Map<String,dynamic> data={};
 static String get introKey=>Accounts.scoped('vocabmind.lesson.v1');
 static String get day=>DateTime.now().toIso8601String().substring(0,10);
 static int quota(int n)=>n==20?8:(n/3).round().clamp(1,n).toInt();
 static List<int> ids(String k)=>List<int>.from(data[k]??[]);
 static List<Word> words(Iterable<int> list){
 final byId={for(final w in wordBank)w.id:w};
 return [for(final id in list)if(byId[id]!=null)byId[id]!];
 }
 static Future<void> load()async{data=jsonDecode(await Accounts.prefs.getString(key)??'{}') as Map<String,dynamic>;}
 static Future<void> put(Map<String,dynamic> changes)async{
 Accounts.writes++;
 try{
 final next={...data,...changes};
 await Accounts.prefs.setString(key,jsonEncode(next));data=next;
 }finally{Accounts.writes--;}
 }
 // Ders ilerlemesini quiz geçmişine karıştırmadan ayrı bir kayıtta sakla.
 static Future<Set<int>> savedIntro() async {
   final raw=await Accounts.prefs.getString(introKey);
   if(raw==null)return <int>{};
   try {
     final record=jsonDecode(raw);
     if(record is! Map || record['day']!=data['day'] || record['level']!=data['planLevel'])return <int>{};
     final seen=record['ids'];
     if(seen is! List)return <int>{};
     return seen.whereType<int>().where(ids('new').contains).toSet();
   } on FormatException {return <int>{};}
 }
 static Future<void> recordIntro(int id) async {
   if(data['day']!=day || !ids('new').contains(id))throw StateError('Ders planı değişti');
   final previous={...await savedIntro(),...ids('intro')};
   final seen={...previous,id};
   await Accounts.prefs.setString(introKey,jsonEncode({'day':day,'level':data['planLevel'],'ids':seen.toList()}));
   await put({'intro':seen.toList()});
   if(!previous.contains(id))await Review.expose(id);
 }
 // Quiz ve ders geçmişinden ani kapanış sonrası günlük durumu onar.
 static Future<void> reloadToday() async {
   await load();
   if(data['day']!=day || ids('plan').isEmpty)return;
   final plan=words(ids('plan')).map((w)=>w.id).toSet();
   final done=ids('done').where(plan.contains).toSet();
   final intro={...ids('intro'),...await savedIntro()};
   final log=Map<String,dynamic>.from(data['dailyLog']??{});
   final examLog=Map<String,dynamic>.from(data['examLog']??{});
   final retry=ids('retry').where(plan.contains).toSet();
   final resolved=ids('retryResolved').toSet();
   final updates=<String,dynamic>{};
   final rows=await Accounts.prefs.getStringList(Accounts.scoped('vocabmind.quiz.v1'))??<String>[];
   for(final raw in rows){
     try {
       final row=jsonDecode(raw);
       if(row is! Map || row['time'] is! int || row['wordId'] is! int || !plan.contains(row['wordId']))continue;
       if(DateTime.fromMillisecondsSinceEpoch(row['time'] as int).toIso8601String().substring(0,10)!=day)continue;
       final id=row['wordId'] as int;
       final entry=[row['given']??'—',row['credit']??(row['correct']==true?1:0)];
       if(row['kind']=='daily'){
         if(!done.contains(id) && !log.containsKey('$id') && !resolved.contains(id) && entry[1]!=1 && data['exam']!=true)retry.add(id);
         done.add(id);
         log['$id']=entry;
         if(!dates(id).contains(day))updates['d$id']=[...dates(id),day];
       }else if(row['kind']=='exam'){
         examLog['$id']=entry;
       }
     } on FormatException { continue; }
   }
   intro.addAll(ids('new').where(done.contains));
   final days=List<String>.from(data['days']??[]);
   if(done.isNotEmpty || examLog.isNotEmpty){updates['days']={...days,day}.toList();}
   updates.addAll({'done':done.toList(),'intro':intro.toList(),'dailyLog':log,
     'retry':retry.toList(),'examLog':examLog});
   if(plan.isNotEmpty && plan.every((id)=>examLog.containsKey('$id'))){
     updates.addAll({'exam':true,'retry':<int>[],
       's$day':[for(final id in plan)examLog['$id'][1]==1?1:0], 'grade$day':data['planLevel']});
   }
   updates.removeWhere((k,v)=>jsonEncode(data[k])==jsonEncode(v));
   if(updates.isNotEmpty)await put(updates);
 }
 static List<Word> get unseen=>words(ids('new')).where((w)=>!ids('intro').contains(w.id)&&!ids('done').contains(w.id)).toList();
 static List<Word> get remaining=>words(ids('plan')).where((w)=>!ids('done').contains(w.id)).toList();
 static int get examCount => words(ids('plan')).where((w)=>(data['examLog'] as Map?)?.containsKey('${w.id}')==true).length;
 static String get stage {
   if(words(ids('plan')).isEmpty)return 'path';
   if(data['exam']==true)return 'complete';
   if(unseen.isNotEmpty)return 'teach';
   if(remaining.isNotEmpty||words(ids('retry')).isNotEmpty)return 'daily';
   return 'exam';
 }
 static int focus(Profile p)=>switch(p.purpose){
   'Günlük konuşma'=>2,'İş hayatı'=>3,'Akademik eğitim'=>4,_=>0,
 };
 static List<int> order(Profile p){
   final slots=tracks[Profile.levels.indexOf(p.level)];
   final f=focus(p);
   return [for(final i in (f==0?[0,2,1,3,4]:[f,0,1,2,3,4]).toSet())slots[i]];
 }
 static List<Word> levelWords(Profile p)=>wordBank.where((w)=>w.level==p.level&&activeUnits.contains(unitOf(w.id))).toList();
 static Future<void> markPractice(Word w,{required bool weak}) async {
   await put({'d${w.id}':{...dates(w.id),day}.toList(),'weak${w.id}':weak});
 }
 static List<Word> freshWords(Profile p,int count){
   final slots=tracks[Profile.levels.indexOf(p.level)];
   final passed=ids('passed').toSet();
   final pools=[for(final u in slots) unit(u).where((w)=>
     (!passed.contains(u)||addedUnits35.containsKey(w.id))&&dates(w.id).isEmpty&&Review.of(w)==null&&w.level==p.level).toList()];
   if(p.level=='A1'){
     const priority=['office','bank','shop','market','hotel','restaurant','hospital','airport','station','city'];
     int rank(Word w){final i=priority.indexOf(w.english);return i<0?100+w.id:i;}
     pools[3].sort((a,b)=>rank(a).compareTo(rank(b)));
   }
   final f=focus(p);
   final result=<Word>[];
   final prior=slots.map((u)=>unit(u).where((w)=>dates(w.id).isNotEmpty).length).fold<int>(0,(a,b)=>a+b);
   for(int i=0;i<count;i++){
     final first=pools[0].isNotEmpty?0:1;
     final preferred=f==0 ? [first,2,3,4][(prior+i)%4]
       : [f,first,f,first,f][(i+(count==1?prior:0))%5];
     final pick=[preferred,if(f>0)f,0,1,2,3,4].firstWhere((j)=>pools[j].isNotEmpty,orElse:()=>-1);
     if(pick<0)break;
     result.add(pools[pick].removeAt(0));
   }
   return result;
 }
 static String advice(Profile p)=>switch(focus(p)){
   2=>'Bugünkü kelimelerle günlük bir diyalog kur.',
   3=>'Yeni kelimelerle iş arkadaşına kısa bir mesaj yaz.',
   4=>'Bir ders konusunu bugünkü kelimelerle özetle.',
   _=>'İki farklı konudan birer kelime seçip aynı cümlede kullan.',
 };
 static List<Word> unit(int u)=>wordBank.where((w)=>unitOf(w.id)==u).toList();
 static int current(Profile p)=>order(p).firstWhere((u)=>!ids('passed').contains(u)&&unit(u).isNotEmpty,orElse:()=>-1);
 static List<String> dates(int id)=>List<String>.from(data['d$id']??[]);
 static int get streak{
 var d=DateTime.parse(day).toUtc();
 final days=List<String>.from(data['days']??[]).toSet();
 String stamp()=>d.toLocal().toIso8601String().substring(0,10);
 if(!days.contains(stamp()))d=d.subtract(const Duration(days:1));
 int n=0;while(days.contains(stamp())){n++;d=d.subtract(const Duration(days:1));}return n;
 }
 static int interval(int score)=>score<50?1:score<70?3:score<90?7:15;
 static DateTime? due(Word w){
 final shared=Review.of(w)?.due;if(shared!=null)return shared;
 final ds=dates(w.id);if(ds.isEmpty)return w.nextReview;
 final last=DateTime.parse(ds.last);
 final recent=ds.length>=3&&last.difference(DateTime.parse(ds[ds.length-3])).inDays==2;
 final gap=data['weak${w.id}']==true||ds.length<3?1:interval(SmartStudy.score(w));
 return last.add(Duration(days:recent&&gap==1?2:gap));
 }
 static Future<void> plan(Profile p,int goal)async{
 if(data['day']==day&&data['planLevel']==p.level&&words(ids('plan')).isNotEmpty&&
 (ids('done').isNotEmpty||ids('intro').isNotEmpty||data['catalog']==30&&data['goal']==goal&&data['purpose']==p.purpose&&data['newLimit']==p.newWords&&data['repeatLimit']==p.repeatWords))return;
 final newLimit=p.newWords??quota(goal);
 final repeatLimit=p.repeatWords??(goal-newLimit);
 final fresh=freshWords(p,newLimit);
 int priority(Word w)=> (data['weak${w.id}']==true?-500:0)+(SmartStudy.weak(w)?-200:0)+SmartStudy.score(w)-30*Practice.risk(w,SmartStudy.score(w));
 final review=wordBank.where((w)=>activeUnits.contains(unitOf(w.id))&&(dates(w.id).isNotEmpty||Review.of(w)!=null)&&w.level==p.level&&due(w)!=null&&!due(w)!.isAfter(DateTime.now())).toList()..sort((a,b)=>priority(a).compareTo(priority(b)));
 final list=[...fresh,...review.where((w)=>!fresh.any((f)=>f.id==w.id)).take(repeatLimit)];
 await put({'catalog':30,'day':day,'goal':goal,'newLimit':p.newWords,'repeatLimit':p.repeatWords,'purpose':p.purpose,'examLog':{},'dailyLog':{},'second':[],'planLevel':p.level,'plan':list.map((w)=>w.id).toList(),'new':fresh.map((w)=>w.id).toList(),'done':[],'exam':false,'intro':[],'retry':[],'retryResolved':[]});
 final seen=await savedIntro();
 if(seen.isNotEmpty)await put({'intro':seen.toList()});
 }
 static Future<void> answer(Word w,double credit,int mode,String value,String kind,{int? elapsedSeconds})async{
 final now=DateTime.now();
 final k=Accounts.scoped('vocabmind.quiz.v1');
 final history=List<String>.of(await Accounts.prefs.getStringList(k)??[]);
 final row={'wordId':w.id,'english':w.english,'turkish':w.turkish,'prompt':QuizRound.prompt(w,mode),'answer':QuizRound.answer(w,mode),'given':value,'mode':mode,'correct':credit==1,'credit':credit,'time':now.millisecondsSinceEpoch,'kind':kind,if(elapsedSeconds!=null)'elapsedSeconds':elapsedSeconds};
 history.add(jsonEncode(row));
 await Accounts.prefs.setStringList(k,history);
 SmartStudy.record(w.id,credit==1,credit:credit,time:now.millisecondsSinceEpoch);
 final days=List<String>.from(data['days']??[]);
 final change=<String,dynamic>{'days':{...days,day}.toList(),'weak${w.id}':credit<1};
 if(kind!='exam')change['d${w.id}']={...dates(w.id),day}.toList();
 if(kind=='daily'){
 final dailyLog=Map<String,dynamic>.from(data['dailyLog']??{});
 dailyLog[w.id.toString()]=[value,credit];
 change['dailyLog']=dailyLog;
 change['done']={...ids('done'),w.id}.toList();
 change['retry']={...ids('retry'),if(credit<1)w.id}.toList();
 }
 if(kind=='exam'){
 final log=Map<String,dynamic>.from(data['examLog']??{});
 log[w.id.toString()]=[value,credit];change['examLog']=log;
 if(words(ids('plan')).every((word)=>log.containsKey(word.id.toString()))){
 change['s$day']=[for(final entry in log.values)if(entry[1]==1)1 else 0];
 change['grade$day']=data['planLevel'];
 change['exam']=true;
 }
 }
 await put(change);
 }
 static String? suggestion(Profile p){
 final days=data.keys.where((k)=>RegExp(r'^s\d{4}-').hasMatch(k)&&data['grade${k.substring(1)}']==p.level).toList()..sort();
 if(days.length<3)return null;
 final scores=days.reversed.take(3).expand((k)=>ids(k)).toList();
 if(scores.length<15)return null;
 final rate=scores.where((i)=>i==1).length/scores.length;
 final i=Profile.levels.indexOf(p.level);
 return rate>=.9&&i<3?Profile.levels[i+1]:rate<.5&&i>0?Profile.levels[i-1]:null;
 }
 static double grade(String input,String answer,{bool synonyms=true}){
 String norm(String s)=>s.toLowerCase().trim().replaceAll(RegExp(r'\s+'),' ');
 final a=norm(input),b=norm(answer);
 if(a==b)return 1;
 if(synonyms){
 for(final set in [['begin','start'],['bike','bicycle'],['film','movie'],['buy','purchase'],['reply','respond'],['big','large'],['sofa','couch']]){
 if(set.contains(a)&&set.contains(b))return 1;
 }
 for(final set in [['look','see','watch'],['job','work'],['house','home'],['listen','hear']]){
 if(set.contains(a)&&set.contains(b))return .5;
 }
 }
 if(b.length<5||a.length<4||(a.length-b.length).abs()>1||wordBank.any((w)=>norm(w.english)==a))return 0;
 var prev=List.generate(b.length+1,(i)=>i);
 for(int i=1;i<=a.length;i++){
 final next=[i];
 for(int j=1;j<=b.length;j++){
 next.add([prev[j]+1,next.last+1,prev[j-1]+(a[i-1]==b[j-1]?0:1)].reduce((x,y)=>x<y?x:y));
 }prev=next;}
 return prev.last==1 ? .7 : 0;
 }
}
