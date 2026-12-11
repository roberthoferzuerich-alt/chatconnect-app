import 'dart:convert';
import 'package:app/features/chat/services/markdown_print_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 1x1 rotes PNG als Base64 für Offline-Bildtest
  const samplePngBase64 =
      'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

  group('MarkdownPrintService', () {
    test('resolveImageUrl resolves relative and absolute URLs', () {
      expect(
        MarkdownPrintService.resolveImageUrl('chat_images/karotte.png'),
        'https://rhz.internet-box.ch:8443/storage/chat_images/karotte.png',
      );
      expect(
        MarkdownPrintService.resolveImageUrl('/storage/chat_images/karotte.png'),
        'https://rhz.internet-box.ch:8443/storage/chat_images/karotte.png',
      );
      expect(
        MarkdownPrintService.resolveImageUrl('https://example.com/pic.jpg'),
        'https://example.com/pic.jpg',
      );
      expect(
        MarkdownPrintService.resolveImageUrl(samplePngBase64),
        samplePngBase64,
      );
    });

    test('buildPdfBytes generates valid PDF from rich Markdown with images', () async {
      const storyMarkdown = '''
# Die freche Karotte 🥕

Es war einmal eine **sehr freche** und *mutige* Karotte im Gemüsegarten.

![Die freche Karotte]($samplePngBase64)

## Was sie alles anstellte

- Sie kitzelte den Maulwurf an der Nase
- Sie versteckte die Gießkanne
- Sie tanzte bei Mondschein

> "Wer nicht wagt, der nicht knackt!" sagte die Karotte.

1. Erst lachen
2. Dann hüpfen

```
karotte.knacken();
```

<img src="$samplePngBase64" alt="Noch ein Bild" />
''';

      final bytes = await MarkdownPrintService.buildPdfBytes(
        rawMarkdown: storyMarkdown,
        senderName: 'Beifahrer (KI)',
        createdAt: DateTime(2026, 12, 11, 20, 45),
        attachedImageUrl: samplePngBase64,
        loadGoogleFonts: false,
        baseFontSize: 18.0,
        includeCoverPage: true,
      );

      expect(bytes, isNotEmpty);
      final header = ascii.decode(bytes.sublist(0, 5));
      expect(header, '%PDF-');
    });
  });
}
