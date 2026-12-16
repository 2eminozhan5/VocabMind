import '../services/accounts.dart';
import 'practice.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/word.dart';

class SmartStudy {
  static final _credit=<int,List<double>>{};
  static final _history = <int,List<bool>>{};
  static final _recent = <(int,bool)>[];

  static Future<void> load() async {
    final rows = await SharedPreferencesAsync().getStringList(Accounts.scoped('vocabmind.quiz.v1'));
    Practice.last.clear();
    final cards = await SharedPreferencesAsync().getStringList(Accounts.scoped('vocabmind.cards.v1'));
    for (final raw in cards ?? const <String>[]) {
      try {
        final row = jsonDecode(raw);
        if (row is Map && row['wordId'] is int && row['time'] is int) {
          Practice.visit(row['wordId'] as int,row['time'] as int);
        }
      } on FormatException { continue; }
    }
    _history.clear();_credit.clear();
    _recent.clear();
    for (final raw in rows ?? const <String>[]) {
      try {
        final row = jsonDecode(raw);
        if (row is Map && row['wordId'] is int && row['correct'] is bool) {
          record(row['wordId'] as int, row['correct'] as bool, credit:(row['credit'] as num?)?.toDouble(),time: row['time'] as int?);
        }
      } on FormatException {
        continue;
      }
    }
  }

  static void record(int id, bool ok, {int? time,double? credit}) {
    if (time != null) Practice.visit(id,time);
    final hits = _history.putIfAbsent(id, () => <bool>[]);
    hits.add(ok);
    final points=_credit.putIfAbsent(id,()=>[]);
    points.add(credit??(ok?1.0:0.0));
    if(points.length>10)points.removeAt(0);
    if (hits.length > 10) hits.removeAt(0);
    _recent.add((id,ok));
  }

  static int errors(Word w) => w.wrongCount +
      (_history[w.id]?.where((v) => !v).length ?? 0);

  static int attempts(Word w) => w.correctCount + w.wrongCount +
      (_history[w.id]?.length ?? 0);

  static int score(Word w) {
    final n = attempts(w);
    if (n == 0) return 0;
    final earned=w.correctCount+(_credit[w.id]?.fold<double>(0,(a,b)=>a+b)??0);
    final percent = (100 * earned / n).round();
    return percent.clamp(0, n == 1 ? 60 : n == 2 ? 85 : 100).toInt();
  }

  static bool weak(Word w) => errors(w) > 0 && score(w) < 70;

  static String status(Word w) {
    if (attempts(w) == 0) return 'Henüz puan yok';
    final n = score(w);
    final label = n < 40 ? 'Zayıf' : n < 70 ? 'Gelişiyor' : n < 90 ? 'İyi' : 'Öğrenildi';
    return '$label · $n/100';
  }

  static List<Word> choose(List<Word> candidates, {required bool onlyWeak}) {
    final pool = List<Word>.of(candidates)..shuffle();
    final result = <Word>[];
    final used = <int>{};
    void take(Iterable<Word> source, int limit) {
      for (final w in source) {
        if (limit <= 0 || result.length >= 10) break;
        if (used.add(w.id)) {
          result.add(w);
          limit--;
        }
      }
    }
    final difficult = pool.where(weak).toList()..sort((a,b) {
      final diff = errors(b).compareTo(errors(a));
      return diff != 0 ? diff : score(a).compareTo(score(b));
    });
    take(difficult, onlyWeak ? 10 : 4);
    if (!onlyWeak) {
      take(pool.where((w) => w.needsReview),3);
      take(pool.where((w) => attempts(w) == 0 && w.nextReview == null),2);
      take(pool.where((w) => score(w) >= 90),1);
      take(difficult,10);
      take(pool.where((w) => w.needsReview),10);
      take(pool,10);
    }
    return result..shuffle();
  }

  static String advice(List<Word> words) {
    const levels = ['A1','A2','B1','B2'];
    final byId = {for (final w in words) w.id:w.level};
    final lines = <String>[];
    final weakCount = words.where(weak).length;
    if (weakCount > 0) {
      lines.add('Quiz bölümünde zorlandığın $weakCount kelimeyle çalışabilirsin.');
    }
    final recent = _recent.reversed.where((r) => byId.containsKey(r.$1)).take(20).toList();
    var lowest = 0.7;
    String focus = '';
    for (final level in levels) {
      final sample = recent.where((r) => byId[r.$1] == level).toList();
      if (sample.length < 5) continue;
      final right = sample.where((r) => r.$2).length;
      if (right/sample.length < lowest) {
        lowest = right/sample.length;
        focus = 'Son ${recent.length} yanıtta $level düzeyinde ${sample.length} sorudan $right tanesi doğru. Bugün $level kartlarını tekrarla.';
      }
    }
    if (focus.isNotEmpty) lines.add(focus);
    if (focus.isEmpty) {
      for (var i = levels.length-2; i >= 0; i--) {
        final sample = _recent.reversed.where((r) => byId[r.$1] == levels[i]).take(20).toList();
        if (sample.length < 20 || sample.map((r) => r.$1).toSet().length < 10) continue;
        final hits = sample.where((r) => r.$2).length;
        if (hits >= 17 && byId.containsValue(levels[i+1])) {
          lines.add('${levels[i]} düzeyinde son 20 soruda $hits doğru yaptın. ${levels[i+1]} seviyesini deneyebilirsin.');
          break;
        }
      }
    }
    if (lines.isEmpty) {
      final due = words.where((w) => w.needsReview).length;
      return due > 0 ? 'Kartlarda “Tekrar zamanı gelenler” seçeneğini açıp $due kelimeyi çalış.' :
          'Akıllı testi çöz. Yanıtların sonraki testin kelimelerini belirleyecek.';
    }
    return lines.join('\n');
  }
}
