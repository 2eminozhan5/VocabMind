import '../models/word.dart';
import 'quiz_round.dart';

class DailyExam {
  static List<Word> questions(Iterable<Word> bank, Iterable<int> ids) {
    final allowed = ids.toSet();
    final unique = <String,Word>{};
    for(final w in bank) {
      if(!allowed.contains(w.id)) continue;
      unique.putIfAbsent(QuizRound.normalize(w.english),()=>w);
    }
    return unique.values.toList()..shuffle();
  }

  static List<String> distractors(Word w,List<Word> group,List<Word> bank) {
    final accepted=QuizRound.validAnswers(w,0,bank);
    final other=<String,String>{};
    for(final source in [group,bank]){
      final items=source.toList()..shuffle();
      for(final item in items){
        final key=QuizRound.normalize(item.turkish);
        if(key.isEmpty || accepted.containsKey(key))continue;
        other[key]=item.turkish;
        if(other.length==3)return other.values.toList();
      }
    }
    return other.values.toList();
  }
}
