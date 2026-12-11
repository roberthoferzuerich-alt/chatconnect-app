import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Service zum schönen Formatieren von Raw-Markdown-Nachrichten (inkl. Bildern)
/// als PDF-Dokument und direktem Senden an den System-Drucker.
class MarkdownPrintService {
  static const String _serverBaseUrl = 'https://rhz.internet-box.ch:8443';

  static final PdfColor _accentColor = PdfColor.fromHex('#00A884');
  static final PdfColor _headingColor = PdfColor.fromHex('#0F766E');
  static final PdfColor _textColor = PdfColor.fromHex('#1F2937');
  static final PdfColor _mutedColor = PdfColor.fromHex('#6B7280');
  static final PdfColor _quoteBg = PdfColor.fromHex('#F0FDFA');
  static final PdfColor _codeBg = PdfColor.fromHex('#F3F4F6');
  static final PdfColor _borderColor = PdfColor.fromHex('#E5E7EB');

  /// Öffnet den nativen Druckdialog mit der schön formatierten Markdown-Nachricht.
  static Future<void> printMarkdownMessage({
    required String rawMarkdown,
    required String senderName,
    DateTime? createdAt,
    String? attachedImageUrl,
    Dio? dio,
    double baseFontSize = 12.0,
    bool includeCoverPage = false,
    String imagePrintSize = 'gross',
  }) async {
    final pdfBytes = await buildPdfBytes(
      rawMarkdown: rawMarkdown,
      senderName: senderName,
      createdAt: createdAt,
      attachedImageUrl: attachedImageUrl,
      dio: dio,
      baseFontSize: baseFontSize,
      includeCoverPage: includeCoverPage,
      imagePrintSize: imagePrintSize,
    );

    final docTitle = _extractDocumentTitle(rawMarkdown, senderName);
    await Printing.layoutPdf(
      name: '$docTitle.pdf',
      onLayout: (PdfPageFormat format) async => pdfBytes,
    );
  }

