import 'package:flutter/material.dart';
import '../services/profile.dart';
import '../services/mini.dart';
import '../services/course.dart';
import '../widgets/pronunciation_button.dart';

class SetupScreen extends StatefulWidget {
 final Profile? initial;
 final int goal;
 final Future<bool> Function(Profile,int) save;
 final VoidCallback? cancel;
 const SetupScreen({super.key,required this.initial,required this.goal,required this.save,this.cancel});
 @override
 State<SetupScreen> createState()=>_Setup();
}
class _Setup extends State<SetupScreen>{
 late String purpose=widget.initial?.purpose??'',level=widget.initial?.level??'';
 int get initialNew=>widget.initial?.newWords??(widget.initial==null?5:switch(widget.goal){10=>3,15=>5,20=>10,_=>Course.quota(widget.goal)});
 int get initialRepeat=>widget.initial?.repeatWords??(widget.initial==null?5:switch(widget.goal){10=>3,15=>5,20=>10,_=>widget.goal-initialNew});
 late final field=TextEditingController(text:initialNew.toString());
 late final repeats=TextEditingController(text:initialRepeat.toString());
 void tempo(int n,int r)=>setState((){field.text='$n';repeats.text='$r';});
 int step=0,q=-1,rank=0,hits=0,sum=0;
 bool busy=false, beginner=false;
 String note='';
 List<String> options=[];
 void prepare(){options=Mini.bank[q][rank].split('|').skip(1).toList()..shuffle();}
 void start(int r){setState((){q=hits=sum=0;rank=r;prepare();});}
 void choose(String l,{bool basic=false}){setState((){beginner=basic;q=-1;level=l;note='';});}
 @override
 void dispose(){field.dispose();repeats.dispose();super.dispose();}
 @override
 Widget build(BuildContext context){
 final n=int.tryParse(field.text)??-1;
 final r=int.tryParse(repeats.text)??-1;
 final valid=n>=0&&r>=0&&n+r>=1&&n+r<=100;
 final t=Theme.of(context).textTheme;
 final item=q<0?<String>[]:Mini.bank[q][rank].split('|');
 final c=Theme.of(context).colorScheme;
 Widget tile(String text,VoidCallback action,[bool selected=false,String hint='',bool test=false,IconData? icon]){
   return Card(
     margin:const EdgeInsets.only(bottom:14),
     color:selected?c.primaryContainer:c.surface,
     shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18),
       side:BorderSide(color:selected?c.primary:c.outlineVariant,width:selected?2:1)),
     child:ListTile(
       contentPadding:const EdgeInsets.symmetric(horizontal:18,vertical:6),
       leading:icon==null?null:Container(width:46,height:46,decoration:BoxDecoration(color:selected?c.primary:c.secondaryContainer,borderRadius:BorderRadius.circular(13)),child:Icon(icon,color:selected?c.onPrimary:c.onSecondaryContainer)),
       title:Text(text,style:TextStyle(fontWeight:selected?FontWeight.bold:FontWeight.w500)),
       subtitle:hint.isEmpty?null:Text(hint),
       trailing:Icon(test?Icons.play_circle_outline:selected?Icons.check_circle:Icons.radio_button_unchecked,
         color:selected||test?c.primary:c.outline),
       onTap:busy?null:action));
 }
 return Scaffold(appBar:AppBar(title:Text(q<0?'Kişisel planın':'Seviye kontrolü'),leading:step>0||widget.cancel!=null?BackButton(onPressed:(){
 if(busy)return;
 if(step==0){widget.cancel?.call();return;}
 setState((){if(q>=0){q=-1;}else{step--;}note='';});
 }):null),body:ListView(padding:const EdgeInsets.all(22),children:[
 Text(q<0?'Adım ${step+1} / 3':'${Mini.skills[q]} · ${q+1} / 6'),
 const SizedBox(height:12),LinearProgressIndicator(value:q<0?(step+1)/3:(q+1)/6),const SizedBox(height:24),
 if(q>=0)...[
 Wrap(children:[for(final l in ['A1','A2'])TextButton(onPressed:()=>choose(l),child:Text('Atla · $l'))]),
 if(q==4)...[const Text('Dinle ve anlamını seç'),PronunciationButton(english:item.first)]else Text(item.first,style:t.titleLarge),
 for(final o in options)tile(o,()=>setState((){
 final ok=o==item[1];if(ok)hits++;
 sum+=rank+(ok?1:0);
 rank=(rank+(ok?1:-1)).clamp(0,3).toInt();
 if(++q==6){q=-1;beginner=false;level=Profile.levels[(sum/6-.5).round().clamp(0,3).toInt()];note='$hits / 6 doğru · Başlangıç önerisi $level. İstersen değiştirebilirsin.';}else{prepare();}
 })),
 ]else...[
 Text(['İngilizceyi ne için öğreniyorsun?','Seviyen nedir?','Günlük tempon nasıl olsun?'][step],style:t.headlineSmall),const SizedBox(height:18),
 if(step==0)for(final i in [0,2,1,5])tile(['Günlük konuşma','Akademik / Sınav','İş ve kariyer','','','Genel gelişim'][i],()=>setState(()=>purpose=Profile.purposes[i]),purpose==Profile.purposes[i],
 ['Aile, iletişim ve günlük durumlar','Okul, araştırma ve akademik kavramlar','İş ortamı, meslekler ve kariyer','','','Her konudan dengeli bir seçki'][i],false,[Icons.forum_outlined,Icons.work_outline,Icons.school_outlined,Icons.school_outlined,Icons.school_outlined,Icons.auto_awesome_outlined][i]),
 if(step==1)...[
 tile('Sıfırdan başlıyorum',()=>choose('A1',basic:true),beginner,'A1 seviyesinden doğrudan başla.',false,Icons.spa_outlined),
 tile('Biraz biliyorum · 6 soru',()=>start(0),false,'Kısa bir testle seviyeni tahmin et.',true,Icons.trending_up),
 tile('Orta veya ileri seviyedeyim · 6 soru',()=>start(2),false,'Daha zor sorularla seviyeni ölç.',true,Icons.emoji_events_outlined),
 Text('Testi istediğin zaman atlayabilirsin.',style:t.bodySmall),
 const SizedBox(height:20),
 Text('Seviyemi biliyorum',style:t.titleMedium),
 Wrap(spacing:8,children:[for(final l in Profile.levels)ChoiceChip(label:Text(l),selected:!beginner&&level==l,selectedColor:c.primaryContainer,showCheckmark:true,onSelected:(_)=>choose(l))]),
 if(level.isNotEmpty)Text('Seçilen seviye · $level')],
 if(step==2)...[
 for(final x in [(3,'Hafif · 3 yeni + 3 tekrar',Icons.spa_outlined),(5,'Dengeli · 5 yeni + 5 tekrar (Önerilen)',Icons.balance),(10,'Yoğun · 10 yeni + 10 tekrar',Icons.bolt_outlined)])tile(x.$2,()=>tempo(x.$1,x.$1),n==x.$1&&r==x.$1,'Günde en fazla ${2*x.$1} kelime',false,x.$3),
 Card(color:c.surface,child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
 Text('Kendi hedefini belirle',style:t.titleMedium),const SizedBox(height:12),
 Row(children:[Expanded(child:TextField(controller:field,enabled:!busy,keyboardType:TextInputType.number,onChanged:(_)=>setState((){}),decoration:const InputDecoration(labelText:'Yeni kelime',border:OutlineInputBorder()))),const SizedBox(width:10),Expanded(child:TextField(controller:repeats,enabled:!busy,keyboardType:TextInputType.number,onChanged:(_)=>setState((){}),decoration:const InputDecoration(labelText:'Tekrar',border:OutlineInputBorder())))]),
 if(!valid)Text('Toplam 1–100 kelime olmalı.',style:TextStyle(color:c.error)),
 ]))),
 if(valid)Text('$n yeni · en fazla $r tekrar'),
 if(valid&&n+r>=30)const Text('Bu hedef ilk günlerde seni zorlayabilir.'),
 const Text('İlk günlerde tekrar biriktikçe planın büyür.')],
 if(note.isNotEmpty)Text(note),const SizedBox(height:24),
 FilledButton(onPressed:busy||[purpose.isEmpty,level.isEmpty,!valid][step]?null:()async{
 if(step<2){setState((){step++;note='';});return;}
 setState(()=>busy=true);
 final ok=await widget.save(Profile(level,purpose,'Karışık',newWords:n,repeatWords:r),n+r);
 if(!ok&&mounted)setState((){busy=false;note='Kaydedilemedi.';});
 },child:Text(step==2?'Planımı kaydet':'Devam et')),
 if(step==0)Padding(padding:const EdgeInsets.only(top:14),child:Text('Bu seçimi daha sonra ayarlardan değiştirebilirsin.',style:t.bodySmall,textAlign:TextAlign.center))]
 ]));
 }
}
