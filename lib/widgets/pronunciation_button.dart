import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

class PronunciationButton extends StatefulWidget {
  static double rate=0.45;
  final String english;
  const PronunciationButton({super.key, required this.english});
  @override
  State<PronunciationButton> createState() => _PronunciationButtonState();
}

class _PronunciationButtonState extends State<PronunciationButton> {
  static FlutterTts? _engine;
  static bool _busy = false;

  Future<void> speak() async {
    if (_busy || widget.english.trim().isEmpty) return;
    _busy = true;
    try {
      final tts = _engine ??= FlutterTts();
      await tts.stop();
      if (await tts.isLanguageAvailable('en-US') != true) {
        throw StateError('English voice unavailable');
      }
      final language = await tts.setLanguage('en-US');
      if (language == 0) throw StateError('English voice unavailable');
      await tts.setSpeechRate(PronunciationButton.rate);
      await tts.setVolume(1.0);
      await tts.awaitSpeakCompletion(true);
      if (!mounted) return;
      final result = await tts.speak(widget.english.trim()).timeout(const Duration(seconds: 15));
      if (result == 0) throw StateError('Speech failed');
    } catch (_) {
      try { await _engine?.stop(); } catch (_) { /* Ses motoru kullanılamıyor. */ }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Ses oynatılamadı. Cihazının İngilizce metin okuma sesini kontrol et.')));
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'İngilizce telaffuzu dinle',
    onPressed: widget.english.trim().isEmpty ? null : speak,
    icon: const Icon(Icons.volume_up_outlined),
  );
}
