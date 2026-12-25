import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';
import 'package:yomitsu_comic_translator/yomitsu_comic_translator.dart';

void main() {
  test('parses Koharu translate payload into normalized ComicTextBlocks', () async {
    final mock = MockClient((req) async {
      expect(req.url.path, '/api/v1/translate');
      return http.Response(
        jsonEncode({
          'blocks': [
            {
              'id': 'b1',
              'x': 0.1,
              'y': 0.2,
              'w': 0.3,
              'h': 0.15,
              'source_text': 'おはよう',
              'translated_text': 'Good morning',
              'is_outside_bubble': false,
              'is_vertical': true,
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });

    final engine = ComicTranslationEngine(
      koharuBaseUrl: 'http://127.0.0.1:8765/',
      client: mock,
    );
    final res = await engine.translatePage(
      const ComicTranslationRequest(imageUrl: 'https://example.com/p1.jpg'),
    );
    expect(res.ok, isTrue);
    expect(res.backend, ComicPipelineBackend.koharu);
    expect(res.blocks.single.translatedText, 'Good morning');
    expect(res.blocks.single.isVertical, isTrue);
  });

  test('falls back to keyless text translation for pre-detected blocks', () async {
    final mock = MockClient((req) async {
      return http.Response(
        jsonEncode([
          [
            ['Sword Qi', '剑气', null, null, 1],
          ],
        ]),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    });
    final engine = ComicTranslationEngine(client: mock);
    final res = await engine.translatePage(
      const ComicTranslationRequest(imageUrl: 'https://example.com/p2.jpg'),
      preDetectedBlocks: const [
        ComicTextBlock(
          id: 's1',
          box: NormalizedBox(x: 0.2, y: 0.3, width: 0.2, height: 0.1),
          sourceText: '剑气',
          translatedText: '',
        ),
      ],
    );
    expect(res.ok, isTrue);
    expect(res.backend, ComicPipelineBackend.keylessFallback);
    expect(res.blocks.single.translatedText, 'Sword Qi');
  });
}
