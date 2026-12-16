import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<String> passwordDigest(List<String> args) async {
  final kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 600000, bits: 256);
  final key = await kdf.deriveKey(secretKey: SecretKey(utf8.encode(args[0])),
      nonce: base64Decode(args[1]));
  return base64Encode(await key.extractBytes());
}

class Accounts {
  static SharedPreferencesAsync prefs = SharedPreferencesAsync();
  static const registry = 'vm.accounts.v1';
  static const session = 'vm.session.v1';
  static List<Map<String,dynamic>> users = [];
  static Map<String,dynamic>? current;
  static const guestSession = 'guest-v1';
  static const clearingGuest = 'guest-clearing-v1';
  static bool get isGuest => current?['id'] == 'guest';
  static Future<void> startGuest() async {
    await prefs.setString(session,guestSession);
    enterGuest();
  }

  static Future<void> clearGuest(Future<void> Function() deleteNotebook) async {
    if (!isGuest || writes != 0) throw StateError('Misafir oturumu hazır değil');
    await prefs.setString(session,clearingGuest);
    await deleteNotebook();
    for (final kind in ['words','quiz','cards','settings','course','catalog','rate','lesson','exposure','catalog35']) {
      await prefs.remove(scoped('vocabmind.$kind.v1'));
    }
    await logout();
  }

  static void enterGuest() {
    current = {
      'id': 'guest',
      'name': 'Misafir',
      'mail': 'Misafir modu · Çıkışta ilerleme silinir',
    };
  }

  static int writes = 0;
  static String scoped(String key) {
    final id = current!['id'] as String;
    return id == 'first' ? key : 'vm.$id.$key';
  }
  static String random(int n) {
    final rng = Random.secure();
    return base64Encode(List.generate(n, (_) => rng.nextInt(256)));
  }
  static bool same(String a,String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i=0; i<a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
  static Future<String> tokenHash(String token) async =>
    base64Encode((await Sha256().hash(utf8.encode(token))).bytes);

  static Future<void> restore(Future<void> Function() deleteNotebook) async {
    current = null;
    final raw = await prefs.getString(registry);
    users = (jsonDecode(raw ?? '[]') as List).cast<Map<String,dynamic>>().toList();
    final token = await prefs.getString(session);
    if (token == null) return;
    if (token == guestSession || token == clearingGuest) {
      enterGuest();
      if (token == clearingGuest) await clearGuest(deleteNotebook);
      return;
    }
    final hash = await tokenHash(token);
    for (final u in users) {
      if (u['sessionHash'] == hash) {
        current = u;
        return;
      }
    }
  }

  static Future<String?> enter(String name, String email, String password,
      bool register, bool remember) async {
    final mail = email.trim().toLowerCase();
    final i = users.indexWhere((u) => u['mail'] == mail);
    if (register && i >= 0) return 'Bu e-posta bu cihazda zaten kayıtlı.';
    final salt = i < 0 ? random(16) : users[i]['salt'] as String;
    final digest = await compute(passwordDigest, [password,salt]);
    if (!register && (i < 0 || !same(digest,users[i]['hash'] as String))) {
      return 'E-posta veya şifre hatalı.';
    }
    final Map<String,dynamic> user = register ? {
      'id': users.isEmpty ? 'first' : base64Url.encode(base64Decode(random(16))),
      'name': name.trim(), 'mail':mail, 'salt':salt, 'hash':digest,
    } : Map<String,dynamic>.of(users[i]);
    final next = [...users];
    final token = random(32);
    user['sessionHash'] = remember ? await tokenHash(token) : null;
    if (register) { next.add(user); } else { next[i] = user; }
    await prefs.remove(session);
    await prefs.setString(registry,jsonEncode(next));
    users = next;
    if (remember) await prefs.setString(session,token);
    current = user;
    return null;
  }

  static Future<void> logout() async {
    await prefs.remove(session);
    current = null;
  }
}
