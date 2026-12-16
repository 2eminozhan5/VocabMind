import '../services/accounts.dart';
import '../services/course.dart';
import '../services/review.dart';
import '../widgets/pronunciation_button.dart';
import '../services/practice.dart';
import '../theme/app_theme.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import '../data/word_data.dart';
import '../models/word.dart';
import '../services/word_store.dart';

class CardsScreen extends StatefulWidget {
  final bool active;
  final bool spiral;
  final List<int>? plannedIds;
  const CardsScreen({super.key, required this.active, this.plannedIds, this.spiral = false});

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  String level = 'Tümü';
  bool favorites = false, due = false, started = false;
  bool back = false, saving = false;
  final pending = <int>[];
  final scores = [0, 0, 0];
  String? error;

  final openedOn = DateTime.now();
  bool get isPlan => widget.plannedIds != null;

  @override
  void initState() {
    super.initState();
    if (isPlan) {
      pending.addAll(widget.plannedIds!.where((id) => wordBank.any((w) => w.id == id)));
      started = true;
    }
  }

  void finish() {
    if (isPlan) {
      Navigator.of(context).pop();
    } else {
      setState(() => started = false);
    }
  }

  List<Word> get selection => wordBank.where((w) =>
      (level == 'Tümü' || w.level == level) &&
      (!favorites || w.isFavorite) && (!due || (Review.of(w)?.isDue(DateTime.now())??w.needsReview))).toList();

  void start() {
    final list = selection..shuffle();
    // Önce zamanı gelenler, sonra çalışılmamış kartlar.
    int priority(Word w) => (Review.of(w)?.isDue(DateTime.now())??w.needsReview) ? 0 : (Course.due(w) == null ? 1 : 2);
    list.sort((a, b) => priority(a).compareTo(priority(b)));
    if (list.isEmpty) return;
    setState(() {
      pending..clear()..addAll(list.take(10).map((w) => w.id));
      scores.fillRange(0, 3, 0);
      started = true;
      back = false;
      error = null;
    });
  }

