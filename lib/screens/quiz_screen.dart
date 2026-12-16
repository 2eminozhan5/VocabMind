import '../services/daily_exam.dart';
import '../services/accounts.dart';
import '../services/practice.dart';
import '../services/quiz_round.dart';
import '../widgets/pronunciation_button.dart';
import '../services/smart_study.dart';
import '../theme/app_theme.dart';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/word_data.dart';
import '../models/word.dart';
import '../services/word_store.dart';

class QuizScreen extends StatefulWidget {
  final List<int>? plannedIds;
  final int initialMode;
  final bool dailyExam;
  const QuizScreen({super.key, required this.active,this.plannedIds,this.initialMode=0,this.dailyExam=false});
  final bool active;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  static const modes = ['İngilizceden Türkçeye', 'Türkçeden İngilizceye', 'İngilizcesini yaz', 'Boşluk doldur', 'Dinle ve yaz'];
  final input = TextEditingController();
  final storage = SharedPreferencesAsync();
  String level = 'Tümü';
  int mode = 0;
  bool favorites = false, busy = false, done = false, retrying = false;
  String? error;
  List<Word> pool = [], questions = [];
  List<String> choices = [];
  final results = <Map<String, dynamic>>[];
  int index = 0;
  final opened = DateTime.now();
  @override
  void initState(){
    super.initState();
    final ids=widget.plannedIds;
    if(ids==null)return;
    mode=widget.initialMode;
    pool=wordBank.map((w)=>Word.fromMap(w.toMap())).toList();
    if(widget.dailyExam){
      mode=0;
      questions=DailyExam.questions(pool,ids);
      if(questions.isNotEmpty)prepare();
      return;
    }
    final byId={for(final w in pool)w.id:w};
    questions=[for(final id in ids) if(byId.containsKey(id)) byId[id]!];
    if(mode==0 && questions.any((w)=>alternatives(w).length<3))mode=2;
    if(questions.isNotEmpty)prepare();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  String keyOf(String s) => QuizRound.normalize(s);
  String prompt(Word w) => QuizRound.prompt(w, mode);
  String answer(Word w) => QuizRound.answer(w, mode);
  List<Word> get selected => wordBank.where((w) =>
    (mode != 3 || Practice.blank(w.example,w.english) != null) &&
    (mode != QuizRound.listeningMode || w.english.trim().isNotEmpty) &&
    (level == 'Tümü' || w.level == level) && (!favorites || w.isFavorite)).toList();

  Map<String, String> valid(Word w) => QuizRound.validAnswers(w, mode, pool);

  List<String> alternatives(Word w) {
    final accepted = valid(w);
    return <String,String>{
      for (final item in pool)
        if (!accepted.containsKey(keyOf(answer(item))))
          keyOf(answer(item)): answer(item)
    }.values.toList();
  }

  void start({bool onlyWeak = false}) {
    // Tur sırasında defter değişse bile sorular sabit kalır.
    pool = wordBank.map((w) => Word.fromMap(w.toMap())).toList();
    final candidates = selected..shuffle();
    final unique = <String, Word>{};
    for (final w in candidates) {
      if (onlyWeak && !SmartStudy.weak(w)) continue;
      if (mode >= 2 || alternatives(w).length >= 3) {
        unique[QuizRound.questionKey(w, mode)] = Word.fromMap(w.toMap());
      }
    }
    setState(() {
      questions = SmartStudy.choose(unique.values.toList(), onlyWeak: onlyWeak);
      index = 0;
      results.clear();
      done = false;
      retrying = false;
      error = null;
      if (questions.isEmpty) {
        error = 'Farklı seçenekler yetersiz. Yazma modunu deneyebilirsin.';
        return;
      }
      prepare();
    });
  }

  void retryWrong() {
    if (busy || !done) return;
    final retry = QuizRound.retryQuestions(questions, results);
    if (retry.isEmpty) return;
    setState(() {
      questions = retry..shuffle();
      index = 0;
      results.clear();
      done = false;
      retrying = true;
      prepare();
    });
  }

  void prepare() {
    input.clear();
    error = null;
    final w = questions[index];
    if (mode >= 2) return;
    if(widget.dailyExam){
      final other=DailyExam.distractors(w,questions,pool);
      choices=[answer(w),...other]..shuffle();
      return;
    }
    final other = alternatives(w)..shuffle();
    choices = [answer(w), ...other.take(3)]..shuffle();
  }

  Future<void> check(String value) async {
    if (busy || results.length > index || value.trim().isEmpty) return;
    if(widget.plannedIds!=null && !DateUtils.isSameDay(opened,DateTime.now())){
      Navigator.pop(context);return;
    }
    FocusScope.of(context).unfocus();
    final w = questions[index];
    final ok = valid(w).containsKey(keyOf(value));
    final row = <String,dynamic>{
      if(!widget.dailyExam && widget.plannedIds!=null && !retrying) 'spiral':true,
      if(!widget.dailyExam && widget.plannedIds!=null && !retrying && index+1==questions.length) 'end':true,
      if(widget.dailyExam) 'dailyExam':true,
      'wordId': w.id, 'english': w.english, 'turkish': w.turkish,
      'prompt': prompt(w), 'answer': answer(w), 'given': value.trim(),
      'correct': ok, 'mode': mode, 'time': DateTime.now().millisecondsSinceEpoch,
    };
    setState(() {busy = true; error = null;});
    Accounts.writes++;
    try {
      final key = Accounts.scoped('vocabmind.quiz.v1');
      final history = List<String>.of(await storage.getStringList(key) ?? <String>[]);
      history.add(jsonEncode(row));
      await storage.setStringList(key, history);
      SmartStudy.record(w.id, ok, time: row['time'] as int);
      if (mounted) setState(() {results.add(row); busy = false;});
    } catch (_) {
      if (mounted) setState(() {busy = false; error = 'Cevap kaydedilemedi. Tekrar dene.';});
    } finally {
      Accounts.writes--;
    }
  }

  void reset() => setState(() {
    questions = [];
    results.clear();
    error = null;
    done = false;
    retrying = false;
    index = 0;
    input.clear();
  });

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    if (!WordStore.ready) return const Center(child: Text('Önce Kelimelerim bölümünü aç.'));
    if(widget.dailyExam && (questions.isEmpty || choices.length<2)){
      return const Center(child:Padding(padding:EdgeInsets.all(24),
        child:Text('Sınav için defterine farklı Türkçe anlamı olan bir kelime daha ekle.')));
    }
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final title = theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold);
    const gap = SizedBox(height: 16);
    final body = <Widget>[];
    if (questions.isEmpty) {
      final n = selected.length;
      final weakCount = selected.where(SmartStudy.weak).length;
      body.addAll([
        Text('Nasıl çalışmak istersin?', style: title), gap,
        for (int i = 0; i < modes.length; i++)
          Card(
            elevation: 0,
            color: mode == i ? colors.primaryContainer : colors.surfaceContainerLow,
            child: ListTile(
              title: Text(modes[i]),
              leading: Icon(i == QuizRound.listeningMode ? Icons.headphones_rounded : i == 3 ? Icons.short_text_rounded : i == 2 ? Icons.keyboard : Icons.translate,
                color: mode == i ? colors.primary : colors.onSurfaceVariant),
              trailing: Icon(mode == i ? Icons.check_circle : Icons.circle_outlined),
              onTap: () => setState(() {mode = i; error = null;}),
            ),
          ),
        gap, Text('Seviye', style: theme.textTheme.titleMedium),
        Wrap(spacing: 8, children: [
          for (final l in ['Tümü','A1','A2','B1','B2'])
            levelChip(context, l, level == l, (_) => setState(() {level = l; error = null;})),
        ]),
        Card(child: SwitchListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)), title: const Text('Yalnızca favoriler'),
          value: favorites, onChanged: (v) => setState(() {favorites = v; error = null;}))),
        Text(n == 0 ? 'Bu seçimde kelime yok.' : '$n kelime arasından en fazla 10 farklı soru.'),
        if (mode == 3) const Text('Örnek cümlede eksik olan İngilizce kelimeyi yaz. Parantezde Türkçe anlamı var.'),
        if (mode == QuizRound.listeningMode) const Text('Hoparlöre dokun, duyduğun İngilizce kelimeyi yaz. İstediğin kadar dinleyebilirsin.'),
        if (mode < 2) const Text('Yanlış seçenekler tüm defterden gelebilir.'),
        gap,
        FilledButton.icon(onPressed: n == 0 ? null : () => start(),
          icon: const Icon(Icons.auto_awesome_rounded, size: 19),
          label: const Text('Akıllı testi başlat')),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: weakCount == 0 ? null : () => start(onlyWeak: true),
          icon: const Icon(Icons.replay_rounded),
          label: Text('Zorlandığım kelimeler ($weakCount)')),
        const SizedBox(height: 10),
        Text(weakCount == 0 ? 'Bu seçimde henüz yanlış yaptığın ve puanı 70’in altında olan kelime yok.'
          : 'Akıllı test zorlandığın kelimelere öncelik verir. İkinci seçenek yalnızca yanlış yaptığın ve puanı 70’in altında olan kelimeleri sorar.',
          style: theme.textTheme.bodySmall),
      ]);
    } else if (done) {
      final wrong = results.where((r) => r['correct'] == false).toList();
      final correct = results.length - wrong.length;
      body.addAll([
        Text(retrying ? 'Tekrar turu sonucu' : widget.dailyExam ? 'Günün sınav sonucu' : 'Test sonucu', style: title), gap,
        Text('%${(100 * correct / results.length).round()}',
          style: theme.textTheme.displayMedium?.copyWith(color: colors.primary)),
        Text('$correct doğru, ${wrong.length} yanlış'), gap,
        if (wrong.isEmpty) const Text('Tüm cevapların doğru!')
        else ...[
          FilledButton.icon(onPressed: retryWrong,
            icon: const Icon(Icons.replay_rounded),
            label: Text('Yanlışları yeniden çöz (${wrong.length})')),
          const SizedBox(height: 10),
          Text('Tekrar turundaki yanıtlar da istatistiklere kaydedilir.',
            style: theme.textTheme.bodySmall),
          gap,
          Text('Tekrar gözden geçir', style: theme.textTheme.titleLarge),
          for (final row in wrong)
            Card(child: ListTile(title: Text('${row["prompt"]} — ${row["answer"]}'),
              subtitle: Text('Senin cevabın: ${row["given"]}'))),
        ],
        gap,
        OutlinedButton(onPressed: widget.plannedIds==null ? reset : ()=>Navigator.pop(context), child: Text(widget.plannedIds==null ? 'Yeni test':'Ana sayfaya dön')),
      ]);
    } else {
      final w = questions[index];
      final checked = results.length > index;
      final correct = checked && results.last['correct'] == true;
      body.addAll([
        Text('${retrying ? 'Tekrar · ' : ''}Soru ${index+1} / ${questions.length}   ·   ${w.level}'),
        gap, LinearProgressIndicator(value: results.length / questions.length), gap,
        Card(elevation: 0, color: colors.primaryContainer,
          child: Padding(padding: const EdgeInsets.all(30),
            child: mode == QuizRound.listeningMode
              ? Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Duyduğun kelimeyi yaz', textAlign: TextAlign.center,
                    style: title?.copyWith(color: colors.onPrimaryContainer)),
                  const SizedBox(height: 12),
                  PronunciationButton(key: ValueKey(w.id), english: w.english),
                  Text('Dinlemek için hoparlöre dokun',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: colors.onPrimaryContainer)),
                ])
              : Text(prompt(w), textAlign: TextAlign.center,
                style: (mode == 3 ? theme.textTheme.titleLarge : title)?.copyWith(color: colors.onPrimaryContainer)))),
        gap,
        if (mode >= 2) ...[
          TextField(controller: input, enabled: !busy && !checked,
            autocorrect: false, enableSuggestions: false,
            decoration: InputDecoration(labelText: mode == QuizRound.listeningMode ? 'Duyduğun kelime' : 'İngilizcesini yaz', border: const OutlineInputBorder()),
            onSubmitted: check),
          if (!checked) FilledButton(onPressed: busy ? null : () => check(input.text),
            child: const Text('Kontrol et')),
        ] else
          for (final choice in choices)
            Padding(padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                onPressed: checked || busy ? null : () => check(choice),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54),
                  disabledForegroundColor: colors.onSurface),
                child: Text(choice))),
        if (busy) const LinearProgressIndicator(),
        if (checked) ...[
          Text(correct ? 'Doğru! ${results.last["given"]}' :
            'Cevabın: ${results.last["given"]}\nDoğru cevap: ${answer(w)}',
            style: TextStyle(color: correct ? colors.primary : colors.error, fontSize: 18)),
          gap,
          FilledButton(onPressed: () => setState(() {
            if (index + 1 == questions.length) {
              done = true;
            } else {
              index++;
              prepare();
            }
          }), child: Text(index + 1 == questions.length ? 'Sonucu gör' : 'Sonraki soru')),
        ],
        TextButton(onPressed: busy ? null : widget.plannedIds==null ? reset : ()=>Navigator.pop(context), child: const Text('Testten çık')),
      ]);
    }
    if (error != null) body.add(Text(error!, style: TextStyle(color: colors.error)));
    return Align(alignment: Alignment.topCenter,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 580),
        child: ListView(padding: const EdgeInsets.all(20), children: body)));
  }
}