  /// Erzeugt die fertigen PDF-Bytes aus Raw Markdown + eingebetteten/angehängten Bildern.
  static Future<Uint8List> buildPdfBytes({
    required String rawMarkdown,
    required String senderName,
    DateTime? createdAt,
    String? attachedImageUrl,
    Dio? dio,
    PdfPageFormat pageFormat = PdfPageFormat.a4,
    bool loadGoogleFonts = true,
    double baseFontSize = 12.0,
    bool includeCoverPage = false,
    String imagePrintSize = 'gross',
  }) async {
    final fontSize = baseFontSize.clamp(10.0, 22.0).toDouble();
    final normalizedMd = _normalizeHtmlImages(rawMarkdown.trim());

    // 1. Alle Bild-URLs sammeln (Anhang + Markdown-Bilder) und vorab laden
    final imageUrls = <String>{};
    if (attachedImageUrl != null && attachedImageUrl.trim().isNotEmpty) {
      imageUrls.add(resolveImageUrl(attachedImageUrl));
    }
    imageUrls.addAll(_extractMarkdownImageUrls(normalizedMd));

    final loadedImages = await _preloadImages(imageUrls, dio: dio);

    // 2. Schriften laden (mit sicherem Offline-Fallback)
    final fonts = await _loadFonts(loadGoogleFonts: loadGoogleFonts);

    // 3. Markdown parsen
    final mdDoc = md.Document(
      extensionSet: md.ExtensionSet.gitHubWeb,
      encodeHtml: false,
    );
    final nodes = mdDoc.parseLines(const LineSplitter().convert(normalizedMd));

    // 4. PDF-Dokument zusammenbauen
    final pdf = pw.Document(
      title: _extractDocumentTitle(normalizedMd, senderName),
      author: senderName,
      creator: 'ChatConnect',
    );

    final theme = pw.ThemeData.withFont(
      base: fonts.regular,
      bold: fonts.bold,
      italic: fonts.italic,
      boldItalic: fonts.boldItalic,
      fontFallback: fonts.fallbacks,
    );

    final dateStr = createdAt != null
        ? DateFormat('dd.MM.yyyy, HH:mm').format(createdAt.toLocal())
        : DateFormat('dd.MM.yyyy, HH:mm').format(DateTime.now());

    final contentWidgets = <pw.Widget>[
      // Dezenter Kopfbalken auf der ersten Seite
      _buildHeaderBanner(
        senderName: senderName,
        dateStr: dateStr,
        fonts: fonts,
      ),
      pw.SizedBox(height: 16),
    ];

    // Falls ein direkt angehängtes Bild (msg.imageUrl) vorhanden ist
    if (attachedImageUrl != null && attachedImageUrl.trim().isNotEmpty) {
      final resolved = resolveImageUrl(attachedImageUrl);
      contentWidgets.add(
        _buildImageWidget(
          url: resolved,
          altText: '',
          loadedImages: loadedImages,
          fonts: fonts,
          imagePrintSize: imagePrintSize,
        ),
      );
      contentWidgets.add(pw.SizedBox(height: 14));
    }

    // Markdown-AST in PDF-Widgets umwandeln
    for (final node in nodes) {
      contentWidgets.addAll(
        _buildBlockWidgets(
          node,
          loadedImages: loadedImages,
          fonts: fonts,
          baseFontSize: fontSize,
          imagePrintSize: imagePrintSize,
        ),
      );
    }

    // 5. Optionales Deckblatt voranstellen
    if (includeCoverPage) {
      final coverTitle = _extractCoverTitle(normalizedMd, senderName);
      pw.MemoryImage? coverImage;
      if (attachedImageUrl != null && attachedImageUrl.trim().isNotEmpty) {
        coverImage = loadedImages[resolveImageUrl(attachedImageUrl)];
      }
      if (coverImage == null) {
        for (final imgUrl in imageUrls) {
          if (loadedImages[imgUrl] != null) {
            coverImage = loadedImages[imgUrl];
            break;
          }
        }
      }

      pdf.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: const pw.EdgeInsets.all(36),
          theme: theme,
          build: (context) => _buildCoverPage(
            title: coverTitle,
            senderName: senderName,
            dateStr: dateStr,
            coverImage: coverImage,
            fonts: fonts,
          ),
        ),
      );
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: pageFormat,
        margin: const pw.EdgeInsets.fromLTRB(44, 44, 44, 48),
        theme: theme,
        footer: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 12),
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: _borderColor, width: 0.6),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'ChatConnect • $senderName',
                style: pw.TextStyle(fontSize: 8.5, color: _mutedColor),
              ),
              pw.Text(
                'Seite ${context.pageNumber} von ${context.pagesCount}',
                style: pw.TextStyle(fontSize: 8.5, color: _mutedColor),
              ),
            ],
          ),
        ),
        build: (context) => contentWidgets,
      ),
    );

    return pdf.save();
  }

  /// Löst relative Server-Pfade (z. B. `chat_images/foo.jpg` oder `/storage/...`)
  /// in vollständige URLs auf.
  static String resolveImageUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('data:image/')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) {
      return '$_serverBaseUrl$trimmed';
    }
    return '$_serverBaseUrl/storage/$trimmed';
  }

  /// Konvertiert einfache HTML `<img>`-Tags in Markdown-Bildsyntax, damit der
  /// Markdown-Parser sie einheitlich verarbeiten kann.
  static String _normalizeHtmlImages(String input) {
    final imgTagRegex = RegExp(
      r'''<img\s+[^>]*src=["']([^"']+)["'][^>]*>''',
      caseSensitive: false,
    );
    return input.replaceAllMapped(imgTagRegex, (match) {
      final fullTag = match.group(0) ?? '';
      final src = match.group(1) ?? '';
      final altMatch = RegExp(
        r'''alt=["']([^"']*)["']''',
        caseSensitive: false,
      ).firstMatch(fullTag);
      final alt = altMatch?.group(1) ?? '';
      return '\n\n![$alt]($src)\n\n';
    });
  }

  /// Extrahiert alle Bild-URLs aus Markdown `![alt](url "optional title")`.
  static Set<String> _extractMarkdownImageUrls(String markdownText) {
    final urls = <String>{};
    final regex = RegExp(r'!\[[^\]]*\]\(([^)\s]+)(?:\s+"[^"]*")?\)');
    for (final match in regex.allMatches(markdownText)) {
      final rawUrl = match.group(1);
      if (rawUrl != null && rawUrl.isNotEmpty) {
        urls.add(resolveImageUrl(rawUrl));
      }
    }
    return urls;
  }

  static Future<Map<String, pw.MemoryImage>> _preloadImages(
    Set<String> urls, {
    Dio? dio,
  }) async {
    if (urls.isEmpty) return {};
    final client =
        dio ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 12),
            receiveTimeout: const Duration(seconds: 12),
          ),
        );

    final result = <String, pw.MemoryImage>{};

    await Future.wait(
      urls.map((url) async {
        try {
          Uint8List? bytes;
          if (url.startsWith('data:image/')) {
            final commaIndex = url.indexOf(',');
            if (commaIndex != -1) {
              bytes = base64Decode(url.substring(commaIndex + 1));
            }
          } else {
            final response = await client.get<List<int>>(
              url,
              options: Options(
                responseType: ResponseType.bytes,
                receiveTimeout: const Duration(seconds: 12),
              ),
            );
            if (response.data != null && response.data!.isNotEmpty) {
              bytes = Uint8List.fromList(response.data!);
            }
          }

          if (bytes != null && bytes.isNotEmpty) {
            result[url] = pw.MemoryImage(bytes);
          }
        } catch (_) {
          // Fehlerhafte oder nicht erreichbare Bilder überspringen,
          // im PDF wird stattdessen ein dezenter Platzhalter angezeigt.
        }
      }),
    );

    return result;
  }

  static Future<_PdfFonts> _loadFonts({required bool loadGoogleFonts}) async {
    if (!loadGoogleFonts) {
      return _PdfFonts.fallback();
    }
    try {
      final regular = await PdfGoogleFonts.nunitoRegular();
      final bold = await PdfGoogleFonts.nunitoBold();
      final italic = await PdfGoogleFonts.nunitoItalic();
      final boldItalic = await PdfGoogleFonts.nunitoBoldItalic();
      final mono = await PdfGoogleFonts.jetBrainsMonoRegular();

      final fallbacks = <pw.Font>[];
      try {
        fallbacks.add(await PdfGoogleFonts.notoColorEmoji());
      } catch (_) {}
      try {
        fallbacks.add(await PdfGoogleFonts.notoSansSymbols2Regular());
      } catch (_) {}

      return _PdfFonts(
        regular: regular,
        bold: bold,
        italic: italic,
        boldItalic: boldItalic,
        mono: mono,
        fallbacks: fallbacks,
      );
    } catch (_) {
      return _PdfFonts.fallback();
    }
  }

  static String _extractDocumentTitle(String markdownText, String senderName) {
    final headingMatch = RegExp(
      r'^\s*#{1,3}\s+(.+)$',
      multiLine: true,
    ).firstMatch(markdownText);
    final rawTitle = headingMatch?.group(1)?.trim() ?? 'ChatConnect_$senderName';
    final cleaned = rawTitle
        .replaceAll(RegExp(r'[*_`#]'), '')
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '')
        .trim();
    if (cleaned.isEmpty) return 'ChatConnect_Dokument';
    return cleaned.length > 60 ? cleaned.substring(0, 60).trim() : cleaned;
  }

  static String _extractCoverTitle(String markdownText, String senderName) {
    final headingMatch = RegExp(
      r'^\s*#{1,3}\s+(.+)$',
      multiLine: true,
    ).firstMatch(markdownText);
    if (headingMatch != null) {
      final raw = headingMatch.group(1)?.trim() ?? '';
      final cleaned = raw.replaceAll(RegExp(r'[*_`#]'), '').trim();
      if (cleaned.isNotEmpty) return cleaned;
    }
    return 'Geschichte von $senderName';
  }

  static pw.Widget _buildCoverPage({
    required String title,
    required String senderName,
    required String dateStr,
    required pw.MemoryImage? coverImage,
    required _PdfFonts fonts,
  }) {
    final softAccent = PdfColor.fromHex('#99F6E4');

    return pw.Container(
      width: double.infinity,
      height: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _accentColor, width: 2.2),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(14)),
      ),
      child: pw.Container(
        width: double.infinity,
        height: double.infinity,
        padding: const pw.EdgeInsets.symmetric(horizontal: 32, vertical: 36),
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          border: pw.Border.all(color: softAccent, width: 1.2),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
        ),
        child: pw.Column(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            // Oberer Badge
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 6,
              ),
              decoration: pw.BoxDecoration(
                color: _quoteBg,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(20)),
                border: pw.Border.all(color: softAccent, width: 0.9),
              ),
              child: pw.Text(
                'ChatConnect • Geschichten & Berichte',
                style: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: 10,
                  color: _headingColor,
                  letterSpacing: 0.8,
                ),
              ),
            ),

            // Titel + optionales Titelbild in der Mitte
            pw.Column(
              mainAxisSize: pw.MainAxisSize.min,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Text(
                  title,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    font: fonts.bold,
                    fontSize: 28,
                    color: _headingColor,
                    lineSpacing: 6,
                  ),
                ),
                pw.SizedBox(height: 16),
                pw.Container(
                  width: 90,
                  height: 3,
                  decoration: pw.BoxDecoration(
                    color: _accentColor,
                    borderRadius: const pw.BorderRadius.all(
                      pw.Radius.circular(2),
                    ),
                  ),
                ),
                if (coverImage != null) ...[
                  pw.SizedBox(height: 28),
                  pw.Container(
                    padding: const pw.EdgeInsets.all(6),
                    decoration: pw.BoxDecoration(
                      color: _quoteBg,
                      borderRadius: const pw.BorderRadius.all(
                        pw.Radius.circular(14),
                      ),
                      border: pw.Border.all(color: softAccent, width: 1.2),
                    ),
                    child: pw.ClipRRect(
                      horizontalRadius: 10,
                      verticalRadius: 10,
                      child: pw.ConstrainedBox(
                        constraints: const pw.BoxConstraints(
                          maxWidth: 340,
                          maxHeight: 280,
                        ),
                        child: pw.Image(coverImage, fit: pw.BoxFit.contain),
                      ),
                    ),
                  ),
                ],
              ],
            ),

            // Unterer Metadaten-Bereich
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 14,
              ),
              decoration: pw.BoxDecoration(
                color: _quoteBg,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(10)),
                border: pw.Border.all(color: softAccent, width: 0.8),
              ),
              child: pw.Column(
                children: [
                  pw.Text(
                    'Erzählt von $senderName',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      font: fonts.bold,
                      fontSize: 12,
                      color: _headingColor,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    dateStr,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      font: fonts.regular,
                      fontSize: 10,
                      color: _mutedColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildHeaderBanner({
    required String senderName,
    required String dateStr,
    required _PdfFonts fonts,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: pw.BoxDecoration(
        color: _quoteBg,
        border: pw.Border(
          left: pw.BorderSide(color: _accentColor, width: 4),
        ),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                senderName,
                style: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: 12,
                  color: _headingColor,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                'Aus ChatConnect gedruckt',
                style: pw.TextStyle(
                  font: fonts.regular,
                  fontSize: 8.5,
                  color: _mutedColor,
                ),
              ),
            ],
          ),
          pw.Text(
            dateStr,
            style: pw.TextStyle(
              font: fonts.regular,
              fontSize: 9,
              color: _mutedColor,
            ),
          ),
        ],
      ),
    );
  }

  static List<pw.Widget> _buildBlockWidgets(
    md.Node node, {
    required Map<String, pw.MemoryImage> loadedImages,
    required _PdfFonts fonts,
    required double baseFontSize,
    String imagePrintSize = 'gross',
    int listDepth = 0,
  }) {
    final lineGap = baseFontSize * 0.32;

    if (node is md.Text) {
      final text = node.text.trim();
      if (text.isEmpty) return const [];
      return [
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 8),
          child: pw.Text(
            text,
            style: pw.TextStyle(
              font: fonts.regular,
              fontSize: baseFontSize,
              lineSpacing: lineGap,
              color: _textColor,
            ),
          ),
        ),
      ];
    }

    if (node is! md.Element) return const [];

    switch (node.tag) {
      case 'h1':
        return [
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 12, bottom: 8),
            padding: const pw.EdgeInsets.only(bottom: 4),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: _accentColor, width: 1.2),
              ),
            ),
            child: pw.RichText(
              text: pw.TextSpan(
                style: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: baseFontSize * 1.55,
                  color: _headingColor,
                ),
                children: _buildInlineSpans(
                  node.children ?? const [],
                  fonts,
                  baseFontSize: baseFontSize,
                ),
              ),
            ),
          ),
        ];

      case 'h2':
        return [
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 12, bottom: 6),
            child: pw.RichText(
              text: pw.TextSpan(
                style: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: baseFontSize * 1.3,
                  color: _headingColor,
                ),
                children: _buildInlineSpans(
                  node.children ?? const [],
                  fonts,
                  baseFontSize: baseFontSize,
                ),
              ),
            ),
          ),
        ];

      case 'h3':
      case 'h4':
      case 'h5':
      case 'h6':
        return [
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 10, bottom: 4),
            child: pw.RichText(
              text: pw.TextSpan(
                style: pw.TextStyle(
                  font: fonts.bold,
                  fontSize: node.tag == 'h3'
                      ? baseFontSize * 1.15
                      : baseFontSize,
                  color: _textColor,
                ),
                children: _buildInlineSpans(
                  node.children ?? const [],
                  fonts,
                  baseFontSize: baseFontSize,
                ),
              ),
            ),
          ),
        ];

      case 'p':
        return _buildParagraphWithImages(
          node.children ?? const [],
          loadedImages: loadedImages,
          fonts: fonts,
          baseFontSize: baseFontSize,
          imagePrintSize: imagePrintSize,
        );

      case 'img':
        final src = resolveImageUrl(node.attributes['src'] ?? '');
        final alt = node.attributes['alt'] ?? '';
        return [
          _buildImageWidget(
            url: src,
            altText: alt,
            loadedImages: loadedImages,
            fonts: fonts,
            imagePrintSize: imagePrintSize,
          ),
        ];

      case 'ul':
      case 'ol':
        return _buildList(
          node,
          ordered: node.tag == 'ol',
          loadedImages: loadedImages,
          fonts: fonts,
          baseFontSize: baseFontSize,
          depth: listDepth,
        );

      case 'blockquote':
        final innerWidgets = <pw.Widget>[];
        for (final child in node.children ?? const <md.Node>[]) {
          innerWidgets.addAll(
            _buildBlockWidgets(
              child,
              loadedImages: loadedImages,
              fonts: fonts,
              baseFontSize: baseFontSize,
              listDepth: listDepth,
            ),
          );
        }
        return [
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 4, bottom: 10),
            padding: const pw.EdgeInsets.fromLTRB(12, 8, 12, 4),
            decoration: pw.BoxDecoration(
              color: _quoteBg,
              border: pw.Border(
                left: pw.BorderSide(color: _accentColor, width: 3),
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: innerWidgets,
            ),
          ),
        ];

      case 'pre':
        final codeText = node.textContent.trimRight();
        return [
          pw.Container(
            width: double.infinity,
            margin: const pw.EdgeInsets.only(top: 4, bottom: 10),
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: _codeBg,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(color: _borderColor, width: 0.7),
            ),
            child: pw.Text(
              codeText,
              style: pw.TextStyle(
                font: fonts.mono,
                fontSize: (baseFontSize * 0.85).clamp(8.5, 18.0),
                lineSpacing: 2,
                color: _textColor,
              ),
            ),
          ),
        ];

      case 'hr':
        return [
          pw.Container(
            margin: const pw.EdgeInsets.symmetric(vertical: 12),
            height: 0.8,
            color: _borderColor,
          ),
        ];

      case 'table':
        return [_buildTable(node, fonts, baseFontSize: baseFontSize)];

      default:
        final children = node.children ?? const <md.Node>[];
        if (children.isEmpty) return const [];
        final widgets = <pw.Widget>[];
        for (final child in children) {
          widgets.addAll(
            _buildBlockWidgets(
              child,
              loadedImages: loadedImages,
              fonts: fonts,
              baseFontSize: baseFontSize,
              listDepth: listDepth,
            ),
          );
        }
        return widgets;
    }
  }

  /// Rendert einen Absatz (`<p>`), teilt ihn aber sauber auf, wenn Bilder
  /// (`<img>`) enthalten sind, sodass Bilder als große Block-Elemente erscheinen.
  static List<pw.Widget> _buildParagraphWithImages(
    List<md.Node> children, {
    required Map<String, pw.MemoryImage> loadedImages,
    required _PdfFonts fonts,
    required double baseFontSize,
    String imagePrintSize = 'gross',
  }) {
    final widgets = <pw.Widget>[];
    final currentInline = <md.Node>[];

    void flushInline() {
      if (currentInline.isEmpty) return;
      final spans = _buildInlineSpans(
        currentInline,
        fonts,
        baseFontSize: baseFontSize,
      );
      final hasVisibleText = spans.any(
        (s) => s is pw.TextSpan && (s.toPlainText().trim().isNotEmpty),
      );
      if (hasVisibleText) {
        widgets.add(
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 8),
            child: pw.RichText(
              text: pw.TextSpan(
                style: pw.TextStyle(
                  font: fonts.regular,
                  fontSize: baseFontSize,
                  lineSpacing: baseFontSize * 0.32,
                  color: _textColor,
                ),
                children: spans,
              ),
            ),
          ),
        );
      }
      currentInline.clear();
    }

    for (final child in children) {
      if (child is md.Element && child.tag == 'img') {
        flushInline();
        final src = resolveImageUrl(child.attributes['src'] ?? '');
        final alt = child.attributes['alt'] ?? '';
        widgets.add(
          _buildImageWidget(
            url: src,
            altText: alt,
            loadedImages: loadedImages,
            fonts: fonts,
            imagePrintSize: imagePrintSize,
          ),
        );
      } else {
        currentInline.add(child);
      }
    }
    flushInline();
    return widgets;
  }

  static List<pw.Widget> _buildList(
    md.Element listElement, {
    required bool ordered,
    required Map<String, pw.MemoryImage> loadedImages,
    required _PdfFonts fonts,
    required double baseFontSize,
    required int depth,
  }) {
    final widgets = <pw.Widget>[];
    final items = (listElement.children ?? const <md.Node>[])
        .whereType<md.Element>()
        .where((e) => e.tag == 'li')
        .toList();

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final bullet = ordered ? '${i + 1}.' : '•';

      final inlineNodes = <md.Node>[];
      final nestedBlocks = <md.Node>[];
      for (final child in item.children ?? const <md.Node>[]) {
        if (child is md.Element &&
            const {
              'ul',
              'ol',
              'p',
              'blockquote',
              'pre',
              'img',
            }.contains(child.tag)) {
          nestedBlocks.add(child);
        } else {
          inlineNodes.add(child);
        }
      }

      final itemContent = <pw.Widget>[];
      if (inlineNodes.isNotEmpty) {
        itemContent.add(
          pw.RichText(
            text: pw.TextSpan(
              style: pw.TextStyle(
                font: fonts.regular,
                fontSize: baseFontSize,
                lineSpacing: baseFontSize * 0.28,
                color: _textColor,
              ),
              children: _buildInlineSpans(
                inlineNodes,
                fonts,
                baseFontSize: baseFontSize,
              ),
            ),
          ),
        );
      }
      for (final nested in nestedBlocks) {
        itemContent.addAll(
          _buildBlockWidgets(
            nested,
            loadedImages: loadedImages,
            fonts: fonts,
            baseFontSize: baseFontSize,
            listDepth: depth + 1,
          ),
        );
      }

      widgets.add(
        pw.Padding(
          padding: pw.EdgeInsets.only(
            left: 12.0 + depth * 14.0,
            bottom: 4,
          ),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.SizedBox(
                width: ordered ? baseFontSize * 1.8 : baseFontSize * 1.1,
                child: pw.Text(
                  bullet,
                  style: pw.TextStyle(
                    font: fonts.bold,
                    fontSize: baseFontSize,
                    color: _accentColor,
                  ),
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: itemContent,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (depth == 0) {
      widgets.add(pw.SizedBox(height: 6));
    }
    return widgets;
  }

  static pw.Widget _buildImageWidget({
    required String url,
    required String altText,
    required Map<String, pw.MemoryImage> loadedImages,
    required _PdfFonts fonts,
    String imagePrintSize = 'gross',
  }) {
    final image = loadedImages[url];
    if (image == null) {
      return pw.Container(
        margin: const pw.EdgeInsets.symmetric(vertical: 8),
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: _codeBg,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
          border: pw.Border.all(color: _borderColor, width: 0.7),
        ),
        child: pw.Text(
          altText.isNotEmpty
              ? 'Bild: $altText (konnte beim Drucken nicht geladen werden)'
              : 'Bild konnte beim Drucken nicht geladen werden',
          style: pw.TextStyle(
            font: fonts.italic,
            fontSize: 9.5,
            color: _mutedColor,
          ),
        ),
      );
    }

    final (double maxW, double maxH) = switch (imagePrintSize) {
      'klein' => (260.0, 220.0),
      'mittel' => (380.0, 360.0),
      _ => (495.0, 620.0),
    };

    return pw.Container(
      margin: const pw.EdgeInsets.symmetric(vertical: 10),
      alignment: pw.Alignment.center,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.ClipRRect(
            horizontalRadius: 8,
            verticalRadius: 8,
            child: pw.ConstrainedBox(
              constraints: pw.BoxConstraints(
                maxWidth: maxW,
                maxHeight: maxH,
              ),
              child: pw.Image(image, fit: pw.BoxFit.contain),
            ),
          ),
          if (altText.trim().isNotEmpty) ...[
            pw.SizedBox(height: 5),
            pw.Text(
              altText.trim(),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                font: fonts.italic,
                fontSize: 9,
                color: _mutedColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  static pw.Widget _buildTable(
    md.Element tableElement,
    _PdfFonts fonts, {
    required double baseFontSize,
  }) {
    final rows = <pw.TableRow>[];

    void addSection(md.Element section, {required bool isHeader}) {
      for (final tr in (section.children ?? const <md.Node>[])
          .whereType<md.Element>()
          .where((e) => e.tag == 'tr')) {
        final cells = (tr.children ?? const <md.Node>[])
            .whereType<md.Element>()
            .where((e) => e.tag == 'th' || e.tag == 'td')
            .map(
              (cell) => pw.Padding(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 5,
                ),
                child: pw.RichText(
                  text: pw.TextSpan(
                    style: pw.TextStyle(
                      font: isHeader ? fonts.bold : fonts.regular,
                      fontSize: (baseFontSize * 0.88).clamp(9.0, 18.0),
                      color: _textColor,
                    ),
                    children: _buildInlineSpans(
                      cell.children ?? const [],
                      fonts,
                      baseFontSize: baseFontSize,
                    ),
                  ),
                ),
              ),
            )
            .toList();

        if (cells.isNotEmpty) {
          rows.add(
            pw.TableRow(
              decoration: isHeader
                  ? pw.BoxDecoration(color: _quoteBg)
                  : null,
              children: cells,
            ),
          );
        }
      }
    }

    for (final child in (tableElement.children ?? const <md.Node>[])
        .whereType<md.Element>()) {
      if (child.tag == 'thead') {
        addSection(child, isHeader: true);
      } else if (child.tag == 'tbody') {
        addSection(child, isHeader: false);
      }
    }

    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 4, bottom: 12),
      child: pw.Table(
        border: pw.TableBorder.all(color: _borderColor, width: 0.7),
        children: rows,
      ),
    );
  }

  static List<pw.InlineSpan> _buildInlineSpans(
    List<md.Node> nodes,
    _PdfFonts fonts, {
    required double baseFontSize,
    bool isBold = false,
    bool isItalic = false,
    bool isStrike = false,
  }) {
    final spans = <pw.InlineSpan>[];

    for (final node in nodes) {
      if (node is md.Text) {
        final font = isBold && isItalic
            ? fonts.boldItalic
            : isBold
            ? fonts.bold
            : isItalic
            ? fonts.italic
            : fonts.regular;
        spans.add(
          pw.TextSpan(
            text: _decodeHtmlEntities(node.text),
            style: pw.TextStyle(
              font: font,
              decoration: isStrike ? pw.TextDecoration.lineThrough : null,
            ),
          ),
        );
      } else if (node is md.Element) {
        switch (node.tag) {
          case 'strong':
          case 'b':
            spans.addAll(
              _buildInlineSpans(
                node.children ?? const [],
                fonts,
                baseFontSize: baseFontSize,
                isBold: true,
                isItalic: isItalic,
                isStrike: isStrike,
              ),
            );
            break;
          case 'em':
          case 'i':
            spans.addAll(
              _buildInlineSpans(
                node.children ?? const [],
                fonts,
                baseFontSize: baseFontSize,
                isBold: isBold,
                isItalic: true,
                isStrike: isStrike,
              ),
            );
            break;
          case 'del':
          case 's':
            spans.addAll(
              _buildInlineSpans(
                node.children ?? const [],
                fonts,
                baseFontSize: baseFontSize,
                isBold: isBold,
                isItalic: isItalic,
                isStrike: true,
              ),
            );
            break;
          case 'code':
            spans.add(
              pw.TextSpan(
                text: ' ${_decodeHtmlEntities(node.textContent)} ',
                style: pw.TextStyle(
                  font: fonts.mono,
                  fontSize: (baseFontSize * 0.88).clamp(9.0, 18.0),
                  color: _headingColor,
                  background: pw.BoxDecoration(color: _codeBg),
                ),
              ),
            );
            break;
          case 'a':
            final label = _decodeHtmlEntities(node.textContent);
            spans.add(
              pw.TextSpan(
                text: label,
                style: pw.TextStyle(
                  font: isBold ? fonts.bold : fonts.regular,
                  color: _headingColor,
                  decoration: pw.TextDecoration.underline,
                ),
              ),
            );
            break;
          case 'br':
            spans.add(const pw.TextSpan(text: '\n'));
            break;
          default:
            spans.addAll(
              _buildInlineSpans(
                node.children ?? const [],
                fonts,
                baseFontSize: baseFontSize,
                isBold: isBold,
                isItalic: isItalic,
                isStrike: isStrike,
              ),
            );
        }
      }
    }

    return spans;
  }

  static String _decodeHtmlEntities(String text) {
    return text
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&nbsp;', ' ');
  }
}

class _PdfFonts {
  final pw.Font regular;
  final pw.Font bold;
  final pw.Font italic;
  final pw.Font boldItalic;
  final pw.Font mono;
  final List<pw.Font> fallbacks;

  const _PdfFonts({
    required this.regular,
    required this.bold,
    required this.italic,
    required this.boldItalic,
    required this.mono,
    this.fallbacks = const [],
  });

  factory _PdfFonts.fallback() {
    return _PdfFonts(
      regular: pw.Font.helvetica(),
      bold: pw.Font.helveticaBold(),
      italic: pw.Font.helveticaOblique(),
      boldItalic: pw.Font.helveticaBoldOblique(),
      mono: pw.Font.courier(),
    );
  }
}
