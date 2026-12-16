import '../services/course.dart';
import '../services/accounts.dart';
import '../widgets/translation_fields.dart';
import '../widgets/pronunciation_button.dart';
import '../services/review.dart';
import '../theme/app_theme.dart';
import '../services/word_store.dart';
import 'package:flutter/material.dart';
import '../models/word.dart';
import '../data/word_data.dart';

class WordsScreen extends StatefulWidget {
  const WordsScreen({super.key});

  @override
  State<WordsScreen> createState() => _WordsScreenState();
}

class _WordsScreenState extends State<WordsScreen> {
  late Future<void> loading = WordStore.load();
  bool busy = false;

  Future<void> commitChange(VoidCallback change) async {
    if (busy) return;
    final before = wordBank.map((w) => Word.fromMap(w.toMap())).toList();
    setState(() {
      busy = true;
      change();
    });
    Accounts.writes++;
    try {
      await WordStore.save();
    } catch (_) {
      wordBank..clear()..addAll(before);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kaydedilemedi. Değişiklik geri alındı.')));
      }
    } finally {
      Accounts.writes--;
      if (mounted) setState(() => busy = false);
    }
  }

  int nextWordId() {
    var id = DateTime.now().microsecondsSinceEpoch;
    for (final word in wordBank) {
      if (word.id >= id) id = word.id + 1;
    }
    return id;
  }

  String search = '';
  String filter='Hepsi';
  int topic=-2;
  String stamp(DateTime? d)=>d==null?'—':d.toIso8601String().substring(0,10);
  String level = 'Tümü';
  bool favoritesOnly = false;

  final searchBox = TextEditingController();

  @override
  void dispose() {
    searchBox.dispose();
    super.dispose();
  }

  Future<void> edit([Word? original]) async {
    final form = GlobalKey<FormState>();
    var english = original?.english ?? '';
    var turkish = original?.turkish ?? '';
    var grade = original?.level ?? (level == 'Tümü' ? 'A1' : level);
    var type = original?.type ?? '';
    var example = original?.example ?? '';
    var translation = original?.exampleTranslation ?? '';

    Widget field(String label, String initial, ValueChanged<String> save) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          initialValue: initial,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          onSaved: (value) => save(value!.trim()),
        ),
      );
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(original == null ? 'Yeni kelime' : 'Kelimeyi düzenle'),
        scrollable: true,
        content: SizedBox(
          width: 400,
          child: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TranslationFields(english: english, turkish: turkish,
                validateEnglish: (value) {
                  final v = value?.trim() ?? '';
                  if (v.isEmpty) return 'Bu alanı doldur.';
                  if (wordBank.any((w) => w.id != original?.id &&
                      w.english.toLowerCase() == v.toLowerCase())) return 'Bu kelime zaten defterinde.';
                  return null;
                },
                saveEnglish: (v) => english = v, saveTurkish: (v) => turkish = v),
              DropdownButtonFormField<String>(
                initialValue: grade,
                decoration: const InputDecoration(labelText: 'Seviye', border: OutlineInputBorder()),
                items: [for (final l in ['A1','A2','B1','B2'])
                  DropdownMenuItem(value: l, child: Text(l))],
                onChanged: (v) => grade = v!,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue:type, isExpanded:true,
                decoration:const InputDecoration(labelText:'Kelime türü',border:OutlineInputBorder()),
                items:[for(final k in {'','İsim','Fiil','Sıfat','Zarf','Zamir','Edat','Bağlaç','Ünlem','Kalıp',type})
                  DropdownMenuItem(value:k,child:Text(k.isEmpty?'Belirtilmedi':k))],
                onChanged:(v)=>type=v??'',
              ),const SizedBox(height:12),
              field('Örnek cümle', example, (v) => example = v),
              field('Cümlenin çevirisi', translation, (v) => translation = v),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              if (!form.currentState!.validate()) return;
              form.currentState!.save();
              Navigator.pop(dialog, true);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (!mounted || saved != true) return;
    await commitChange(() {
      if (original == null) {
        wordBank.insert(0, Word(id: nextWordId(), english: english, turkish: turkish,
            level: grade, type: type, example: example, exampleTranslation: translation));
        searchBox.clear();
        search = '';
        level = 'Tümü';
        favoritesOnly = false;filter='Hepsi';topic=-2;
      } else {
        original.english = english;
        original.turkish = turkish;
        original.level = grade;
        original.type = type;
        original.example = example;
        original.exampleTranslation = translation;
      }
    });
  }

  Future<void> remove(Word word) async {
    final approved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Kelime silinsin mi?'),
        content: Text('“${word.english}” defterinden kaldırılacak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Sil')),
        ],
      ),
    );
    if (mounted && approved == true) {
      await commitChange(() => wordBank.remove(word));
    }
  }

  String normalize(String text) =>
      text.trim().replaceAll('İ', 'i').toLowerCase().replaceAll('ı', 'i');

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: loading,
      builder: (context, result) {
        if (result.hasError) {
          return Center(child: TextButton(
            onPressed: () => setState(() => loading = WordStore.load()),
            child: const Text('Defter açılamadı. Tekrar dene')));
        }
        if (result.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        return AbsorbPointer(absorbing: busy, child: buildList(context));
      },
    );
  }

  Widget buildList(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final visible = wordBank.where((word) {
      if (level != 'Tümü' && word.level != level) return false;
      if(topic!=-2&&unitOf(word.id)!=topic)return false;
      if(filter=='Öğrenilen'&&Review.of(word)?.mastered!=true)return false;
      if(filter=='Zayıf'&&Review.of(word)?.weak!=true)return false;
      if(filter=='Çalışılmamış'&&Review.of(word)!=null)return false;
      if(filter=='Eklediklerim'&&unitOf(word.id)!=-1)return false;
      if (favoritesOnly && !word.isFavorite) return false;
      return normalize(word.english).contains(search) ||
          normalize(word.turkish).contains(search);
    }).toList();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740),
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Expanded(child:PopupMenuButton<String>(
                        onSelected:(v)=>setState(()=>filter=v),
                        itemBuilder:(_)=>[for(final f in ['Hepsi','Öğrenilen','Zayıf','Çalışılmamış','Eklediklerim'])PopupMenuItem(value:f,child:Text(f))],
                        child:Row(children:[const Icon(Icons.tune),Flexible(child:Text(filter))]))),
                      FilledButton.icon(onPressed: () => edit(), icon: const Icon(Icons.add), label: const Text('Kelime ekle')),
                    ]),
                    const SizedBox(height: 12),
                    DropdownButton<int>(isExpanded:true,value:topic,onChanged:(v)=>setState(()=>topic=v??-2),items:[
                      const DropdownMenuItem(value:-2,child:Text('Tüm konular')),
                      for(final i in activeUnits)DropdownMenuItem(value:i,child:Text('${["A1","A2","B1","B2"][i~/10]} · ${unitNames[i]}'))
                    ]),
                    TextField(
                      controller: searchBox,
                      onChanged: (value) => setState(() => search = normalize(value)),
                      decoration: InputDecoration(
                        hintText: 'İngilizce veya Türkçe ara',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: searchBox.text.isEmpty ? null : IconButton(
                          tooltip: 'Aramayı temizle', icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() { searchBox.clear(); search = ''; })),
                        filled: true,
                        fillColor: colors.surfaceContainer,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      children: [
                        for (final item in ['Tümü', 'A1', 'A2', 'B1', 'B2'])
                          levelChip(context, item, level == item, (_) => setState(() => level = item),
                          ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(child: Text('${visible.length} kelime')),
                        FilterChip(
                          label: const Text('Favoriler'),
                          avatar: const Icon(Icons.star_rounded, size: 18),
                          selected: favoritesOnly,
                          onSelected: (value) => setState(() => favoritesOnly = value),
                        ),
                      ],
                    ),
                    if (visible.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 32),
                        child: Text('Eşleşme yok. Aramayı veya filtreleri değiştir.'),
                      ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 20),
              sliver: SliverList.builder(
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final word = visible[index];
                  final memory = Review.of(word);
                  final points = memory?.score??0;
                  final risk = memory?.risk(DateTime.now())??-1;
                  final status = memory==null?'Yeni kelime':'${memory.status} · $points/100';
                  final dark = Theme.of(context).brightness == Brightness.dark;
                  final ink = points < 40 ? colors.error :
                      points < 70 ? Color(dark ? 0xFFFFB677 : 0xFF984300) :
                      points < 90 ? Color(dark ? 0xFFFFE082 : 0xFF745900) :
                      Color(dark ? 0xFF6CE7B7 : 0xFF006346);
                  return Card(
                    key: ValueKey(word.id),
                    elevation: 0,
                    color: colors.surfaceContainerLow,
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      leading: levelBadge(context, word.level),
                      title: Row(children: [
                        Expanded(child: Text.rich(TextSpan(children:[
                           TextSpan(text:word.english,style:const TextStyle(fontWeight:FontWeight.bold)),
                           if(word.type.isNotEmpty)TextSpan(text:' (${word.type})',
                             style:TextStyle(fontSize:12,color:colors.onSurfaceVariant)),
                        ]))),
                        PronunciationButton(english: word.english),
                      ]),
                      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(word.turkish),
                        if (memory!=null)
                          Text(status, style: TextStyle(
                            color: ink,
                            fontSize: 13, fontWeight: FontWeight.w600)),
                      ]),
                      trailing: IconButton(
                        tooltip: word.isFavorite ? 'Favorilerden çıkar' : 'Favorilere ekle',
                        onPressed: () => commitChange(word.toggleFavorite),
                        icon: Icon(
                          word.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                          color: word.isFavorite ? Colors.amber.shade700 : colors.outline,
                        ),
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(),
                        if (word.type.isNotEmpty) Text(word.type),
                        Text('${memory?.correct??0} doğru · ${memory?.wrong??0} yanlış (tüm kayıtlı çalışmalar)'),
                        Text('Son çalışma · ${stamp(memory?.last)}'),
                        Text('Tekrar · ${stamp(Course.due(word))}'),
                        if(word.example.isNotEmpty)PronunciationButton(english:word.example),
                        Text('Öğrenme puanı · $status'),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(color: ink, value: points / 100,
                          borderRadius: BorderRadius.circular(8),minHeight: 7),
                        const SizedBox(height: 8),
                        if (risk >= 0) Padding(padding: const EdgeInsets.only(bottom: 10),
                          child: Text('Tahmini unutma riski · ${["Düşük","Orta","Yüksek"][risk]}',
                            style: TextStyle(fontWeight: FontWeight.w600,
                              color: risk == 2 ? colors.error : colors.onSurface))),
                        if (word.example.isNotEmpty) Text(word.example, style: const TextStyle(fontStyle: FontStyle.italic)),
                        if (word.exampleTranslation.isNotEmpty) Text(word.exampleTranslation),
                        Wrap(children: [
                          TextButton.icon(onPressed: () => edit(word),
                            icon: const Icon(Icons.edit_outlined), label: const Text('Düzenle')),
                          TextButton.icon(onPressed: () => remove(word),
                            style: TextButton.styleFrom(foregroundColor: colors.error),
                            icon: const Icon(Icons.delete_outline), label: const Text('Sil')),
                        ]),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