  @override
  void didUpdateWidget(CardsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active && !saving) {
      pending.removeWhere((id) => !wordBank.any((w) => w.id == id));
      back = false;
    }
  }

  Future<void> answer(Word w, int rating) async {
    if (widget.spiral && !DateUtils.isSameDay(openedOn, DateTime.now())) {
      finish();
      return;
    }
    if (saving || !back || pending.isEmpty || pending.first != w.id) return;
    final old = Word.fromMap(w.toMap());
    setState(() { saving = true; error = null; });
    if (rating == 2) {
      w.correctAnswer();
    } else if (rating == 0) {
      w.wrongAnswer();
    } else {
      // Kararsız cevap doğru veya yanlış sayılmaz.
      w.nextReview = DateTime.now().add(const Duration(hours: 1));
    }
    Accounts.writes++;
    try {
      await WordStore.save();
      try {
        final prefs = SharedPreferencesAsync();
        final key = Accounts.scoped('vocabmind.cards.v1');
        final log = List<String>.of(await prefs.getStringList(key) ?? <String>[]);
        final stamp = DateTime.now().millisecondsSinceEpoch;
        Practice.visit(w.id,stamp);
        log.add(jsonEncode({'time': stamp, 'wordId': w.id, 'rating': rating,
          if (widget.spiral) 'spiral': true,
          if (widget.spiral && pending.length == 1) 'end': true,
        }));
        await prefs.setStringList(key, log);
        if(!widget.spiral)await Course.markPractice(w,weak:rating!=2);
      } catch (_) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kart kaydedildi ancak tekrar planı güncellenemedi.')));
      }
      if (!mounted) return;
      setState(() {
        pending.removeAt(0);
        scores[rating]++;
        back = false;
        saving = false;
      });
    } catch (_) {
      w.correctCount = old.correctCount;
      w.wrongCount = old.wrongCount;
      w.streak = old.streak;
      w.nextReview = old.nextReview;
      if (mounted) setState(() {
        saving = false;
        error = 'Kaydedilemedi. Cevabını tekrar seç.';
      });
    } finally {
      Accounts.writes--;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final count = scores.reduce((a,b) => a+b);
    final total = count + pending.length;
    final body = <Widget>[];
    if (!WordStore.ready) {
      body.add(const Text('Defter henüz hazır değil. Kelimelerim bölümünü kontrol et.'));
    } else if (!started) {
      final n = selection.length;
      body.addAll([
        Text('Hangi kelimeleri çalışalım?', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 18),
        Wrap(spacing: 8, children: [
          for (final l in ['Tümü','A1','A2','B1','B2'])
            levelChip(context, l, level == l, (_) => setState(() => level = l)),
        ]),
        const SizedBox(height: 16),
        Card(child: SwitchListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Yalnızca favoriler'), value: favorites,
          onChanged: (v) => setState(() => favorites = v))),
        Card(child: SwitchListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Tekrar zamanı gelenler'), value: due,
          onChanged: (v) => setState(() => due = v))),
        const SizedBox(height: 16),
        Text(n == 0 ? 'Bu seçimde kart yok. Filtreleri değiştirebilirsin.'
            : '$n kelime var. Bu turda en fazla 10 kart çalışacaksın.'),
        const SizedBox(height: 18),
        FilledButton.icon(onPressed: n == 0 ? null : start, icon: const Icon(Icons.play_arrow_rounded, size: 19), label: const Text('Tura başla')),
      ]);
    } else if (pending.isEmpty) {
      body.addAll([
        Icon(Icons.check_circle_outline, size: 64, color: colors.primary),
        const SizedBox(height: 16),
        Text('Tur tamamlandı', textAlign: TextAlign.center, style: theme.textTheme.headlineMedium),
        const SizedBox(height: 20),
        Text('Biliyorum: ${scores[2]}    Kararsızım: ${scores[1]}    Bilmiyorum: ${scores[0]}',
          textAlign: TextAlign.center),
        const SizedBox(height: 24),
        FilledButton(onPressed: finish,
          child: Text(isPlan ? 'Geri dön' : 'Kart seçimine dön')),
      ]);
    } else {
      final w = wordBank.firstWhere((item) => item.id == pending.first);
      body.addAll([
        Row(children: [
          Expanded(child: Text('Kart ${count + 1} / $total')),
          TextButton(onPressed: saving ? null : finish,
            child: Text(widget.spiral ? 'Ara ver' : 'Turu bitir')),
        ]),
        LinearProgressIndicator(value: count / total),
        const SizedBox(height: 22),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          color: colors.primaryContainer,
          child: InkWell(
            onTap: saving ? null : () => setState(() => back = !back),
            child: DefaultTextStyle(
              style: TextStyle(color: colors.onPrimaryContainer, fontSize: 16),
              textAlign: TextAlign.center,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
                child: Column(children: [
                  Text([w.level, w.type].where((s) => s.isNotEmpty).join(' · ')),
                  const SizedBox(height: 34),
                  AnimatedSwitcher(duration: const Duration(milliseconds: 220),
                    child: Text(back ? w.turkish : w.english, key: ValueKey(back),
                      style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold))),
                  const SizedBox(height: 18),
                  if (w.example.isNotEmpty) Text(w.example),
                  if (back && w.exampleTranslation.isNotEmpty) Text(w.exampleTranslation),
                  const SizedBox(height: 32),
                  Text(back ? 'İngilizcesini gör' : 'Anlamı görmek için karta dokun'),
                ]),
              ),
            ),
          ),
        ),
        Center(child: PronunciationButton(english: w.english)),
        const SizedBox(height: 20),
        if (error != null) Text(error!, style: TextStyle(color: colors.error)),
        if (saving) const Center(child: CircularProgressIndicator())
        else if (back) ...[
          FilledButton(onPressed: () => answer(w, 2), child: const Text('Biliyorum')),
          OutlinedButton(onPressed: () => answer(w, 1), child: const Text('Kararsızım')),
          TextButton(onPressed: () => answer(w, 0), child: const Text('Bilmiyorum')),
        ],
      ]);
    }
    return PopScope(canPop: !saving, child: Align(alignment: Alignment.topCenter,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 580),
        child: ListView(padding: const EdgeInsets.all(20), children: body))));
  }
}
