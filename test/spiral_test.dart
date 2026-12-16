import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/services/spiral_plan.dart';

void main() {
  final log = <Map<String,dynamic>>[];
  DateTime day(int n) => DateTime(2026,12,n,12);
  void answer(int d,int id,bool end) => log.add({'time':day(d).millisecondsSinceEpoch,'wordId':id,'spiral':true,'end':end});
  SpiralPlan plan(int d) => SpiralPlan.build([3,1,2],log,day(d));
  setUp(log.clear);
  test('1, sonra 1 ve 2, sonra 1 ve 2 ve 3',(){
    expect(plan(1).remaining,[1]);
    answer(1,1,true);
    expect(plan(1).done,isTrue);
    expect(plan(2).remaining,[1,2]);
    answer(2,1,false);
    expect(plan(2).remaining,[2]);
    answer(2,2,true);
    expect(plan(3).remaining,[1,2,3]);
  });
  test('Ara verilen günler ve yarım turlar adım atlatmaz',(){
    answer(1,1,true);
    answer(4,1,false);
    expect(plan(8).remaining,[1,2]);
  });
  test('Normal kartlar ve aynı gün ikinci bitiriş adım eklemez',(){
    answer(1,1,true);
    answer(1,1,true);
    log.add({'wordId':1,'time':day(2).millisecondsSinceEpoch});
    expect(plan(2).remaining,[1,2]);
  });
  test('Üç gün sınırı ve son iki tekrar turu',(){
    final expected = [[1],[1,2],[1,2,3],[2,3,4],[3,4,5],[4,5],[5]];
    for (var i=0;i<expected.length;i++) {
      final ids = SpiralPlan.build([1,2,3,4,5],log,day(i+1)).remaining;
      expect(ids,expected[i]);
      for(final id in ids) { answer(i+1,id,id==ids.last); }
    }
    final end = SpiralPlan.build([1,2,3,4,5],log,day(8));
    expect(end.finished,isTrue);
    expect(end.remaining,isEmpty);
  });
  test('Yarım turda yanıtlanan kart dördüncü güne taşınmaz',(){
    answer(1,1,true);
    answer(2,1,false);
    answer(3,1,false);
    expect(plan(4).remaining,[2]);
  });
  test('Aynı gün iki yanıt tek gün sayılır',(){
    answer(1,1,true);
    answer(1,1,true);
    answer(2,1,false);
    expect(plan(3).remaining,[1,2]);
  });
  final bank = List.generate(150,(i)=>i+1);
  SpiralPlan group(int d,int goal) => SpiralPlan.build(bank,log,day(d),goal:goal);
  void finish(int d,SpiralPlan p) {
    for(final id in p.remaining) { answer(d,id,id==p.remaining.last); }
  }
  test('15 hedefinde 5, 10, 15 ve ardından 6–20',(){
    for(var i=1;i<=3;i++){
      final p=group(i,15);
      expect(p.fresh,5);
      expect(p.ids.length,5*i);
      finish(i,p);
      expect(group(i,15).done,isTrue);
    }
    expect(group(4,15).ids,bank.sublist(5,20));
  });
  test('10 hedefinde gruplar 4,3,3 olarak döner',(){
    for(var i=1;i<=6;i++){
      final p=group(i,10);
      expect(p.fresh,i%3==1 ? 4 : 3);
      if(i>=3) expect(p.ids.length,10);
      finish(i,p);
    }
  });
  test('Yarım kalan tur aynı gün yeni grup açmaz',(){
    answer(1,1,false);
    expect(group(1,15).remaining,[2,3,4,5]);
    finish(1,group(1,15));
    expect(group(1,30).remaining,isEmpty);
    expect(group(5,15).ids.length,10);
  });
  test('1–100 arası hedefler aşılmaz, her kelime en fazla üç gün gelir',(){
    for(var goal=1;goal<=100;goal++){
      log.clear();
      final counts=<int,int>{};
      for(var i=1;i<=8;i++){
        final p=group(i,goal);
        expect(p.ids.length,lessThanOrEqualTo(goal));
        for(final id in p.ids){
          counts[id]=(counts[id]??0)+1;
          expect(counts[id],lessThanOrEqualTo(3));
        }
        finish(i,p);
      }
    }
  });
}
