import 'accounts.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../models/word.dart';
import '../data/word_data.dart';

class WordStore {
  static String get key => Accounts.scoped('vocabmind.words.v1');
  static final archived = <Word>[];
  static final seed = wordBank.map((w) => w.toMap()).toList();

  static Future<void> deleteGuestNotebook() async {
    if (!Accounts.isGuest) throw StateError('Misafir hesabı gerekli');
    final filename = Accounts.scoped('vocabmind.db');
    await reset();
    if (kIsWeb) return;
    final path = '${await getDatabasesPath()}/$filename';
    if (await databaseExists(path)) {
      await deleteDatabase(path);
      if (await databaseExists(path)) throw StateError('Silme tamamlanamadı');
    }
  }

  static Future<void> reset() async {
    ready = false;
    archived.clear();
    await db?.close();
    db = null;
    final fresh = seed.map((row) => Word.fromMap(Map<String,dynamic>.from(row))).toList();
    wordBank..clear()..addAll(fresh);
  }
  static Database? db;
  static bool ready = false;

  static Future<void> load() async {
    if (ready) return;
    // Capture bundled catalog before replacing the in-memory bank with saved data.
    final catalog = seed;
    if (kIsWeb) {
      final raw = await SharedPreferencesAsync().getString(key);
      if (raw != null) {
        final words = (jsonDecode(raw) as List)
            .map((row) => Word.fromMap(Map<String, dynamic>.from(row as Map)))
            .toList();
        wordBank..clear()..addAll(words);
      }
    } else {
      db = await openDatabase(Accounts.scoped('vocabmind.db'), version: 1,
        onCreate: (database, version) async {
          await database.execute('''CREATE TABLE words(
            id INTEGER PRIMARY KEY, english TEXT NOT NULL, turkish TEXT NOT NULL,
            level TEXT, type TEXT, example TEXT, exampleTranslation TEXT,
            isFavorite INTEGER, correctCount INTEGER, wrongCount INTEGER,
            streak INTEGER, nextReview INTEGER, position INTEGER)''');
          await insertAll(database);
        });
      final rows = await db!.query('words', orderBy: 'position');
      final words = rows.map((row) => Word.fromMap(Map<String,dynamic>.from(row))).toList();
      wordBank..clear()..addAll(words);
    }
    final seen = <int>{};
    for (final kind in ['quiz','cards']) {
      final rows = await Accounts.prefs.getStringList(Accounts.scoped('vocabmind.$kind.v1'));
      for (final row in rows ?? <String>[]) {
        try {
          final item=jsonDecode(row);
          if(item is Map && item['wordId'] is int) seen.add(item['wordId'] as int);
        } on FormatException { continue; }
      }
    }
    final exposure=await Accounts.prefs.getString(Accounts.scoped('vocabmind.exposure.v1'));
    if(exposure!=null){try{final items=jsonDecode(exposure);if(items is List){for(final item in items){if(item is Map&&item['wordId'] is int)seen.add(item['wordId'] as int);}}}on FormatException{/* preserve existing records */}}
    final state=jsonDecode(await Accounts.prefs.getString(Accounts.scoped('vocabmind.course.v1'))??'{}') as Map;
    if(state['day']==DateTime.now().toIso8601String().substring(0,10) &&
       ((state['intro'] as List?)?.isNotEmpty==true || (state['done'] as List?)?.isNotEmpty==true)) {
      seen.addAll(List<int>.from(state['plan']??[]));
    }
    archived.clear();
    wordBank.removeWhere((w){
      if(seen.contains(w.id)||state.containsKey('d${w.id}')||!untouchedRetired(w))return false;
      archived.add(w);
      return true;
    });
    final samples={for(final row in catalog)row['id']:row};
    var changed=false;
    for(final w in wordBank){
      final row=samples[w.id];
      if(row==null || !oldSample(w))continue;
      w.example=row['example'] as String;
      w.exampleTranslation=row['exampleTranslation'] as String;
      changed=true;
    }
    ready = true;
    final marker=Accounts.scoped("vocabmind.catalog.v1");
    if(await Accounts.prefs.getString(marker)==null){
      final ids=wordBank.map((w)=>w.id).toSet();
      final names=wordBank.map((w)=>w.english.trim().toLowerCase()).toSet();
      for(final row in catalog.skip(100)){
        final word=Word.fromMap(Map<String,dynamic>.from(row));
        if(!ids.contains(word.id) && names.add(word.english.toLowerCase())) wordBank.add(word);
      }
      await save();
      await Accounts.prefs.setString(marker,"1");
    }else if(changed){await save();}
    final marker35=Accounts.scoped('vocabmind.catalog35.v1');
    if(await Accounts.prefs.getString(marker35)==null){
      final ids={for(final w in [...wordBank,...archived])w.id};
      final names={for(final w in [...wordBank,...archived])w.english.trim().toLowerCase()};
      var added=false;
      for(final row in catalog.where((r)=>addedUnits35.containsKey(r['id']))){
        final w=Word.fromMap(Map<String,dynamic>.from(row));
        if(ids.add(w.id)&&names.add(w.english.trim().toLowerCase())){wordBank.add(w);added=true;}
      }
      if(added)await save();
      await Accounts.prefs.setString(marker35,'1');
    }
  }

  static Future<void> insertAll(DatabaseExecutor executor) async {
    final batch = executor.batch();
    final all = [...wordBank,...archived];
    for (var i = 0; i < all.length; i++) {
      batch.insert('words', {...all[i].toMap(), 'position': i});
    }
    await batch.commit(noResult: true);
  }

  static Future<void> save() async {
    if (!ready) throw StateError('Defter yüklenmedi.');
    if (kIsWeb) {
      final data = jsonEncode([...wordBank,...archived].map((w) => w.toMap()).toList());
      await SharedPreferencesAsync().setString(key, data);
    } else {
      await db!.transaction((txn) async {
        await txn.delete('words');
        await insertAll(txn);
      });
    }
  }
}
