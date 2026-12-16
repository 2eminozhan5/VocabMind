import 'package:flutter/material.dart';
import '../services/daily_plan.dart';
import '../theme/app_theme.dart';

class LevelProgressRow extends StatelessWidget {
  final String level;
  final LevelProgress progress;
  const LevelProgressRow({super.key, required this.level, required this.progress});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(level, style: const TextStyle(fontWeight: FontWeight.bold))),
        Text(progress.total == 0 ? 'Kelime yok' : '%${(progress.ratio * 100).round()}'),
      ]),
      const SizedBox(height: 6),
      LinearProgressIndicator(value: progress.ratio, minHeight: 8,
        color: levelInk(context, level), borderRadius: BorderRadius.circular(5)),
      const SizedBox(height: 5),
      Text('${progress.learned}/${progress.total} öğrenildi · ${progress.studying} çalışılıyor · ${progress.untouched} yeni',
        style: Theme.of(context).textTheme.bodySmall),
    ]),
  );
}
