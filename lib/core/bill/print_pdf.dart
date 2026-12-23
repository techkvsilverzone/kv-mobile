import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../ui/kv_ui.dart';

/// Logical width to lay a bill out at for printing: A4 minus 10 mm margins at 96 dpi, as the web's
/// lib/printA4.ts, so the printed bill has A4 proportions instead of a phone's.
const a4ContentWidth = 718.0;

/// Smallest shrink accepted to keep a bill on one sheet (web MIN_FIT_SCALE); taller bills span pages.
const minFitScale = 0.55;

/// Scale that fits a [w]×[h] image on one [pageW]×[pageH] page (at most 1 = full width), or null
/// when it would have to shrink below [minFitScale] and should be split over pages instead.
double? onePageScale(num w, num h, double pageW, double pageH) {
  final scale = math.min(1.0, (pageH / pageW) / (h / w));
  return scale >= minFitScale ? scale : null;
}

/// Rasterises the RepaintBoundary under [boundary] into an A4 PDF: on one page, shrunk if needed
/// (owner, 2026-12-23: a bill printed half on each of two sheets), else sliced over as many pages
/// as it needs. Opens the system print sheet, or with [share] the share/save sheet with the PDF
/// named `<name>.pdf` (Download).
Future<void> printBoundary(BuildContext context, GlobalKey boundary, String name, {bool share = false}) async {
  try {
    final render = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    // ~1600px wide whatever the on-screen width, so narrow receipts print sharp too.
    final image = await render.toImage(pixelRatio: 1600 / render.size.width);
    const format = PdfPageFormat.a4;
    const margin = 24.0;
    final pageW = format.width - 2 * margin, pageH = format.height - 2 * margin;
    final sliceH = (image.width * pageH / pageW).floor();
    final doc = pw.Document();
    final fit = onePageScale(image.width, image.height, pageW, pageH);
    if (fit != null) {
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      doc.addPage(pw.Page(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(margin),
        build: (_) =>
            pw.Align(alignment: pw.Alignment.topCenter, child: pw.Image(pw.MemoryImage(png), width: pageW * fit)),
      ));
    }
    for (var top = 0; fit == null && top < image.height; top += sliceH) {
      final h = math.min(sliceH, image.height - top);
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawImageRect(
        image,
        Rect.fromLTWH(0, top.toDouble(), image.width.toDouble(), h.toDouble()),
        Rect.fromLTWH(0, 0, image.width.toDouble(), h.toDouble()),
        Paint(),
      );
      final slice = await recorder.endRecording().toImage(image.width, h);
      final png = (await slice.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      doc.addPage(pw.Page(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(margin),
        build: (_) =>
            pw.Align(alignment: pw.Alignment.topCenter, child: pw.Image(pw.MemoryImage(png), width: pageW)),
      ));
    }
    if (share) {
      await Printing.sharePdf(bytes: await doc.save(), filename: '$name.pdf');
    } else {
      await Printing.layoutPdf(name: name, onLayout: (_) => doc.save());
    }
  } catch (_) {
    if (context.mounted) {
      showKvToast(context, share ? 'Could not create the PDF' : 'Could not print',
          message: 'Please try again.', error: true);
    }
  }
}
