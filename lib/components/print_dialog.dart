import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

class PrintChoice {
  const PrintChoice(this.printer, this.format);

  final Printer printer;
  final PdfPageFormat format;
}

const _paperSizes = <String, PdfPageFormat>{
  'Letter': PdfPageFormat.letter,
  'Legal': PdfPageFormat.legal,
  'A4': PdfPageFormat.a4,
  'A5': PdfPageFormat.a5,
  'A3': PdfPageFormat.a3,
};

// Remembered for the rest of the session.
Printer? _lastPrinter;
String _lastPaper = 'Letter';
bool _lastLandscape = false;

Future<PrintChoice?> showPrintDialog(BuildContext context) async {
  final printers = await Printing.listPrinters();
  if (!context.mounted) return null;
  if (printers.isEmpty) {
    throw StateError('No printers were found.');
  }
  Printer selected =
      printers.firstWhere(
        (p) => p.url == _lastPrinter?.url,
        orElse: () => printers.firstWhere(
          (p) => p.isDefault,
          orElse: () => printers.first,
        ),
      );
  var paper = _lastPaper;
  var landscape = _lastLandscape;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setLocal) => AlertDialog(
        title: const Text('Print'),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<Printer>(
                initialValue: selected,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Printer'),
                items: [
                  for (final p in printers)
                    DropdownMenuItem(
                      value: p,
                      child: Text(p.name, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white),),
                    ),
                ],
                onChanged: (p) => setLocal(() => selected = p ?? selected),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: paper,
                decoration: const InputDecoration(labelText: 'Paper size'),
                items: [
                  for (final name in _paperSizes.keys)
                    DropdownMenuItem(value: name, child: Text(name, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white),)),
                ],
                onChanged: (v) => setLocal(() => paper = v ?? paper),
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.crop_portrait),
                    label: Text('Portrait'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.crop_landscape),
                    label: Text('Landscape'),
                  ),
                ],
                selected: {landscape},
                onSelectionChanged: (s) =>
                    setLocal(() => landscape = s.first),
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Print'),
          ),
        ],
      ),
    ),
  );
  if (confirmed != true) return null;

  _lastPrinter = selected;
  _lastPaper = paper;
  _lastLandscape = landscape;
  final base = _paperSizes[paper]!;
  return PrintChoice(selected, landscape ? base.landscape : base.portrait);
}
