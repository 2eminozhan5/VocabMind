import 'services/profile.dart';
import 'screens/setup_screen.dart';
import 'services/accounts.dart';
import 'screens/account_screen.dart';
import 'services/smart_study.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'screens/home_screen.dart';
import 'screens/words_screen.dart';
import 'services/course.dart';
import 'services/review.dart';
import 'data/word_data.dart';
import 'widgets/pronunciation_button.dart';
import 'screens/stats_screen.dart';
import 'services/word_store.dart';

void main() => runApp(const MyApp());

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  bool isDarkMode = false;
  int selectedIndex = 0;
  String name = '';
  int goal = 10;
  bool saving = false;
  Profile? profile;
  bool editingPlan = false;

  Future<bool> keepPlan(Profile chosen,int target) async {
    try {
      await prefs.setString(settingsKey,jsonEncode({
        'setup26':true,'accountName':true,'name':name,'goal':target,'dark':isDarkMode,'plan':chosen.toJson(),
      }));
      if(mounted) setState((){
        profile=chosen;goal=target;editingPlan=false;selectedIndex=0;
      });
      return true;
    } catch (_) { return false; }
  }
  final prefs = SharedPreferencesAsync();
  String get settingsKey => Accounts.scoped('vocabmind.settings.v1');
  late Future<void> startup = initialize();

  Future<void> initialize() async {
    await Future.wait<void>([
      restoreAccount(),
      Future<void>.delayed(const Duration(milliseconds: 1600)),
    ]);
  }

  Future<void> restoreAccount() async {
    await Accounts.restore(WordStore.deleteGuestNotebook);
    if (Accounts.current != null) await loadData();
  }

  Future<void> loadData() async {
    profile=null; editingPlan=false;
    await WordStore.reset();
    selectedIndex = 0;
    name = Accounts.current!['name'] as String;
    goal = 10;
    isDarkMode = false;
    await WordStore.load();
    await SmartStudy.load();
    await Course.load();
    await Review.load(wordBank,course:Course.data);
    PronunciationButton.rate=double.tryParse(await prefs.getString(Accounts.scoped('vocabmind.rate.v1'))??'')??0.45;
    final raw = await prefs.getString(settingsKey);
    if (raw == null) {
      if (mounted) setState(() {});
      return;
    }
    final data = jsonDecode(raw) as Map<String, dynamic>;
    if(data['setup26']==true)profile=Profile.read(data['plan']);
    if (data['accountName'] == true) name = data['name'] as String;
    goal = (data['goal'] as int).clamp(1, 100).toInt();
    if (mounted) {
      setState(() => isDarkMode = data['dark'] as bool);
    }
  }

  Future<void> save(BuildContext ctx, String user, int target, bool dark) async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await prefs.setString(settingsKey, jsonEncode({
        'plan':profile?.toJson(), 'setup26':true,'accountName': true, 'name': user, 'goal': target, 'dark': dark,
      }));
      if (mounted) {
        setState(() {
          name = user;
          goal = target;
          isDarkMode = dark;
        });
      }
    } catch (_) {
      if (ctx.mounted) {
        ScaffoldMessenger.of(ctx).showSnackBar(
          const SnackBar(content: Text('Ayarlar kaydedilemedi. Lütfen tekrar dene.')));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> settings(BuildContext ctx) async {
    final form = GlobalKey<FormState>();
    var user = name;
    var target = goal;
    var dark = isDarkMode;
    var rate=PronunciationButton.rate;
    final confirmed = await showDialog<bool>(
      context: ctx,
      builder: (dialog) => StatefulBuilder(builder: (context, update) => AlertDialog(
        scrollable: true,
        title: const Text('Ayarlar'),
        content: SizedBox(width: 360, child: Form(key: form,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(Accounts.current!['mail'] as String),
            Text('${profile?.level} · ${profile?.purpose}'),
            Text('Ses hızı · ${(rate/0.45).toStringAsFixed(1)}×'),
            Slider(value:rate,min:0.225,max:0.675,divisions:10,onChanged:(v)=>update(()=>rate=v)),
            const SizedBox(height: 12),
            OutlinedButton.icon(icon:const Icon(Icons.tune),label:const Text('Öğrenme planını değiştir'),
              onPressed:(){
                Navigator.pop(dialog);
                if(mounted) setState(()=>editingPlan=true);
              }),
            const SizedBox(height:12),
            TextFormField(
              initialValue: name, maxLength: 32,
              decoration: const InputDecoration(labelText: 'Adın', hintText: 'İsteğe bağlı',
                border: OutlineInputBorder()),
              onSaved: (v) => user = v!.trim(),
            ),
            const SizedBox(height: 12),
            Text('Günlük hedef: $goal kelime · Öğrenme planını değiştir bölümünden düzenleyebilirsin.'),
            SwitchListTile(contentPadding: EdgeInsets.zero,
              title: const Text('Karanlık tema'), value: dark,
              onChanged: (v) => update(() => dark = v)),
          ]))),
        actions: [
          TextButton.icon(onPressed: () => Navigator.pop(dialog, false),
            icon: const Icon(Icons.logout), label: const Text('Çıkış yap')),
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Vazgeç')),
          FilledButton(onPressed: () {
            if (!form.currentState!.validate()) return;
            form.currentState!.save();
            Navigator.pop(dialog, true);
          }, child: const Text('Kaydet')),
        ],
      )),
    );
    if (confirmed == false && ctx.mounted) {
      if (Accounts.isGuest) {
        final remove = await showDialog<bool>(
          context: ctx,
          builder: (d) => AlertDialog(
            title: const Text('Misafir oturumu silinsin mi?'),
            content: const Text('Eklediğin kelimeler, favoriler, ayarlar ve tüm misafir ilerlemen kalıcı olarak silinecek. İlerlemeyi korumak için uygulamayı çıkış yapmadan kapatabilirsin.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d,false), child: const Text('Vazgeç')),
              FilledButton(onPressed: () => Navigator.pop(d,true),
                style: FilledButton.styleFrom(backgroundColor: Theme.of(d).colorScheme.error,
                    foregroundColor: Theme.of(d).colorScheme.onError),
                child: const Text('Sil ve çık')),
            ],
          ),
        );
        if (remove != true || !mounted || !ctx.mounted) return;
      }
      if (Accounts.writes > 0 || saving) {
        ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Kayıt tamamlanınca tekrar dene.')));
        return;
      }
      setState(() { startup = signOut(); });
      return;
    }
    if (confirmed == true && ctx.mounted) {
      await prefs.setString(Accounts.scoped('vocabmind.rate.v1'),rate.toString());
      PronunciationButton.rate=rate;
      if(ctx.mounted)await save(ctx, user, target, dark);
    }
  }


  Future<void> signOut() async {
    if (Accounts.isGuest) {
      await Accounts.clearGuest(WordStore.deleteGuestNotebook);
    } else {
      await Accounts.logout();
      await WordStore.reset();
    }
    if (mounted) setState(() {
      selectedIndex = 0;
      name = '';
      goal = 10;
      isDarkMode = false;
    });
  }

  static const titles = ['VocabMind','Öğren','Kelimelerim','İstatistikler'];
  void changePage(int index) => setState(() => selectedIndex = index);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VocabMind',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: FutureBuilder<void>(
        future: startup,
        builder: (context, result) {
          if (result.hasError) {
            return Scaffold(body: Center(child: TextButton(
              onPressed: () => setState(() { startup = initialize(); }),
              child: const Text('Uygulama açılamadı. Yeniden dene'))));
          }
          if (result.connectionState != ConnectionState.done) {
            return const _Welcome();
          }
          if (Accounts.current == null) {
            return AccountScreen(
              logo: const CustomPaint(size: Size.square(108),painter: _BookLogo()),
              onLogin: () => setState(() { startup = loadData(); }),
            );
          }
          if(profile==null || editingPlan) {
            return SetupScreen(initial:profile,goal:goal,save:keepPlan,
              cancel:profile==null ? null : ()=>setState(()=>editingPlan=false));
          }
          return Scaffold(
            appBar: AppBar(
              title: Text(titles[selectedIndex], style: const TextStyle(fontWeight: FontWeight.bold,fontSize: 24)),
              actions: [
                IconButton(tooltip: 'Ayarlar', onPressed: saving ? null : () => settings(context),
                  icon: const Icon(Icons.settings_outlined)),
                IconButton(tooltip: 'Temayı değiştir', onPressed: saving ? null : () => save(context, name, goal, !isDarkMode),
                  icon: Icon(isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded)),
                const SizedBox(width: 10),
              ],
            ),
            body: selectedIndex==2 ? const WordsScreen() : selectedIndex==3 ? StatsScreen(active:true,profile:profile) :
              HomeScreen(key:ValueKey((selectedIndex,profile,goal)),profile:profile!,name:name,goal:goal,index:selectedIndex,change:changePage,save:keepPlan),
            bottomNavigationBar: NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: changePage,
              destinations: const [
                NavigationDestination(icon: Icon(Icons.home_outlined),selectedIcon: Icon(Icons.home_rounded),label: 'Ana Sayfa'),
                NavigationDestination(icon:Icon(Icons.school_outlined),selectedIcon:Icon(Icons.school),label:'Öğren'),
                NavigationDestination(icon:Icon(Icons.menu_book_outlined),label:'Kelimelerim'),
                NavigationDestination(icon: Icon(Icons.bar_chart_outlined),selectedIcon: Icon(Icons.bar_chart_rounded),label: 'İstatistik'),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0, -0.22),
            radius: 1.15,
            colors: [Color(0xFF09786E), Color(0xFF043D3A)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: reduced ? 1.0 : 0.0, end: 1.0),
                curve: Curves.easeOutCubic,
                duration: const Duration(milliseconds: 750),
                builder: (context, t, child) => Opacity(
                  opacity: t,
                  child: Transform.translate(
                    offset: Offset(0, 16 * (1 - t)),
                    child: child,
                  ),
                ),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomPaint(size: Size.square(174), painter: _BookLogo()),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('VocabMind', style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w800,
                        fontSize: 40, letterSpacing: -1.3)),
                    ),
                    SizedBox(height: 12),
                    Text('Her gün bir kelime, geleceğe bir adım.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFFD0FAEF), fontSize: 16)),
                    SizedBox(height: 40),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BookLogo extends CustomPainter {
  const _BookLogo();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    final paint = Paint();
    for (var side = 0; side < 2; side++) {
      canvas.save();
      if (side == 1) {
        canvas.translate(100, 0);
        canvas.scale(-1, 1);
      }
      canvas.drawPath(Path()
        ..moveTo(21,40)..quadraticBezierTo(33,43,46,55)
        ..lineTo(50,76)..quadraticBezierTo(37,66,23,64)
        ..quadraticBezierTo(20,64,20,61)..lineTo(20,42)
        ..quadraticBezierTo(20,40,21,40)..close(),
        paint..color = const Color(0xFF65EAD1));
      canvas.drawPath(Path()
        ..moveTo(27,30)..quadraticBezierTo(27,28,30,29)
        ..quadraticBezierTo(42,32,48,40)..lineTo(48,68)
        ..quadraticBezierTo(41,60,27,56)..close(),
        paint..color = Colors.white);
      canvas.restore();
    }
    canvas.drawPath(Path()
      ..moveTo(50,16)..quadraticBezierTo(51,24,59,25)
      ..quadraticBezierTo(51,26,50,34)..quadraticBezierTo(49,26,41,25)
      ..quadraticBezierTo(49,24,50,16)..close(),
      paint..color = const Color(0xFFFFDA78));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BookLogo oldDelegate) => false;
}
