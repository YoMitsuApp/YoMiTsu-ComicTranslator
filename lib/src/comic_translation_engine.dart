import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// Unified Comic Translation SDK bridging:
/// 1. Local/remote **Koharu** servers (`koharu-rs/koharu` REST pipeline)
/// 2. Local/remote **MangaTranslator** servers (`meangrinch/MangaTranslator`)
/// 3. Free keyless fallback translator for pre-extracted OCR / alt text blocks.
class ComicTranslationEngine {
  ComicTranslationEngine({
    this.koharuBaseUrl,
    this.mangaTranslatorBaseUrl,
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String? koharuBaseUrl;
  final String? mangaTranslatorBaseUrl;
  final http.Client _client;

  String get _normalizedKoharu =>
      (koharuBaseUrl ?? '').trim().replaceAll(RegExp(r'/+$'), '');

  String get _normalizedMangaTranslator =>
      (mangaTranslatorBaseUrl ?? '').trim().replaceAll(RegExp(r'/+$'), '');

  /// Health-checks the configured local/remote ML server.
  Future<bool> checkServerHealth(String baseUrl) async {
    final clean = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (clean.isEmpty) return false;
    for (final path in const ['/api/v1/health', '/health', '/']) {
      try {
        final r = await _client
            .get(Uri.parse('$clean$path'))
            .timeout(const Duration(seconds: 4));
        if (r.statusCode >= 200 && r.statusCode < 400) return true;
      } catch (_) {}
    }
    return false;
  }

  /// Translates a comic page using Koharu -> MangaTranslator -> Keyless fallback.
  Future<ComicTranslationResult> translatePage(
    ComicTranslationRequest req, {
    List<ComicTextBlock> preDetectedBlocks = const [],
  }) async {
    if (_normalizedKoharu.isNotEmpty) {
      final res = await _callKoharu(_normalizedKoharu, req);
      if (res.ok) return res;
    }
    if (_normalizedMangaTranslator.isNotEmpty) {
      final res = await _callMangaTranslator(_normalizedMangaTranslator, req);
      if (res.ok) return res;
    }
    if (preDetectedBlocks.isNotEmpty) {
      return _translateBlocksKeyless(req, preDetectedBlocks);
    }
    return ComicTranslationResult(
      backend: ComicPipelineBackend.keylessFallback,
      imageUrl: req.imageUrl,
      targetLanguage: req.targetLanguage,
      blocks: const [],
      errorMessage:
          'Configure a local Koharu / MangaTranslator endpoint in Comic Translator Settings '
          'for on-image bubble detection & inpainting, or provide OCR text blocks.',
    );
  }

  /// Translates raw OCR / caption strings via the free keyless Google endpoint.
  Future<String> translateTextKeyless(
    String text, {
    String sourceLang = 'auto',
    String targetLang = 'en',
  }) async {
    if (text.trim().isEmpty) return text;
    try {
      final uri = Uri.https('translate.googleapis.com', '/translate_a/single', {
        'client': 'gtx',
        'sl': sourceLang,
        'tl': targetLang,
        'dt': 't',
        'q': text,
      });
      final resp = await _client
          .get(uri, headers: const {'User-Agent': 'YoMiTsu-ComicTranslator/1.0'})
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return text;
      final parsed = jsonDecode(utf8.decode(resp.bodyBytes));
      if (parsed is! List || parsed.isEmpty || parsed.first is! List) return text;
      final buf = StringBuffer();
      for (final seg in parsed.first as List) {
        if (seg is List && seg.isNotEmpty && seg.first != null) {
          buf.write(seg.first.toString());
        }
      }
      final out = buf.toString().trim();
      return out.isEmpty ? text : out;
    } catch (_) {
      return text;
    }
  }

  Future<ComicTranslationResult> _callKoharu(
    String baseUrl,
    ComicTranslationRequest req,
  ) async {
    try {
      final resp = await _client
          .post(
            Uri.parse('$baseUrl/api/v1/translate'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'image_url': req.imageUrl,
              if (req.imageBase64 != null) 'image_base64': req.imageBase64,
              'source_language': req.sourceLanguage,
              'target_language': req.targetLanguage,
              'include_osb_sfx': req.includeOutsideBubbleSfx,
              'cleaning_only': req.cleaningOnly,
              'font_pack': req.fontPack,
              'headers': req.headers,
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode != 200) {
        return ComicTranslationResult(
          backend: ComicPipelineBackend.koharu,
          imageUrl: req.imageUrl,
          targetLanguage: req.targetLanguage,
          blocks: const [],
          errorMessage: 'Koharu returned HTTP ${resp.statusCode}',
        );
      }
      final json = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      final rawBlocks = (json['blocks'] as List<dynamic>?) ?? const [];
      return ComicTranslationResult(
        backend: ComicPipelineBackend.koharu,
        imageUrl: req.imageUrl,
        targetLanguage: req.targetLanguage,
        blocks: [
          for (var i = 0; i < rawBlocks.length; i++)
            if (rawBlocks[i] is Map<String, dynamic>)
              ComicTextBlock.fromJson(rawBlocks[i] as Map<String, dynamic>, i),
        ],
        cleanedImageBase64: json['cleaned_image_base64'] as String?,
      );
    } catch (e) {
      return ComicTranslationResult(
        backend: ComicPipelineBackend.koharu,
        imageUrl: req.imageUrl,
        targetLanguage: req.targetLanguage,
        blocks: const [],
        errorMessage: 'Koharu request failed: $e',
      );
    }
  }

  Future<ComicTranslationResult> _callMangaTranslator(
    String baseUrl,
    ComicTranslationRequest req,
  ) async {
    try {
      final resp = await _client
          .post(
            Uri.parse('$baseUrl/translate/json'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'image_url': req.imageUrl,
              if (req.imageBase64 != null) 'image': req.imageBase64,
              'target_lang': req.targetLanguage,
              'include_outside_text': req.includeOutsideBubbleSfx,
              'inpaint_only': req.cleaningOnly,
              'font': req.fontPack,
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (resp.statusCode != 200) {
        return ComicTranslationResult(
          backend: ComicPipelineBackend.mangaTranslator,
          imageUrl: req.imageUrl,
          targetLanguage: req.targetLanguage,
          blocks: const [],
          errorMessage: 'MangaTranslator returned HTTP ${resp.statusCode}',
        );
      }
      final json = jsonDecode(utf8.decode(resp.bodyBytes)) as Map<String, dynamic>;
      final rawBlocks =
          (json['translations'] ?? json['blocks']) as List<dynamic>? ?? const [];
      return ComicTranslationResult(
        backend: ComicPipelineBackend.mangaTranslator,
        imageUrl: req.imageUrl,
        targetLanguage: req.targetLanguage,
        blocks: [
          for (var i = 0; i < rawBlocks.length; i++)
            if (rawBlocks[i] is Map<String, dynamic>)
              ComicTextBlock.fromJson(rawBlocks[i] as Map<String, dynamic>, i),
        ],
        cleanedImageBase64: (json['inpainted_image'] ?? json['cleaned_image_base64']) as String?,
      );
    } catch (e) {
      return ComicTranslationResult(
        backend: ComicPipelineBackend.mangaTranslator,
        imageUrl: req.imageUrl,
        targetLanguage: req.targetLanguage,
        blocks: const [],
        errorMessage: 'MangaTranslator request failed: $e',
      );
    }
  }

  Future<ComicTranslationResult> _translateBlocksKeyless(
    ComicTranslationRequest req,
    List<ComicTextBlock> blocks,
  ) async {
    final out = <ComicTextBlock>[];
    for (final b in blocks) {
      if (b.isOutsideBubble && !req.includeOutsideBubbleSfx) continue;
      final tr = req.cleaningOnly
          ? ''
          : await translateTextKeyless(
              b.sourceText,
              sourceLang: req.sourceLanguage,
              targetLang: req.targetLanguage,
            );
      out.add(
        ComicTextBlock(
          id: b.id,
          box: b.box,
          sourceText: b.sourceText,
          translatedText: tr,
          isOutsideBubble: b.isOutsideBubble,
          isVertical: b.isVertical,
          confidence: b.confidence,
          fontHint: req.fontPack,
        ),
      );
    }
    return ComicTranslationResult(
      backend: ComicPipelineBackend.keylessFallback,
      imageUrl: req.imageUrl,
      targetLanguage: req.targetLanguage,
      blocks: out,
    );
  }
}
