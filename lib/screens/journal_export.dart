import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../store.dart';
import 'planner.dart' show daySummary;

Future<void> exportJournalDialog(BuildContext context) async {
  final now = DateTime.now();
  final choice = await showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(title: const Text('Export journal to PDF'), children: [
      SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, 'month'), child: Text('This month (${DateFormat('MMMM yyyy').format(now)})')),
      SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, 'lastmonth'),
          child: Text('Last month (${DateFormat('MMMM yyyy').format(DateTime(now.year, now.month - 1))})')),
      SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'year'), child: Text('This year (${now.year})')),
      SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'all'), child: const Text('Everything')),
    ]),
  );
  if (choice == null) return;
  DateTime from, to;
  String label;
  switch (choice) {
    case 'month':
      from = DateTime(now.year, now.month);
      to = DateTime(now.year, now.month + 1, 0);
      label = DateFormat('MMMM yyyy').format(now);
    case 'lastmonth':
      from = DateTime(now.year, now.month - 1);
      to = DateTime(now.year, now.month, 0);
      label = DateFormat('MMMM yyyy').format(from);
    case 'year':
      from = DateTime(now.year);
      to = DateTime(now.year, 12, 31);
      label = '${now.year}';
    default:
      from = DateTime(2000);
      to = DateTime(2100);
      label = 'All entries';
  }
  await exportJournal(from, to, label);
}

Future<void> exportJournal(DateTime from, DateTime to, String label) async {
  final s = AppStore.I;
  final keys = s.journal.keys.where((k) {
    final d = parseDay(k);
    return !d.isBefore(from) && !d.isAfter(to);
  }).toList()
    ..sort();
  final doc = pw.Document();
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(40),
    build: (ctx) => [
      pw.Header(level: 0, child: pw.Text('Journal - $label', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold))),
      if (keys.isEmpty) pw.Text('No entries in this period.'),
      for (final k in keys) ...[
        pw.SizedBox(height: 14),
        pw.Text(DateFormat('EEEE, d MMMM yyyy').format(parseDay(k)),
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.Text(daySummary(s, parseDay(k)), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        pw.SizedBox(height: 4),
        pw.Paragraph(text: s.journal[k]['text'] as String, style: const pw.TextStyle(fontSize: 11, lineSpacing: 3)),
      ],
    ],
  ));
  await Printing.sharePdf(bytes: await doc.save(), filename: 'Journal ${label.replaceAll(' ', '_')}.pdf');
}
