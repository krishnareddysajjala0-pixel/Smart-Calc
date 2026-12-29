import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../engine/calc_engine.dart';
import '../models/app_settings.dart';
import '../models/note_models.dart';
import '../models/theme_presets.dart';
import 'sound_haptic_service.dart';

enum NoteExportFormat { png, pdf }

enum WhatsAppShareFormat { text, png, pdf }

class _RenderedRowSpec {
  final int lineNumber;
  final bool showLineNumber;
  final TextPainter expressionPainter;
  final String formattedResult;
  final bool isSubtotalOrTotal;
  final bool isIntermediate;
  final bool isNegative;
  final double height;

  const _RenderedRowSpec({
    required this.lineNumber,
    required this.showLineNumber,
    required this.expressionPainter,
    required this.formattedResult,
    required this.isSubtotalOrTotal,
    required this.isIntermediate,
    required this.isNegative,
    required this.height,
  });
}

class NoteExportService {
  NoteExportService._();

  static String safeFileBase(String title) {
    final cleaned =
        title.replaceAll(RegExp(r'[^a-zA-Z0-9._ -]+'), '_').trim();
    if (cleaned.isEmpty) return 'Smart_Calc_Note';
    return cleaned.replaceAll(RegExp(r'\s+'), '_');
  }

  /// User-facing status message for non-native/download/fallback export results.
  static String? statusMessageFor({
    required String status,
    required NoteExportFormat format,
    required String title,
    bool toWhatsApp = false,
  }) {
    final ext = format == NoteExportFormat.png ? 'png' : 'pdf';
    final label = format == NoteExportFormat.png ? 'image' : 'PDF';
    final base = safeFileBase(title);
    switch (status) {
      case 'downloaded':
        return toWhatsApp
            ? 'Downloaded $base.$ext — ready to attach in WhatsApp'
            : 'Downloaded $base.$ext';
      case 'fallback_shared':
        return 'WhatsApp is not installed — opening $label share options';
      case 'error':
        return 'Unable to export note as $label.';
      default:
        return null;
    }
  }

