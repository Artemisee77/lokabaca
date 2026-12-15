import 'package:google_mlkit_translation/google_mlkit_translation.dart';
import 'package:pdfrx/pdfrx.dart';
import 'db_service.dart';

class TranslationResult {
  final String text;
  final bool fromCache;
  final bool isEmptyText;

  const TranslationResult({
    required this.text,
    this.fromCache = false,
    this.isEmptyText = false,
  });
}

class TranslationService {
  TranslationService._();
  static final TranslationService instance = TranslationService._();

  final OnDeviceTranslatorModelManager _modelManager = OnDeviceTranslatorModelManager();
  OnDeviceTranslator? _enToId;

  Future<bool> areEnIdModelsDownloaded() async {
    final en = await _modelManager.isModelDownloaded(TranslateLanguage.english.bcpCode);
    final id = await _modelManager.isModelDownloaded(TranslateLanguage.indonesian.bcpCode);
    return en && id;
  }

  Future<bool> downloadEnIdModels() async {
    final enOk = await _modelManager.isModelDownloaded(TranslateLanguage.english.bcpCode) ||
        await _modelManager.downloadModel(
          TranslateLanguage.english.bcpCode,
          isWifiRequired: false,
        );
    final idOk = await _modelManager.isModelDownloaded(TranslateLanguage.indonesian.bcpCode) ||
        await _modelManager.downloadModel(
          TranslateLanguage.indonesian.bcpCode,
          isWifiRequired: false,
        );
    return enOk && idOk;
  }

  OnDeviceTranslator _getTranslator() {
    _enToId ??= OnDeviceTranslator(
      sourceLanguage: TranslateLanguage.english,
      targetLanguage: TranslateLanguage.indonesian,
    );
    return _enToId!;
  }

  /// Cleans PDF line-wraps into readable paragraphs so ML Kit translates full sentences smoothly.
  List<String> _extractParagraphs(String rawText) {
    final normalized = rawText.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();
    if (normalized.isEmpty) return [];

    // Split on blank lines first; if none, group lines intelligently by sentence endings.
    final rawBlocks = normalized.split(RegExp(r'\n\s*\n'));
    final paragraphs = <String>[];

    for (final block in rawBlocks) {
      final lines = block.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
      if (lines.isEmpty) continue;

      final buffer = StringBuffer();
      for (int i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (buffer.isEmpty) {
          buffer.write(line);
        } else {
          final current = buffer.toString();
          if (current.endsWith('-') && !current.endsWith(' -')) {
            // Re-join hyphenated word across line break
            final trimmed = current.substring(0, current.length - 1);
            buffer
              ..clear()
              ..write(trimmed)
              ..write(line);
          } else {
            buffer.write(' $line');
          }
        }

        // Flush paragraph if block is getting long and ends a sentence
        final endsSentence = line.endsWith('.') || line.endsWith('!') || line.endsWith('?') || line.endsWith('"') || line.endsWith('”');
        if (endsSentence && buffer.length > 360) {
          paragraphs.add(buffer.toString().trim());
          buffer.clear();
        }
      }
      if (buffer.isNotEmpty) {
        paragraphs.add(buffer.toString().trim());
      }
    }
    return paragraphs;
  }

  Future<TranslationResult> translatePage({
    required int bookId,
    required int pageNumber,
    required PdfDocument document,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final cached = await DbService.instance.getCachedTranslation(bookId, pageNumber);
      if (cached != null && cached.trim().isNotEmpty) {
        return TranslationResult(text: cached, fromCache: true);
      }
    }

    if (pageNumber < 1 || pageNumber > document.pages.length) {
      return const TranslationResult(text: '', isEmptyText: true);
    }

    final page = document.pages[pageNumber - 1];
    final pageText = await page.loadStructuredText();
    final raw = pageText.fullText.trim();
    if (raw.isEmpty) {
      return const TranslationResult(text: '', isEmptyText: true);
    }

    final paragraphs = _extractParagraphs(raw);
    if (paragraphs.isEmpty) {
      return const TranslationResult(text: '', isEmptyText: true);
    }

    final translator = _getTranslator();
    final translatedParagraphs = <String>[];
    for (final p in paragraphs) {
      final t = await translator.translateText(p);
      translatedParagraphs.add(t.trim());
    }

    final fullTranslated = translatedParagraphs.join('\n\n');
    await DbService.instance.saveCachedTranslation(bookId, pageNumber, fullTranslated);
    return TranslationResult(text: fullTranslated, fromCache: false);
  }

  Future<void> close() async {
    await _enToId?.close();
    _enToId = null;
  }
}
