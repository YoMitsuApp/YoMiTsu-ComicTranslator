# YoMiTsu-ComicTranslator

Unified Comic Translation SDK & optional companion bridge for **YoMiTsu** (`YoMitsuApp/YoMiTsu`), referencing the architectures of:
- [`koharu-rs/koharu`](https://github.com/koharu-rs/koharu) (Rust ML manga translation pipeline)
- [`meangrinch/MangaTranslator`](https://github.com/meangrinch/MangaTranslator) (speech-bubble + outside-bubble text detection, inpainting, and typesetting)

## Features
- Unified `ComicTranslationEngine` supporting:
  1. **Koharu-compatible REST endpoints** (`/api/v1/translate`, `/api/v1/health`)
  2. **MangaTranslator-compatible REST endpoints** (`/translate/json`)
  3. **Free keyless fallback** translation for pre-extracted OCR / alt text blocks
- Normalized `ComicTextBlock` overlay coordinates (`0.0–1.0`) for vertical/horizontal bubbles and OSB/SFX regions.
- Optional FastAPI bridge scaffold (`bridge_server/server.py`) for local GPU/ONNX hosts.

## Usage
```dart
final engine = ComicTranslationEngine(
  koharuBaseUrl: 'http://127.0.0.1:8765',
);
final result = await engine.translatePage(
  const ComicTranslationRequest(
    imageUrl: 'https://example.com/chapter-1/01.jpg',
    targetLanguage: 'en',
  ),
);
```

## License
MIT
