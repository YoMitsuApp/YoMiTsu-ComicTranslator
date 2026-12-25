/// Normalized bounding box (`0.0`–`1.0` relative to image dimensions).
class NormalizedBox {
  const NormalizedBox({
    required this.x,
    required this.y,
    required this.width,
    required this.height,
  });

  final double x;
  final double y;
  final double width;
  final double height;

  factory NormalizedBox.fromJson(Map<String, dynamic> json) => NormalizedBox(
        x: ((json['x'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
        y: ((json['y'] as num?)?.toDouble() ?? 0.0).clamp(0.0, 1.0),
        width: ((json['w'] ?? json['width']) as num?)?.toDouble().clamp(0.0, 1.0) ?? 0.25,
        height: ((json['h'] ?? json['height']) as num?)?.toDouble().clamp(0.0, 1.0) ?? 0.12,
      );

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        'w': width,
        'h': height,
      };
}

/// Detected speech bubble or outside-bubble/SFX text region.
class ComicTextBlock {
  const ComicTextBlock({
    required this.id,
    required this.box,
    required this.sourceText,
    required this.translatedText,
    this.isOutsideBubble = false,
    this.isVertical = false,
    this.confidence = 1.0,
    this.fontHint = 'ComicSans/AnimeAce',
  });

  final String id;
  final NormalizedBox box;
  final String sourceText;
  final String translatedText;
  final bool isOutsideBubble;
  final bool isVertical;
  final double confidence;
  final String fontHint;

  factory ComicTextBlock.fromJson(Map<String, dynamic> json, int index) {
    final boxMap = json['box'] is Map<String, dynamic>
        ? json['box'] as Map<String, dynamic>
        : json;
    return ComicTextBlock(
      id: (json['id'] as String?) ?? 'b_$index',
      box: NormalizedBox.fromJson(boxMap),
      sourceText: (json['source_text'] ?? json['text'] ?? '').toString(),
      translatedText: (json['translated_text'] ?? json['translation'] ?? '').toString(),
      isOutsideBubble: json['is_osb'] as bool? ??
          json['is_outside_bubble'] as bool? ??
          false,
      isVertical: json['is_vertical'] as bool? ?? false,
      confidence: (json['confidence'] as num?)?.toDouble() ?? 1.0,
      fontHint: (json['font_hint'] as String?) ?? 'AnimeAce',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'box': box.toJson(),
        'source_text': sourceText,
        'translated_text': translatedText,
        'is_outside_bubble': isOutsideBubble,
        'is_vertical': isVertical,
        'confidence': confidence,
        'font_hint': fontHint,
      };
}

enum ComicPipelineBackend {
  koharu,
  mangaTranslator,
  keylessFallback,
}

class ComicTranslationRequest {
  const ComicTranslationRequest({
    required this.imageUrl,
    this.imageBase64,
    this.targetLanguage = 'en',
    this.sourceLanguage = 'auto',
    this.includeOutsideBubbleSfx = true,
    this.cleaningOnly = false,
    this.fontPack = 'AnimeAce',
    this.headers = const {},
  });

  final String imageUrl;
  final String? imageBase64;
  final String targetLanguage;
  final String sourceLanguage;
  final bool includeOutsideBubbleSfx;
  final bool cleaningOnly;
  final String fontPack;
  final Map<String, String> headers;
}

class ComicTranslationResult {
  const ComicTranslationResult({
    required this.backend,
    required this.imageUrl,
    required this.targetLanguage,
    required this.blocks,
    this.cleanedImageBase64,
    this.errorMessage,
  });

  final ComicPipelineBackend backend;
  final String imageUrl;
  final String targetLanguage;
  final List<ComicTextBlock> blocks;
  final String? cleanedImageBase64;
  final String? errorMessage;

  bool get ok => errorMessage == null;
}
