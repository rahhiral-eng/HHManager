import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants.dart';
import '../models/models.dart';
import 'pdf_service.dart';

/// Sharing helpers: WhatsApp text, PDF bill, image bill, statements.
class ShareService {
  /// Tenant-facing WhatsApp bill text. Never includes rate per unit,
  /// amount paid, or balance after payment.
  static String billText(Bill b) {
    final date = Fmt.date(DateTime.parse(b.billDate));
    final month = Fmt.monthLabel(b.monthKey);
    final buffer = StringBuffer()
      ..writeln('*${Property.name.toUpperCase()}*')
      ..writeln(Property.address)
      ..writeln()
      ..writeln('*RENT BILL - $month*')
      ..writeln('Bill No: ${b.billNumber}')
      ..writeln('Date: $date')
      ..writeln()
      ..writeln('Tenant: ${b.tenantName}')
      ..writeln('Room: ${b.roomNumber}')
      ..writeln()
      ..writeln('Basic Rent: ${Fmt.money(b.basicRent)}')
      ..writeln('Previous Reading: ${Fmt.reading(b.previousReading)}')
      ..writeln('Current Reading: ${Fmt.reading(b.currentReading)}')
      ..writeln('Units Consumed: ${Fmt.reading(b.units)}')
      ..writeln('Electricity Charges: ${Fmt.money(b.electricityCharge)}')
      ..writeln('Previous Balance: ${Fmt.money(b.previousBalance)}')
      ..writeln()
      ..writeln('*TOTAL AMOUNT DUE: ${Fmt.money(b.totalDue)}*')
      ..writeln()
      ..writeln('Thank you,')
      ..writeln(Property.name)
      ..writeln(Property.phone);
    return buffer.toString();
  }

  /// Opens WhatsApp with the bill text, addressed to the tenant if a
  /// phone number is available.
  static Future<bool> whatsAppBill(Bill b) async {
    var phone = b.tenantPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.length == 10) phone = '91$phone';
    final text = Uri.encodeComponent(billText(b));
    final uri = phone.isEmpty
        ? Uri.parse('https://wa.me/?text=$text')
        : Uri.parse('https://wa.me/$phone?text=$text');
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<File> _tempFile(String name, Uint8List bytes) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Share the bill as a branded PDF (WhatsApp, email, print apps, etc.).
  static Future<void> shareBillPdf(Bill b) async {
    final bytes = await PdfService.billPdf(b);
    final file = await _tempFile('${b.billNumber}.pdf', bytes);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      text: 'Rent bill ${b.billNumber} - ${Property.name}',
    );
  }

  /// Share the bill as an image (PNG rendered from the PDF).
  static Future<void> shareBillImage(Bill b) async {
    final bytes = await PdfService.billPdf(b);
    final page = await Printing.raster(bytes, pages: [0], dpi: 180).first;
    final png = await page.toPng();
    final file = await _tempFile('${b.billNumber}.png', png);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'image/png')],
      text: 'Rent bill ${b.billNumber} - ${Property.name}',
    );
  }

  /// Share a period statement PDF for one room.
  static Future<void> shareStatement({
    required Room room,
    required List<Bill> bills,
    required List<Payment> payments,
    required int months,
  }) async {
    final bytes = await PdfService.statementPdf(
        room: room, bills: bills, payments: payments, months: months);
    final file = await _tempFile(
        'Statement_Room_${room.roomNumber}_${months}m.pdf', bytes);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      text:
          'Statement - Room ${room.roomNumber} (last $months months) - ${Property.name}',
    );
  }
}