  /// Presents a chooser for sending a note to WhatsApp as Text, Image (PNG), or PDF.
  static Future<WhatsAppShareFormat?> pickWhatsAppShareFormat(
    BuildContext context, {
    required String title,
    int voiceMemoCount = 0,
  }) {
    final textSub = voiceMemoCount > 0
        ? 'Note text, results & $voiceMemoCount voice clip(s)'
        : 'Formatted expressions, results & total';
    return showModalBottomSheet<WhatsAppShareFormat>(
      context: context,
      builder: (ctx) => SafeArea(
        key: const Key('whatsapp_share_format_sheet'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              dense: true,
              leading:
                  const Icon(Icons.chat_rounded, color: Color(0xFF25D366)),
              title: const Text(
                'Share to WhatsApp',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Divider(height: 1),
            ListTile(
              dense: true,
              leading: const Icon(Icons.notes_rounded),
              title: const Text('Send as Text'),
              subtitle: Text(textSub),
              onTap: () => Navigator.of(ctx).pop(WhatsAppShareFormat.text),
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.image_outlined),
              title: const Text('Send as Image (PNG)'),
              subtitle: const Text('Sheet image with calculations & total'),
              onTap: () => Navigator.of(ctx).pop(WhatsAppShareFormat.png),
            ),
            ListTile(
              dense: true,
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Send as PDF'),
              subtitle: const Text('Printable A4 PDF document'),
              onTap: () => Navigator.of(ctx).pop(WhatsAppShareFormat.pdf),
            ),
          ],
        ),
      ),
    );
  }

  /// Renders and shares (or downloads on desktop browsers) the note as PNG or PDF.
  static Future<String> exportAndShareNote({
    required NoteExportFormat format,
    required String title,
    required String noteText,
    required SheetEvalResult evalResult,
    required AppSettings settings,
    required CalcThemeColors theme,
    required CalcEngine calcEngine,
    Set<String> knownVars = const {},
    List<UserConstant> userConstants = const [],
    List<UserFunction> userFunctions = const [],
    bool toWhatsApp = false,
  }) async {
    final fileBase = safeFileBase(title);
    final isPng = format == NoteExportFormat.png;
    final bytes = isPng
        ? await renderNoteAsPngBytes(
            title: title,
            noteText: noteText,
            evalResult: evalResult,
            settings: settings,
            theme: theme,
            calcEngine: calcEngine,
            knownVars: knownVars,
            userConstants: userConstants,
            userFunctions: userFunctions,
          )
        : await renderNoteAsPdfBytes(
            title: title,
            noteText: noteText,
            evalResult: evalResult,
            settings: settings,
            calcEngine: calcEngine,
            knownVars: knownVars,
            userConstants: userConstants,
            userFunctions: userFunctions,
          );
    return SoundHapticService.shareAttachment(
      bytes: bytes,
      filename: '$fileBase.${isPng ? 'png' : 'pdf'}',
      mimeType: isPng ? 'image/png' : 'application/pdf',
      title: title,
      toWhatsApp: toWhatsApp,
    );
  }

  /// Renders the evaluated note sheet as a high-resolution PNG image.
  static Future<Uint8List> renderNoteAsPngBytes({
    required String title,
    required String noteText,
    required SheetEvalResult evalResult,
    required AppSettings settings,
    required CalcThemeColors theme,
    required CalcEngine calcEngine,
    Set<String> knownVars = const {},
    List<UserConstant> userConstants = const [],
    List<UserFunction> userFunctions = const [],
  }) async {
    const double width = 1080.0;
    const double outerPad = 40.0;
    const double headerH = 128.0;
    const double footerH = 92.0;
    final palette = _ExportPalette.fromTheme(theme, printFriendly: false);

    final rows = _layoutRows(
      canvasWidth: width - outerPad * 2,
      noteText: noteText,
      evalResult: evalResult,
      settings: settings,
      palette: palette,
      calcEngine: calcEngine,
      knownVars: knownVars,
      userConstants: userConstants,
      userFunctions: userFunctions,
      showLineNumbers: settings.showLineNumbers,
      fontSize: 28.0,
      minRowHeight: 48.0,
    );

    final double bodyHeight =
        rows.fold<double>(28.0, (sum, r) => sum + r.height) + 18.0;
    final double totalHeight = math.max(
      480.0,
      outerPad * 2 + headerH + 20.0 + bodyHeight + 18.0 + footerH,
    );

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, width, totalHeight),
    );

    // Background
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, totalHeight),
      Paint()..color = palette.frameBg,
    );

    final double contentW = width - outerPad * 2;
    _drawHeaderCard(
      canvas: canvas,
      rect: Rect.fromLTWH(outerPad, outerPad, contentW, headerH),
      title: title.trim().isEmpty ? 'Smart Calc Note' : title.trim(),
      formattedTotal: evalResult.formattedTotal,
      lineCount: rows.where((r) => r.showLineNumber).length,
      palette: palette,
    );

    final double sheetTop = outerPad + headerH + 20.0;
    final sheetRect = Rect.fromLTWH(outerPad, sheetTop, contentW, bodyHeight);
    _drawSheetCardBackground(canvas, sheetRect, palette);

    double curY = sheetTop + 14.0;
    for (int i = 0; i < rows.length; i++) {
      _drawSheetRow(
        canvas: canvas,
        row: rows[i],
        left: outerPad,
        top: curY,
        sheetWidth: contentW,
        palette: palette,
        showLineNumbers: settings.showLineNumbers,
        drawDivider: i < rows.length - 1,
        fontSize: 28.0,
      );
      curY += rows[i].height;
    }

    _drawFooterCard(
      canvas: canvas,
      rect: Rect.fromLTWH(
        outerPad,
        sheetTop + bodyHeight + 18.0,
        contentW,
        footerH,
      ),
      formattedTotal: evalResult.formattedTotal,
      palette: palette,
      pageLabel: 'Smart Calc',
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(
      width.round(),
      totalHeight.ceil(),
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        throw StateError('Failed to encode PNG image');
      }
      return data.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  /// Renders the evaluated note sheet into a print-ready multi-page A4 PDF.
  static Future<Uint8List> renderNoteAsPdfBytes({
    required String title,
    required String noteText,
    required SheetEvalResult evalResult,
    required AppSettings settings,
    required CalcEngine calcEngine,
    Set<String> knownVars = const {},
    List<UserConstant> userConstants = const [],
    List<UserFunction> userFunctions = const [],
  }) async {
    const int pageWidthPx = 992; // A4 ratio @ 120 DPI
    const int pageHeightPx = 1403;
    const double outerPad = 48.0;
    const double headerH = 114.0;
    const double grandTotalCardH = 66.0;
    const double pageFooterH = 34.0;
    const double contentW = pageWidthPx - outerPad * 2;
    final palette = _ExportPalette.fromTheme(
      CalcThemePresets.iosTitanium,
      printFriendly: true,
    );

    final rows = _layoutRows(
      canvasWidth: contentW,
      noteText: noteText,
      evalResult: evalResult,
      settings: settings,
      palette: palette,
      calcEngine: calcEngine,
      knownVars: knownVars,
      userConstants: userConstants,
      userFunctions: userFunctions,
      showLineNumbers: settings.showLineNumbers,
      fontSize: 24.0,
      minRowHeight: 42.0,
    );

    // Split rows cleanly across A4 pages, keeping space on the final page
    // to draw the Grand Total card directly beneath the table of contents.
    final pages = <List<_RenderedRowSpec>>[];
    final double firstPageAvail =
        pageHeightPx - outerPad * 2 - headerH - 18.0 - pageFooterH - 14.0;
    final double contPageAvail =
        pageHeightPx - outerPad * 2 - 42.0 - pageFooterH - 14.0;

    var currentPage = <_RenderedRowSpec>[];
    double usedH = 0.0;
    double limit = firstPageAvail;
    for (final row in rows) {
      if (currentPage.isNotEmpty && usedH + row.height > limit) {
        pages.add(currentPage);
        currentPage = <_RenderedRowSpec>[];
        usedH = 0.0;
        limit = contPageAvail;
      }
      currentPage.add(row);
      usedH += row.height;
    }
    if (currentPage.isNotEmpty || pages.isEmpty) {
      pages.add(currentPage);
    }

    final double lastPageAvail =
        pages.length == 1 ? firstPageAvail : contPageAvail;
    double lastRowsH =
        pages.last.fold<double>(20.0, (sum, r) => sum + r.height) + 12.0;
    if (lastRowsH + 14.0 + grandTotalCardH > lastPageAvail &&
        pages.last.length > 1) {
      final spilled = <_RenderedRowSpec>[];
      while (lastRowsH + 14.0 + grandTotalCardH > lastPageAvail &&
          pages.last.length > 1) {
        final moved = pages.last.removeLast();
        lastRowsH -= moved.height;
        spilled.insert(0, moved);
      }
      pages.add(spilled);
    }

    final encodedPages = <Uint8List>[];
    final cleanTitle = title.trim().isEmpty ? 'Smart Calc Note' : title.trim();
    final activeLinesCount = rows.where((r) => r.showLineNumber).length;

    for (int p = 0; p < pages.length; p++) {
      final pageRows = pages[p];
      final isLastPage = p == pages.length - 1;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(
        recorder,
        Rect.fromLTWH(0, 0, pageWidthPx.toDouble(), pageHeightPx.toDouble()),
      );

      canvas.drawRect(
        Rect.fromLTWH(0, 0, pageWidthPx.toDouble(), pageHeightPx.toDouble()),
        Paint()..color = const Color(0xFFFFFFFF),
      );

      double sheetTop;
      if (p == 0) {
        _drawHeaderCard(
          canvas: canvas,
          rect: Rect.fromLTWH(outerPad, outerPad, contentW, headerH),
          title: cleanTitle,
          formattedTotal: evalResult.formattedTotal,
          lineCount: activeLinesCount,
          palette: palette,
        );
        sheetTop = outerPad + headerH + 18.0;
      } else {
        final contTp = TextPainter(
          text: TextSpan(
            text: '$cleanTitle (continued)',
            style: TextStyle(
              color: palette.mutedText,
              fontSize: 20,
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: contentW);
        contTp.paint(canvas, Offset(outerPad, outerPad + 4.0));
        sheetTop = outerPad + 42.0;
      }

      final double maxSheetH = pageHeightPx -
          outerPad -
          pageFooterH -
          14.0 -
          (isLastPage ? grandTotalCardH + 14.0 : 0.0) -
          sheetTop;
      final double rowsH =
          pageRows.fold<double>(20.0, (sum, r) => sum + r.height) + 12.0;
      final double sheetH = math.min(maxSheetH, math.max(rowsH, 92.0));
      _drawSheetCardBackground(
        canvas,
        Rect.fromLTWH(outerPad, sheetTop, contentW, sheetH),
        palette,
      );

      double curY = sheetTop + 10.0;
      for (int i = 0; i < pageRows.length; i++) {
        _drawSheetRow(
          canvas: canvas,
          row: pageRows[i],
          left: outerPad,
          top: curY,
          sheetWidth: contentW,
          palette: palette,
          showLineNumbers: settings.showLineNumbers,
          drawDivider: i < pageRows.length - 1,
          fontSize: 24.0,
        );
        curY += pageRows[i].height;
      }

      if (isLastPage) {
        _drawPdfGrandTotalCard(
          canvas: canvas,
          rect: Rect.fromLTWH(
            outerPad,
            sheetTop + sheetH + 14.0,
            contentW,
            grandTotalCardH,
          ),
          formattedTotal: evalResult.formattedTotal,
          palette: palette,
        );
      }

      _drawFooterCard(
        canvas: canvas,
        rect: Rect.fromLTWH(
          outerPad,
          pageHeightPx - outerPad - pageFooterH,
          contentW,
          pageFooterH,
        ),
        formattedTotal: '',
        palette: palette,
        pageLabel: pages.length > 1
            ? 'Smart Calc • Page ${p + 1} of ${pages.length}'
            : 'Smart Calc',
      );

      final picture = recorder.endRecording();
      final image = await picture.toImage(pageWidthPx, pageHeightPx);
      try {
        final rgba = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        if (rgba == null) {
          throw StateError('Failed to render PDF page image');
        }
        final rgb = _rgbaToOpaqueRgb(rgba.buffer.asUint8List());
        encodedPages.add(packBitsRleEncode(rgb));
      } finally {
        image.dispose();
      }
    }

    return buildPdfFromRleImages(
      encodedPages: encodedPages,
      imageWidthPx: pageWidthPx,
      imageHeightPx: pageHeightPx,
    );
  }

  static List<_RenderedRowSpec> _layoutRows({
    required double canvasWidth,
    required String noteText,
    required SheetEvalResult evalResult,
    required AppSettings settings,
    required _ExportPalette palette,
    required CalcEngine calcEngine,
    required Set<String> knownVars,
    required List<UserConstant> userConstants,
    required List<UserFunction> userFunctions,
    required bool showLineNumbers,
    required double fontSize,
    required double minRowHeight,
  }) {
    final normalized = noteText
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\u2028', '\n')
        .replaceAll('\u2029', '\n');
    final lines = normalized.split('\n');
    final double gutterW = showLineNumbers ? 64.0 : 0.0;
    final double usableW = math.max(200.0, canvasWidth - gutterW - 2.0);
    final double exprMaxW = math.max(120.0, usableW * 0.67 - 36.0);

    final out = <_RenderedRowSpec>[];
    int serialSeq = 0;
    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final hasContent = line.trim().isNotEmpty;
      final displayNo = hasContent ? ++serialSeq : 0;
      final evalLine = i < evalResult.lines.length ? evalResult.lines[i] : null;
      final isBold = settings.boldEditorText;
      final baseStyle = TextStyle(
        fontSize: fontSize,
        fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
        height: 1.38,
        color: palette.editorText,
      );

      final InlineSpan span;
      if (line.isEmpty) {
        span = TextSpan(text: ' ', style: baseStyle);
      } else {
        final tokens = calcEngine.highlightLine(
          line,
          settings: settings,
          knownVars: knownVars,
          userConstants: userConstants,
          userFunctions: userFunctions,
        );
        final children = <InlineSpan>[];
        int cursor = 0;
        for (final t in tokens) {
          if (t.start > cursor) {
            children.add(TextSpan(
              text: line.substring(cursor, t.start),
              style: baseStyle,
            ));
          }
          final color = switch (t.kind) {
            SyntaxTokenKind.normal => palette.editorText,
            SyntaxTokenKind.wordOrComment => palette.commentText,
            SyntaxTokenKind.operatorOrSymbol => palette.opText,
            SyntaxTokenKind.variableOrRef => palette.varText,
            SyntaxTokenKind.keyword => palette.accentColor,
          };
          children.add(TextSpan(
            text: line.substring(t.start, t.end),
            style: baseStyle.copyWith(
              color: color,
              fontWeight: t.kind == SyntaxTokenKind.keyword
                  ? (isBold ? FontWeight.w800 : FontWeight.w700)
                  : (isBold ? FontWeight.w700 : FontWeight.w400),
            ),
          ));
          cursor = t.end;
        }
        if (cursor < line.length) {
          children.add(TextSpan(
            text: line.substring(cursor),
            style: baseStyle,
          ));
        }
        span = TextSpan(style: baseStyle, children: children);
      }

      final tp = TextPainter(
        text: span,
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: exprMaxW);

      final rowH = line.trim().isEmpty
          ? minRowHeight * 0.72
          : math.max(minRowHeight, tp.height + 16.0);

      out.add(_RenderedRowSpec(
        lineNumber: displayNo,
        showLineNumber: hasContent,
        expressionPainter: tp,
        formattedResult: evalLine?.formattedResult ?? '',
        isSubtotalOrTotal:
            (evalLine?.isSubtotal ?? false) || (evalLine?.isTotalKeyword ?? false),
        isIntermediate: evalLine?.isIntermediate ?? false,
        isNegative: (evalLine?.value ?? 0) < 0,
        height: rowH,
      ));
    }
    return out;
  }

  static void _drawHeaderCard({
    required Canvas canvas,
    required Rect rect,
    required String title,
    required String formattedTotal,
    required int lineCount,
    required _ExportPalette palette,
  }) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(20));
    canvas.drawRRect(rrect, Paint()..color = palette.cardBg);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = palette.borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // Orange '=' emblem
    final badgeRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(rect.left + 22, rect.top + (rect.height - 52) / 2, 52, 52),
      const Radius.circular(14),
    );
    canvas.drawRRect(badgeRect, Paint()..color = const Color(0xFFFF8A00));
    final eqTp = TextPainter(
      text: const TextSpan(
        text: '=',
        style: TextStyle(
          color: Colors.white,
          fontSize: 32,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    eqTp.paint(
      canvas,
      Offset(
        badgeRect.left + (badgeRect.width - eqTp.width) / 2,
        badgeRect.top + (badgeRect.height - eqTp.height) / 2 - 2,
      ),
    );

    // Total pill on the right
    final totalText = 'Total: $formattedTotal';
    final totalTp = TextPainter(
      text: TextSpan(
        text: totalText,
        style: TextStyle(
          color: palette.accentColor,
          fontSize: 24,
          fontWeight: FontWeight.w800,
        ),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: rect.width * 0.42);
    final double pillW = totalTp.width + 32;
    const double pillH = 48.0;
    final pillRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        rect.right - 22 - pillW,
        rect.top + (rect.height - pillH) / 2,
        pillW,
        pillH,
      ),
      const Radius.circular(24),
    );
    canvas.drawRRect(
      pillRect,
      Paint()..color = palette.accentColor.withAlpha(28),
    );
    totalTp.paint(
      canvas,
      Offset(
        pillRect.left + 16,
        pillRect.top + (pillH - totalTp.height) / 2,
      ),
    );

    // Title & subtitle on the left
    final double titleLeft = badgeRect.right + 18;
    final double titleMaxW = math.max(120.0, pillRect.left - 16 - titleLeft);
    final titleTp = TextPainter(
      text: TextSpan(
        text: title,
        style: TextStyle(
          color: palette.editorText,
          fontSize: 28,
          fontWeight: FontWeight.w800,
        ),
      ),
      maxLines: 1,
      ellipsis: '...',
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: titleMaxW);

    final subTp = TextPainter(
      text: TextSpan(
        text: '$lineCount active line${lineCount == 1 ? '' : 's'}',
        style: TextStyle(
          color: palette.mutedText,
          fontSize: 19,
          fontWeight: FontWeight.w500,
        ),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: titleMaxW);

    final double stackTop =
        rect.top + (rect.height - (titleTp.height + 4 + subTp.height)) / 2;
    titleTp.paint(canvas, Offset(titleLeft, stackTop));
    subTp.paint(canvas, Offset(titleLeft, stackTop + titleTp.height + 4));
  }

  static void _drawSheetCardBackground(
    Canvas canvas,
    Rect rect,
    _ExportPalette palette,
  ) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(20));
    canvas.drawRRect(rrect, Paint()..color = palette.cardBg);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = palette.borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
  }

  static void _drawSheetRow({
    required Canvas canvas,
    required _RenderedRowSpec row,
    required double left,
    required double top,
    required double sheetWidth,
    required _ExportPalette palette,
    required bool showLineNumbers,
    required bool drawDivider,
    required double fontSize,
  }) {
    final double gutterW = showLineNumbers ? 64.0 : 0.0;
    final double usableW = math.max(200.0, sheetWidth - gutterW - 2.0);
    final double exprColW = usableW * 0.67;
    final double resColW = usableW * 0.33;
    final double exprLeft = left + gutterW + 1.0;
    final double resLeft = exprLeft + exprColW + 1.0;

    if (showLineNumbers && row.showLineNumber) {
      final numTp = TextPainter(
        text: TextSpan(
          text: '${row.lineNumber}',
          style: TextStyle(
            color: palette.gutterText,
            fontSize: fontSize * 0.85,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      numTp.paint(
        canvas,
        Offset(left + (gutterW - numTp.width) / 2, top + 10.0),
      );
    }

    if (showLineNumbers) {
      canvas.drawLine(
        Offset(left + gutterW, top),
        Offset(left + gutterW, top + row.height),
        Paint()
          ..color = palette.ruleColor
          ..strokeWidth = 1.0,
      );
    }

    canvas.drawLine(
      Offset(exprLeft + exprColW, top),
      Offset(exprLeft + exprColW, top + row.height),
      Paint()
        ..color = palette.ruleColor
        ..strokeWidth = 1.0,
    );

    if (row.showLineNumber) {
      row.expressionPainter.paint(canvas, Offset(exprLeft + 16.0, top + 8.0));
    }

    if (row.formattedResult.isNotEmpty) {
      final Color resColor = row.isNegative
          ? palette.negativeText
          : (row.isSubtotalOrTotal
              ? palette.accentColor
              : (row.isIntermediate
                  ? palette.editorText.withAlpha(155)
                  : palette.editorText));
      final baseResStyle = TextStyle(
        color: resColor,
        fontSize: fontSize,
        fontWeight: row.isSubtotalOrTotal ? FontWeight.w800 : FontWeight.w600,
      );
      final double availResW = math.max(40.0, resColW - 24.0);
      var resTp = TextPainter(
        text: TextSpan(text: row.formattedResult, style: baseResStyle),
        maxLines: 1,
        textDirection: TextDirection.ltr,
      )..layout();
      if (resTp.width > availResW && resTp.width > 0) {
        final scaled = (fontSize * (availResW / resTp.width)).clamp(15.0, fontSize);
        resTp = TextPainter(
          text: TextSpan(
            text: row.formattedResult,
            style: baseResStyle.copyWith(fontSize: scaled),
          ),
          maxLines: 1,
          ellipsis: '...',
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: availResW);
      }
      resTp.paint(
        canvas,
        Offset(resLeft + resColW - 14.0 - resTp.width, top + 8.0),
      );
    }

    if (drawDivider) {
      canvas.drawLine(
        Offset(left + gutterW + 8, top + row.height),
        Offset(left + sheetWidth - 8, top + row.height),
        Paint()
          ..color = palette.ruleColor.withAlpha(140)
          ..strokeWidth = 0.8,
      );
    }
  }

  static void _drawPdfGrandTotalCard({
    required Canvas canvas,
    required Rect rect,
    required String formattedTotal,
    required _ExportPalette palette,
  }) {
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(16));
    canvas.drawRRect(
      rrect,
      Paint()..color = palette.accentColor.withAlpha(22),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = palette.accentColor.withAlpha(115)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    final labelTp = TextPainter(
      text: TextSpan(
        text: 'Grand Total',
        style: TextStyle(
          color: palette.editorText,
          fontSize: 23,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: rect.width * 0.42);
    labelTp.paint(
      canvas,
      Offset(rect.left + 22, rect.top + (rect.height - labelTp.height) / 2),
    );

    final double maxValW = math.max(120.0, rect.width * 0.52);
    var valTp = TextPainter(
      text: TextSpan(
        text: formattedTotal,
        style: TextStyle(
          color: palette.accentColor,
          fontSize: 26,
          fontWeight: FontWeight.w800,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      maxLines: 1,
      textDirection: TextDirection.ltr,
    )..layout();
    if (valTp.width > maxValW && valTp.width > 0) {
      final scaled = (26.0 * (maxValW / valTp.width)).clamp(15.0, 26.0);
      valTp = TextPainter(
        text: TextSpan(
          text: formattedTotal,
          style: TextStyle(
            color: palette.accentColor,
            fontSize: scaled,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        maxLines: 1,
        ellipsis: '...',
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: maxValW);
    }
    valTp.paint(
      canvas,
      Offset(rect.right - 22 - valTp.width,
          rect.top + (rect.height - valTp.height) / 2),
    );
  }

  static void _drawFooterCard({
    required Canvas canvas,
    required Rect rect,
    required String formattedTotal,
    required _ExportPalette palette,
    required String pageLabel,
  }) {
    final labelTp = TextPainter(
      text: TextSpan(
        text: pageLabel,
        style: TextStyle(
          color: palette.mutedText,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    labelTp.paint(
      canvas,
      Offset(rect.left + 8, rect.top + (rect.height - labelTp.height) / 2),
    );

    if (formattedTotal.isNotEmpty) {
      final totTp = TextPainter(
        text: TextSpan(
          text: 'Grand Total: $formattedTotal',
          style: TextStyle(
            color: palette.editorText,
            fontSize: 24,
            fontWeight: FontWeight.w800,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: rect.width * 0.65);
      totTp.paint(
        canvas,
        Offset(
          rect.right - 8 - totTp.width,
          rect.top + (rect.height - totTp.height) / 2,
        ),
      );
    }
  }

  static Uint8List _rgbaToOpaqueRgb(Uint8List rgba) {
    final int pixelCount = rgba.length ~/ 4;
    final rgb = Uint8List(pixelCount * 3);
    int j = 0;
    for (int i = 0; i < rgba.length; i += 4) {
      final a = rgba[i + 3];
      if (a == 255) {
        rgb[j++] = rgba[i];
        rgb[j++] = rgba[i + 1];
        rgb[j++] = rgba[i + 2];
      } else {
        final inv = 255 - a;
        rgb[j++] = (rgba[i] * a + 255 * inv) ~/ 255;
        rgb[j++] = (rgba[i + 1] * a + 255 * inv) ~/ 255;
        rgb[j++] = (rgba[i + 2] * a + 255 * inv) ~/ 255;
      }
    }
    return rgb;
  }

  /// PackBits RLE encoder compatible with PDF `/Filter /RunLengthDecode`.
  static Uint8List packBitsRleEncode(Uint8List input) {
    final out = BytesBuilder(copy: false);
    int i = 0;
    final n = input.length;

    while (i < n) {
      // Check for a run of >= 3 identical bytes (up to 128).
      int runLen = 1;
      final b = input[i];
      while (i + runLen < n && runLen < 128 && input[i + runLen] == b) {
        runLen++;
      }
      if (runLen >= 3) {
        out.addByte(257 - runLen);
        out.addByte(b);
        i += runLen;
        continue;
      }

      // Collect non-run literals up to 128 bytes.
      final int litStart = i;
      i += runLen;
      while (i < n && (i - litStart) < 128) {
        final next = input[i];
        int same = 1;
        while (i + same < n && same < 3 && input[i + same] == next) {
          same++;
        }
        if (same >= 3) {
          break;
        }
        i++;
      }
      final litLen = i - litStart;
      out.addByte(litLen - 1);
      out.add(Uint8List.sublistView(input, litStart, i));
    }

    out.addByte(128); // EOD marker required by PDF RunLengthDecode
    return out.toBytes();
  }

  /// Builds a valid PDF 1.4 binary embedding PackBits-RLE RGB images at A4 size.
  static Uint8List buildPdfFromRleImages({
    required List<Uint8List> encodedPages,
    required int imageWidthPx,
    required int imageHeightPx,
  }) {
    final doc = BytesBuilder(copy: false);
    void writeAscii(String s) => doc.add(latin1.encode(s));

    writeAscii('%PDF-1.4\n');
    doc.add(const [0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]); // binary header comment

    // Object layout:
    // 1 = Catalog
    // 2 = Pages
    // Per page p (0..k-1):
    //   pageObj = 3 + p * 3
    //   contentObj = 4 + p * 3
    //   imageObj = 5 + p * 3
    final int pageCount = encodedPages.length;
    final int totalObjects = 2 + pageCount * 3;
    final offsets = List<int>.filled(totalObjects + 1, 0);

    void beginObj(int objNum) {
      offsets[objNum] = doc.length;
      writeAscii('$objNum 0 obj\n');
    }

    beginObj(1);
    writeAscii('<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');

    final kidRefs =
        List.generate(pageCount, (p) => '${3 + p * 3} 0 R').join(' ');
    beginObj(2);
    writeAscii('<< /Type /Pages /Kids [$kidRefs] /Count $pageCount >>\nendobj\n');

    for (int p = 0; p < pageCount; p++) {
      final int pageObj = 3 + p * 3;
      final int contentObj = 4 + p * 3;
      final int imageObj = 5 + p * 3;

      beginObj(pageObj);
      writeAscii(
        '<< /Type /Page /Parent 2 0 R '
        '/MediaBox [0 0 595.28 841.89] '
        '/Resources << /XObject << /Im0 $imageObj 0 R >> >> '
        '/Contents $contentObj 0 R >>\nendobj\n',
      );

      final streamCmd = 'q\n595.28 0 0 841.89 0 0 cm\n/Im0 Do\nQ\n';
      final streamBytes = latin1.encode(streamCmd);
      beginObj(contentObj);
      writeAscii('<< /Length ${streamBytes.length} >>\nstream\n');
      doc.add(streamBytes);
      writeAscii('\nendstream\nendobj\n');

      final imgBytes = encodedPages[p];
      beginObj(imageObj);
      writeAscii(
        '<< /Type /XObject /Subtype /Image '
        '/Width $imageWidthPx /Height $imageHeightPx '
        '/ColorSpace /DeviceRGB /BitsPerComponent 8 '
        '/Filter /RunLengthDecode /Length ${imgBytes.length} >>\nstream\n',
      );
      doc.add(imgBytes);
      writeAscii('\nendstream\nendobj\n');
    }

    final int xrefOffset = doc.length;
    writeAscii('xref\n0 ${totalObjects + 1}\n');
    writeAscii('0000000000 65535 f \n');
    for (int obj = 1; obj <= totalObjects; obj++) {
      writeAscii('${offsets[obj].toString().padLeft(10, '0')} 00000 n \n');
    }
    writeAscii(
      'trailer\n<< /Size ${totalObjects + 1} /Root 1 0 R >>\n'
      'startxref\n$xrefOffset\n%%EOF\n',
    );
    return doc.toBytes();
  }
}

class _ExportPalette {
  final Color frameBg;
  final Color cardBg;
  final Color borderColor;
  final Color ruleColor;
  final Color editorText;
  final Color mutedText;
  final Color gutterText;
  final Color commentText;
  final Color opText;
  final Color varText;
  final Color accentColor;
  final Color negativeText;

  const _ExportPalette({
    required this.frameBg,
    required this.cardBg,
    required this.borderColor,
    required this.ruleColor,
    required this.editorText,
    required this.mutedText,
    required this.gutterText,
    required this.commentText,
    required this.opText,
    required this.varText,
    required this.accentColor,
    required this.negativeText,
  });

  factory _ExportPalette.fromTheme(
    CalcThemeColors theme, {
    required bool printFriendly,
  }) {
    if (printFriendly || !theme.isDark) {
      return const _ExportPalette(
        frameBg: Color(0xFFF2F5FA),
        cardBg: Color(0xFFFFFFFF),
        borderColor: Color(0xFFD6DEE9),
        ruleColor: Color(0xFFE4E9F1),
        editorText: Color(0xFF1A2230),
        mutedText: Color(0xFF667387),
        gutterText: Color(0xFF7B879B),
        commentText: Color(0xFF5D6A7E),
        opText: Color(0xFF475569),
        varText: Color(0xFF007AFF),
        accentColor: Color(0xFFE67E00),
        negativeText: Color(0xFFD93025),
      );
    }
    return _ExportPalette(
      frameBg: Color(theme.frameColor),
      cardBg: Color(theme.editorBg),
      borderColor: Color(theme.buttonBorder),
      ruleColor: Color(theme.ruledLineColor),
      editorText: Color(theme.editorText),
      mutedText: Color(theme.lineNoText),
      gutterText: Color(theme.lineNoText),
      commentText: Color(theme.editorWordText),
      opText: Color.lerp(
        Color(theme.editorText),
        Color(theme.editorBg),
        0.24,
      )!,
      varText: const Color(0xFF64D2FF),
      accentColor: Color(theme.keypadMenuColor),
      negativeText: Color(theme.editorNegativeText),
    );
  }
}
