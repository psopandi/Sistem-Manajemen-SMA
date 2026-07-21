import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class DigitalSignatureHelper {
  static pw.Widget buildSignatureBlock({
    required String name,
    required DateTime signedAt,
    String? title,
  }) {
    final dateStr = DateFormat('dd MMMM yyyy, HH:mm').format(signedAt);
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.SizedBox(height: 20),
        pw.Container(
          padding: const pw.EdgeInsets.all(12),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('TANDA TANGAN DIGITAL',
                  style: pw.TextStyle(
                      fontSize: 8,
                      color: PdfColors.grey700,
                      fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 6),
              pw.Row(
                children: [
                  pw.Text('Nama: ',
                      style: pw.TextStyle(
                          fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  pw.Text(name, style: pw.TextStyle(fontSize: 10)),
                ],
              ),
              if (title != null)
                pw.Row(
                  children: [
                    pw.Text('Jabatan: ',
                        style: pw.TextStyle(
                            fontSize: 10, fontWeight: pw.FontWeight.bold)),
                    pw.Text(title, style: pw.TextStyle(fontSize: 10)),
                  ],
                ),
              pw.Row(
                children: [
                  pw.Text('Waktu: ',
                      style: pw.TextStyle(
                          fontSize: 10, fontWeight: pw.FontWeight.bold)),
                  pw.Text(dateStr, style: pw.TextStyle(fontSize: 10)),
                ],
              ),
              pw.SizedBox(height: 8),
              pw.Text('Ditandatangani secara digital sebagai bukti pengesahan.',
                  style: pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
            ],
          ),
        ),
      ],
    );
  }
}
