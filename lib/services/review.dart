import 'dart:convert';
import '../models/word.dart';
import 'accounts.dart';
import 'practice.dart';
import '../data/word_details.dart';

/// A replayable, account-scoped model. Old quiz and card history is retained.
/// Mode -2 = exposure, -1 = self-rated card; 0..5 = quiz skills.
class ReviewEvent {
  final int id, mode;
  final DateTime time;
  final double? credit;
  const ReviewEvent(this.id, this.mode, this.time, this.credit);
}
class SkillHistory {
  int correct=0, wrong=0;
  int get total=>correct+wrong;
  double get ratio=>total==0?0:correct/total;
}
class ReviewMemory {
  static const intervals=[0,1,3,7,14,30,60,90];
  static const weights=[5,5,10,8,8,6];
  int correct=0, wrong=0, encounters=0, stage=0, score=0;
  int _earnedToday=0;
  String? _scoreDay, _advanceDay;
  DateTime? last, due;
  final skills=<int,SkillHistory>{};
  static String day(DateTime t)=>'${t.year}-${t.month}-${t.day}';
  void apply(ReviewEvent e){
    final stamp=day(e.time);
    encounters++;
    last=e.time;
    if(_scoreDay!=stamp){_scoreDay=stamp;_earnedToday=0;}
    due??=e.time.add(const Duration(minutes:10));
    if(e.credit==null)return; // seeing a word does not prove recall
    final isCorrect=e.credit==1;
    final uncertain=e.mode==-1&&e.credit==0.5;
    if(!uncertain){
      final skill=skills.putIfAbsent(e.mode,SkillHistory.new);
      if(isCorrect){correct++;skill.correct++;}else{wrong++;skill.wrong++;}
    }
    if(isCorrect){
      final weight=e.mode<0?2:weights[e.mode];
      final award=weight.clamp(0,10-_earnedToday).toInt();
      _earnedToday+=award;
      score=(score+award).clamp(0,100).toInt();
      // Self-reported recognition alone must not advance long-term intervals.
      if(e.mode>=0&&_advanceDay!=stamp&&(stage==0||isDue(e.time))){
        _advanceDay=stamp;
        stage=(stage+1).clamp(0,7).toInt();
        due=e.time.add(Duration(days:intervals[stage]));
      }else if(due==null||!due!.isAfter(e.time)){
        due=e.time.add(stage==0?const Duration(hours:1):Duration(days:intervals[stage]));
      }
    }else if(uncertain){
      due=e.time.add(const Duration(hours:1));
    }else{
      score=(score-(e.credit!>0?3:8)).clamp(0,100).toInt();
      stage=(stage-1).clamp(0,7).toInt();
      // A later correct answer on this day cannot erase the lapse by levelling up.
      _advanceDay=stamp;
      due=e.time.add(const Duration(minutes:10));
    }
  }
  bool isDue(DateTime now)=>due!=null&&!due!.isAfter(now);
  bool get weak=>wrong>0&&(score<70||skills.values.any((s)=>s.wrong>0&&s.ratio<0.7));
  bool get mastered=>score>=90&&stage>=3&&skills.entries.any((s)=>s.key>=0&&s.value.correct>0);
  int risk(DateTime now){
    if(due==null||last==null)return 0;
    if(isDue(now))return score<60||now.difference(due!).inDays>=2?2:1;
    return 0;
  }
  String get status=>mastered?'Öğrenildi':score>=50?'Pekiştiriliyor':'Öğreniliyor';
  int recommendedMode(Word w){
    final eligible=[0,1,2,4,if(examplesFor(w).any((e)=>Practice.blank(e.$1,w.english)!=null))3,if(examplesFor(w).isNotEmpty)5];
    // First address observed weaknesses, then collect evidence in untested skills.
    final weakModes=eligible.where((m)=>skills[m]!=null&&skills[m]!.wrong>0&&skills[m]!.ratio<0.8).toList()
      ..sort((a,b)=>skills[a]!.ratio.compareTo(skills[b]!.ratio));
    if(weakModes.isNotEmpty)return weakModes.first;
    if(score<20)return 0;
    final ordered=[2,4,5,3,1,0].where(eligible.contains).toList();
    ordered.sort((a,b)=>(skills[a]?.total??0).compareTo(skills[b]?.total??0));
    return ordered.first;
  }
}
class Review {
  static final _mem=<int,ReviewMemory>{};
  static Object? _storage;
  static String? _account;
  static bool get ready=>identical(_storage,Accounts.prefs)&&_account==Accounts.current?['id'];
  static ReviewMemory? of(Word w)=>ready?_mem[w.id]:null;
  static List<Word> tracked(Iterable<Word> bank)=>bank.where((w)=>of(w)!=null).toList();
  static String get exposureKey=>Accounts.scoped('vocabmind.exposure.v1');
  static Future<void> expose(int id)async{
    final raw=await Accounts.prefs.getString(exposureKey);
    final rows=raw==null?<dynamic>[]:List<dynamic>.from(jsonDecode(raw) as List);
    rows.add({'wordId':id,'time':DateTime.now().millisecondsSinceEpoch});
    await Accounts.prefs.setString(exposureKey,jsonEncode(rows));
  }
  static Map<int,ReviewMemory> build(Iterable<ReviewEvent> events){
    final ordered=events.toList()..sort((a,b)=>a.time.compareTo(b.time));
    final result=<int,ReviewMemory>{};
    for(final event in ordered){result.putIfAbsent(event.id,ReviewMemory.new).apply(event);}
    return result;
  }
  static Future<void> load(Iterable<Word> bank,{Map<String,dynamic> course=const {}})async{
    final events=<ReviewEvent>[];
    final ratedCards=<int,List<int>>{};
    void row(dynamic data,int kind){
      if(data is! Map||data['wordId'] is! int||data['time'] is! int)return;
      final id=data['wordId'] as int;
      final time=DateTime.fromMillisecondsSinceEpoch(data['time'] as int);
      if(kind==-2){events.add(ReviewEvent(id,-2,time,null));return;}
      if(kind==-1){
        final rating=data['rating'];
        if(rating is int&&rating>=0&&rating<=2){
          final counts=ratedCards.putIfAbsent(id,()=>[0,0]);
          if(rating==2)counts[0]++;if(rating==0)counts[1]++;
          events.add(ReviewEvent(id,-1,time,rating/2));
        }else{events.add(ReviewEvent(id,-2,time,null));}
        return;
      }
      if(data['correct'] is! bool)return;
      final rawMode=data['mode'];
      final mode=rawMode is int&&rawMode>=0&&rawMode<=5?rawMode:0;
      final value=data['credit'];
      final credit=data['correct']==true?1.0:value is num?value.toDouble().clamp(0.0,0.99).toDouble():0.0;
      events.add(ReviewEvent(id,mode,time,credit));
    }
    for(final (name,kind) in [('quiz',0),('cards',-1)]){
      final rows=await Accounts.prefs.getStringList(Accounts.scoped('vocabmind.$name.v1'))??<String>[];
      for(final raw in rows){try{row(jsonDecode(raw),kind);}on FormatException{continue;}}
    }
    final raw=await Accounts.prefs.getString(exposureKey);
    if(raw!=null){try{final rows=jsonDecode(raw);if(rows is List){for(final item in rows){row(item,-2);}}}on FormatException{/* keep other history */}}
    // Import historical course exposure only when no equivalent event exists.
    final seen=events.map((e)=>e.id).toSet();
    for(final w in bank){
      if(seen.contains(w.id))continue;
      final dates=course['d${w.id}'];
      final day=course['day'];
      final intro=course['intro'];
      final stamp=dates is List&&dates.isNotEmpty?dates.last:day is String&&intro is List&&intro.contains(w.id)?day:null;
      final date=stamp is String?DateTime.tryParse(stamp):null;
      if(date!=null)events.add(ReviewEvent(w.id,-2,date,null));
    }
    final result=build(events);
    // Legacy cards lacked a per-answer rating. Keep their known aggregate counts
    // without inventing dates, skill evidence or spaced-repetition successes.
    for(final w in bank){
      final rated=ratedCards[w.id]??[0,0];
      final c=(w.correctCount-rated[0]).clamp(0,w.correctCount).toInt();
      final x=(w.wrongCount-rated[1]).clamp(0,w.wrongCount).toInt();
      if(c+x==0&&w.nextReview==null)continue;
      final m=result.putIfAbsent(w.id,ReviewMemory.new);
      m.correct+=c;m.wrong+=x;
      m.encounters=m.encounters<c+x?c+x:m.encounters;
      if(c+x>0){final skill=m.skills.putIfAbsent(-1,SkillHistory.new);skill.correct+=c;skill.wrong+=x;}
      m.due??=w.nextReview??DateTime.now();
    }
    _mem..clear()..addAll(result);
    _storage=Accounts.prefs;_account=Accounts.current?['id'] as String?;
  }
  static List<Word> select(Iterable<Word> bank,DateTime now,{int limit=10,bool dueOnly=true}){
    final pool=tracked(bank).where((w)=>!dueOnly||of(w)!.isDue(now)).toList();
    pool.sort((a,b){
      final x=of(a)!,y=of(b)!;
      final due=(y.isDue(now)?1:0).compareTo(x.isDue(now)?1:0);if(due!=0)return due;
      final risk=y.risk(now).compareTo(x.risk(now));if(risk!=0)return risk;
      final score=x.score.compareTo(y.score);if(score!=0)return score;
      final date=(x.due??now).compareTo(y.due??now);return date!=0?date:a.id.compareTo(b.id);
    });
    return pool.take(limit).toList();
  }
  /// Review sessions never backfill with unstudied or not-yet-due words.
  static List<Word> scheduled(Iterable<Word> bank,DateTime now,{Iterable<int> reserved=const [],int limit=30}) {
    final blocked=reserved.toSet();
    return select(bank.where((w)=>!blocked.contains(w.id)),now,limit:limit);
  }
  static String skillName(int mode)=>switch(mode){-1=>'Kelime kartı',0=>'Anlam',1=>'Hatırlama',2=>'Yazma',3=>'Boşluk doldurma',4=>'Dinleme',5=>'Okuma',_=>'Tanıtım'};
}
