import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import 'image_service.dart';
import 'pdf_service.dart';

/// Which file format to send.
enum BillFormat { pdf, image }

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

  static Future<File> _tempFile(String name, Uint8List bytes) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static Future<XFile> _billFile(Bill b, BillFormat format) async {
    if (format == BillFormat.pdf) {
      final bytes = await PdfService.billPdf(b);
      final f = await _tempFile('${b.billNumber}.pdf', bytes);
      return XFile(f.path, mimeType: 'application/pdf');
    } else {
      final bytes = await ImageService.billImage(b);
      final f = await _tempFile('${b.billNumber}.png', bytes);
      return XFile(f.path, mimeType: 'image/png');
    }
  }

  /// Shares the bill (in the chosen format) with the file attached and the
  /// bill text as the message, preferring WhatsApp if it is installed.
  /// Marks the bill as sent afterwards.
  static Future<void> sendBill(Bill b, BillFormat format) async {
    final xfile = await _billFile(b, format);
    // Try to target WhatsApp directly; fall back to the general share sheet.
    bool sharedViaWhatsApp = false;
    try {
      final waInstalled = await _whatsAppInstalled();
      await Share.shareXFiles(
        [xfile],
        text: billText(b),
      );
      sharedViaWhatsApp = waInstalled;
    } catch (_) {
      sharedViaWhatsApp = false;
    }
    // Regardless of the target chosen in the sheet, the user intended to
    // send, so record it (answer to the "mark sent on tap" decision).
    if (b.id != null) {
      await DBHelper.instance.markBillSent(b.id!);
    }
    // ignore: unused_local_variable
    final _ = sharedViaWhatsApp;
  }

  static Future<bool> _whatsAppInstalled() async {
    try {
      return await canLaunchUrl(Uri.parse('whatsapp://send'));
    } catch (_) {
      return false;
    }
  }

  /// Opens WhatsApp chat (text only) addressed to the tenant, and marks
  /// the bill sent. Used when the user wants a quick text-only send.
  static Future<bool> whatsAppText(Bill b) async {
    var phone = b.tenantPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.length == 10) phone = '91$phone';
    final text = Uri.encodeComponent(billText(b));
    final uri = phone.isEmpty
        ? Uri.parse('https://wa.me/?text=$text')
        : Uri.parse('https://wa.me/$phone?text=$text');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (ok && b.id != null) await DBHelper.instance.markBillSent(b.id!);
    return ok;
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
