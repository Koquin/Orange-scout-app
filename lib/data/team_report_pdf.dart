import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

typedef TeamReportSection = ({
  String title,
  List<String> paragraphs,
  bool bulleted,
});

Future<Uint8List> renderTeamReportPdf({
  required String team,
  required String matchDetails,
  required List<TeamReportSection> sections,
  required String caption,
}) async {
  final regular = await rootBundle.load('assets/fonts/Inter_18pt-Regular.ttf');
  final bold = await rootBundle.load('assets/fonts/Inter_18pt-Bold.ttf');
  final accent = PdfColor.fromHex('#A54613');
  final pdf = pw.Document(title: team, author: 'Orange Scout');
  pdf.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(40),
      theme: pw.ThemeData.withFont(
        base: pw.Font.ttf(regular),
        bold: pw.Font.ttf(bold),
      ),
      footer: (context) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Orange Scout  •  ${context.pageNumber}',
          style: const pw.TextStyle(fontSize: 9),
        ),
      ),
      build: (_) => [
        pw.Text(
          caption,
          style: pw.TextStyle(color: accent, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 8),
        pw.Text(
          team,
          style: pw.TextStyle(fontSize: 25, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(matchDetails),
        pw.Divider(color: accent),
        for (final section in sections) ...[
          pw.SizedBox(height: 15),
          pw.Text(
            section.title,
            style: pw.TextStyle(
              color: accent,
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          for (final paragraph in section.paragraphs)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 5),
              child: pw.Text(section.bulleted ? '•  $paragraph' : paragraph),
            ),
        ],
      ],
    ),
  );
  return pdf.save();
}
