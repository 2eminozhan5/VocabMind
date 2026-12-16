import 'package:flutter/material.dart';
import '../services/translation_service.dart';

class TranslationFields extends StatefulWidget {
  final String english, turkish;
  final FormFieldValidator<String> validateEnglish;
  final ValueChanged<String> saveEnglish, saveTurkish;
  const TranslationFields({super.key, required this.english, required this.turkish,
    required this.validateEnglish, required this.saveEnglish, required this.saveTurkish});

  @override
  State<TranslationFields> createState() => _TranslationFieldsState();
}

class _TranslationFieldsState extends State<TranslationFields> {
  late final english = TextEditingController(text: widget.english);
  late final turkish = TextEditingController(text: widget.turkish);
  bool loading = false;
  String? message;

  Future<void> suggest() async {
    final source = english.text.trim();
    final previous = turkish.text;
    if (source.isEmpty) {
      setState(() => message = 'Önce İngilizce kelimeyi yaz.');
      return;
    }
    setState(() { loading = true; message = null; });
    try {
      final result = await TranslationService.suggest(source);
      if (!mounted) return;
      if (english.text.trim() == source && turkish.text == previous) {
        turkish.text = result;
        message = 'Öneriyi kontrol et; istersen düzenle.';
      } else {
        message = 'Metin değişti. Yeniden anlam isteyebilirsin.';
      }
    } catch (_) {
      if (mounted) message = 'Anlam alınamadı. İnterneti veya servis limitini kontrol et; elle yazabilirsin.';
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() { english.dispose(); turkish.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextFormField(controller: english, decoration: const InputDecoration(
        labelText: 'İngilizce *', border: OutlineInputBorder()),
        validator: widget.validateEnglish, onSaved: (v) => widget.saveEnglish(v!.trim())),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: loading ? null : suggest,
        icon: loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.translate),
        label: Text(loading ? 'Anlam aranıyor…' : 'Türkçe anlam öner (internet)')),
      Text('Bu düğme İngilizce metni MyMemory çeviri servisine gönderir.',
        style: Theme.of(context).textTheme.bodySmall),
      if (message != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(message!)),
      const SizedBox(height: 12),
      TextFormField(controller: turkish, decoration: const InputDecoration(
        labelText: 'Türkçe *', border: OutlineInputBorder()),
        validator: (v) => (v?.trim().isEmpty ?? true) ? 'Bu alanı doldur.' : null,
        onSaved: (v) => widget.saveTurkish(v!.trim())),
      const SizedBox(height: 12),
    ],
  );
}
