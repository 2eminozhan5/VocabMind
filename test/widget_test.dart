import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vocabmind/services/daily_plan.dart';
import 'package:vocabmind/widgets/level_progress_card.dart';

void main() {
  testWidgets('Seviye satırı öğrenme oranını ve dağılımını gösterir', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: LevelProgressRow(
      level: 'A1', progress: LevelProgress(10, 3, 2),
    ))));
    expect(find.text('A1'), findsOneWidget);
    expect(find.text('%30'), findsOneWidget);
    expect(find.text('3/10 öğrenildi · 2 çalışılıyor · 5 yeni'), findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value, 0.3);
  });
}
