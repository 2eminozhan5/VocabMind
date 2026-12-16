import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/services/placement.dart';

void main(){
  test('10 soru ve her soruda dört farklı seçenek',(){
    expect(Placement.items.length,10);
    for(final q in Placement.items){
      expect({q.$2,q.$3,q.$4,q.$5}.length,4);
    }
  });
  test('Dört alanın puanları ayrı hesaplanır',(){
    final answers=Placement.items.map((q)=>q.$2).toList();
    answers[0]=Placement.items.first.$3;
    expect(Placement.results(answers),{
      'Dil bilgisi':(2,3),'Günlük diyalog':(2,2),
      'Kelime':(2,2),'Okuduğunu anlama':(3,3),
    });
  });
}
