import 'package:flutter/material.dart';
import '../services/accounts.dart';

class AccountScreen extends StatefulWidget {
  final Widget logo;
  final VoidCallback onLogin;
  const AccountScreen({super.key,required this.logo,required this.onLogin});
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController(), mail = TextEditingController(),
      pass = TextEditingController(), repeat = TextEditingController();
  bool register = false, remember = false, show = false, busy = false;
  String? error;

  @override
  void dispose() {
    for (final c in [name,mail,pass,repeat]) { c.dispose(); }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() { busy = true; error = null; });
    try {
      final message = await Accounts.enter(name.text,mail.text,pass.text,register,remember);
      if (!mounted) return;
      if (message == null) {
        widget.onLogin();
        return;
      }
      setState(() { busy=false; error=message; });
    } catch (_) {
      if (mounted) setState(() { busy=false; error='İşlem tamamlanamadı. Tekrar dene.'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget field(TextEditingController c,String label,IconData icon,
        String? Function(String?) check,{bool secret=false}) =>
      Padding(padding: const EdgeInsets.only(bottom: 14),child: TextFormField(
        controller:c, enabled:!busy, validator:check,
        maxLength:c==name ? 32 : c==mail ? 254 : 128,
        keyboardType:c==mail ? TextInputType.emailAddress : TextInputType.text,
        obscureText:secret && !show,autocorrect:false,enableSuggestions:!secret,
        textInputAction:c==(register ? repeat : pass) ? TextInputAction.done : TextInputAction.next,
        onFieldSubmitted:c==(register ? repeat : pass) ? (_) => submit() : null,
        decoration:InputDecoration(labelText:label,counterText:'',prefixIcon:Icon(icon),
          border:OutlineInputBorder(borderRadius:BorderRadius.circular(14)),
          suffixIcon:c!=pass ? null : IconButton(
            tooltip: show ? 'Şifreyi gizle' : 'Şifreyi göster',
            onPressed:()=>setState(()=>show=!show),
            icon:Icon(show ? Icons.visibility_off_outlined : Icons.visibility_outlined)))));
    return Scaffold(body:Container(
      decoration:const BoxDecoration(gradient:LinearGradient(
        begin:Alignment.topLeft,end:Alignment.bottomRight,
        colors:[Color(0xFF0B766D),Color(0xFF082D36)])),
      child:SafeArea(child:Center(child:SingleChildScrollView(
        padding:const EdgeInsets.all(20),
        child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:420),
          child:Column(mainAxisSize:MainAxisSize.min,children:[
            widget.logo,
            const Text('VocabMind',style:TextStyle(color:Colors.white,fontSize:32,fontWeight:FontWeight.w800)),
            const SizedBox(height:20),
            Card(child:Padding(padding:const EdgeInsets.all(20),child:Form(key:form,
              child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
                Text(register ? 'Hesap oluştur' : 'Giriş yap',style:theme.textTheme.headlineSmall),
                const SizedBox(height:6),
                Text(register && Accounts.users.isEmpty
                  ? 'Bu cihazdaki mevcut defter ve çalışma geçmişi ilk hesaba bağlanacak.'
                  : 'Hesap ve çalışmalar yalnızca bu cihazda saklanır.',
                  style:theme.textTheme.bodySmall),
                const SizedBox(height:20),
                if (register) field(name,'Ad soyad',Icons.person_outline,
                  (v)=>v!.trim().isEmpty ? 'Adını gir.' : null),
                field(mail,'E-posta',Icons.mail_outline,
                  (v)=>RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v!.trim()) ? null : 'Geçerli bir e-posta gir.'),
                field(pass,'Şifre',Icons.lock_outline,
                  (v)=>v!.trim().length<8 ? 'En az 8 karakter gir.' : null,secret:true),
                if(register) field(repeat,'Şifre tekrarı',Icons.lock_outline,
                  (v)=>v!=pass.text ? 'Şifreler eşleşmiyor.' : null,secret:true),
                CheckboxListTile(contentPadding:EdgeInsets.zero,dense:true,
                  controlAffinity:ListTileControlAffinity.leading,
                  title:const Text('Beni hatırla'),value:remember,
                  onChanged:busy ? null : (v)=>setState(()=>remember=v??false)),
                if(error!=null) Text(error!,style:TextStyle(color:theme.colorScheme.error)),
                FilledButton(onPressed:busy ? null : submit,child:Text(busy ? 'Lütfen bekle…' : register ? 'Hesap oluştur':'Giriş yap')),
                TextButton(onPressed:busy ? null : (){
                  form.currentState!.reset();
                  pass.clear(); repeat.clear();
                  setState(() { register=!register; show=false; error=null; remember=false; });
                },child:Text(register ? 'Hesabın var mı? Giriş yap':'Hesabın yok mu? Kayıt ol')),
                if (!register) ...[
                  const Divider(height: 24),
                  OutlinedButton.icon(
                    onPressed: busy ? null : () async {
                      FocusScope.of(context).unfocus();
                      setState(() { busy = true; error = null; });
                      try {
                        await Accounts.startGuest();
                        if (mounted) widget.onLogin();
                      } catch (_) {
                        if (mounted) setState(() { busy = false; error = 'Misafir oturumu açılamadı.'; });
                      }
                    },
                    icon: const Icon(Icons.person_outline_rounded),
                    label: const Text('Misafir olarak devam et', textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 8),
                  Text('Uygulamayı kapatırsan misafir oturumun devam eder. Çıkış yaparsan misafir verilerin silinir.',
                    textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                ],
              ])))),
          ])),
      )))));
  }
}
