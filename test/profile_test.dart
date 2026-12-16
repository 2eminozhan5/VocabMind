import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/services/profile.dart';
import 'package:vocabmind/services/spiral_plan.dart';

void main(){
  const p=Profile('A2','Seyahat','Dinleyerek');
  test('Eski ayarlar ilk kurulumu açar, plan geri okunur',(){
    expect(Profile.read(null),isNull);
    final restored=Profile.read(p.toJson())!;
    expect(restored.level,'A2');
    expect(restored.purpose,'Seyahat');
    expect(restored.method,'Dinleyerek');
  });
  test('Kısa kelime testi başlangıç önerileri',(){
    expect([0,3,4,6,7,8,9,10].map(Profile.estimate).toList(),
        ['A1','A1','A2','A2','B1','B1','B2','B2']);
  });
  test('Seyahat planında seviye, zorluk ve konu önceliği',(){
    final ranks={1:p.rank('A1','house',false),2:p.rank('A2','quiet',false),
      3:p.rank('A2','ticket',false),4:p.rank('A2','borrow',true)};
    final plan=SpiralPlan.build(ranks.keys,[],DateTime(2026,12,14),goal:9,ranks:ranks);
    expect(plan.ids,[4,3,2]);
  });
  test('Dinleme ve karışık çalışma sırası',(){
    expect(p.mode(0),4);
    const mixed=Profile('A1','İş hayatı','Karışık');
    expect(List.generate(5,mixed.mode),[-1,0,2,4,-1]);
  });
}
