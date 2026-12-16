import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/services/accounts.dart';

class MemoryPrefs extends Fake implements SharedPreferencesAsync {
  final data = <String,String>{};
  @override
  Future<String?> getString(String key) async => data[key];
  @override
  Future<void> setString(String key,String value) async { data[key] = value; }
  @override
  Future<void> remove(String key) async { data.remove(key); }
}

void main() {
  late MemoryPrefs memory;
  setUp(() {
    memory = MemoryPrefs();
    Accounts.prefs = memory;
    Accounts.users = [];
  });
  test('Normal kapanışta misafir ve geçmiş geri gelir', () async {
    await Accounts.startGuest();
    final key = Accounts.scoped('vocabmind.quiz.v1');
    memory.data[key] = 'quiz';
    Accounts.current = null;
    await Accounts.restore(() async { fail('Silme çağrılmamalı'); });
    expect(Accounts.isGuest,isTrue);
    expect(memory.data[key],'quiz');
  });
  test('Çıkış yalnızca misafir kayıtlarını siler', () async {
    await Accounts.startGuest();
    for (final kind in ['quiz','settings','cards','words']) {
      memory.data[Accounts.scoped('vocabmind.$kind.v1')] = 'guest';
    }
    memory.data['vocabmind.quiz.v1'] = 'owner';
    var erased = false;
    await Accounts.clearGuest(() async { erased = true; });
    expect(erased,isTrue);
    expect(memory.data,{'vocabmind.quiz.v1':'owner'});
    expect(Accounts.current,isNull);
  });
  test('Yarım kalan silme yeniden açılışta tamamlanır', () async {
    await Accounts.startGuest();
    await expectLater(Accounts.clearGuest(() async { throw StateError('kesinti'); }),throwsStateError);
    Accounts.current = null;
    var resumed = false;
    await Accounts.restore(() async { resumed = true; });
    expect(resumed,isTrue);
    expect(Accounts.current,isNull);
    expect(memory.data,isEmpty);
  });
  tearDown(() { Accounts.current = null; });
  test('Misafir, ilk kayıtlı hesabın yerini almaz', () {
    Accounts.enterGuest();
    expect(Accounts.users, isEmpty);
    expect(Accounts.current!['name'], 'Misafir');
  });

  test('Misafir verileri ayrı ve aynı cihazda tekrar erişilebilir', () {
    for (final key in ['vocabmind.db','vocabmind.words.v1','vocabmind.quiz.v1',
      'vocabmind.cards.v1','vocabmind.settings.v1']) {
      Accounts.enterGuest();
      final guestKey = Accounts.scoped(key);
      for (final id in ['first','second']) {
        Accounts.current = {'id':id};
        expect(Accounts.scoped(key), isNot(guestKey));
      }
      Accounts.enterGuest();
      expect(Accounts.scoped(key), guestKey);
    }
  });
}
