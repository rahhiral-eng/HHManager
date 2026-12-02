import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import 'image_service.dart';
import 'settings_service.dart';
import 'pdf_service.dart';
import '../web_support/web_support.dart';

/// Which way to send the bill.
enum BillFormat { pdf, image, text }

/// Sharing helpers: WhatsApp text, PDF bill, image bill, statements.
class ShareService {
  /// Tenant-facing WhatsApp bill text. Never includes rate per unit,
  /// amount paid, or balance after payment.
  static String billText(Bill b) {
    final s = AppSettings.instance;
    final bizName = b.bizName.isNotEmpty ? b.bizName : s.businessName;
    final bizAddress = b.bizAddress.isNotEmpty ? b.bizAddress : s.address;
    final bizUpi = b.bizUpi.isNotEmpty ? b.bizUpi : s.upiId;
    final date = Fmt.date(DateTime.parse(b.billDate));
    final month = Fmt.monthLabel(b.monthKey);
    final buffer = StringBuffer()
      ..writeln('*${bizName.toUpperCase()}*')
      ..writeln(bizAddress)
      ..writeln()
      ..writeln('*RENT BILL - $month*')
      ..writeln('Bill No: ${b.billNumber}')
      ..writeln('Date: $date')
      ..writeln()
      ..writeln('Tenant: ${b.tenantName}')
      ..writeln('Room: ${b.roomNumber}')
      ..writeln()
      ..writeln('*RENT & FIXED*')
      ..writeln('Basic Rent: ${Fmt.money(b.basicRent)}');
    if (b.parking > 0) buffer.writeln('Parking: ${Fmt.money(b.parking)}');
    if (b.maintenance > 0) {
      buffer.writeln('Maintenance: ${Fmt.money(b.maintenance)}');
    }
    buffer
      ..writeln()
      ..writeln('*ELECTRICITY*')
      ..writeln('Previous Reading: ${Fmt.reading(b.previousReading)}')
      ..writeln('Current Reading: ${Fmt.reading(b.currentReading)}')
      ..writeln('Units Consumed: ${Fmt.reading(b.units)}')
      ..writeln('Charges: ${Fmt.money(b.electricityCharge)}');
    if (b.gasCharge > 0) {
      buffer
        ..writeln()
        ..writeln('*GAS*')
        ..writeln('Previous Reading: ${Fmt.reading(b.gasPrev)}')
        ..writeln('Current Reading: ${Fmt.reading(b.gasCurr)}')
        ..writeln('Units Consumed: ${Fmt.reading(b.gasUnits)}')
        ..writeln('Charges: ${Fmt.money(b.gasCharge)}');
    }
    if (b.waterCharge > 0) {
      buffer
        ..writeln()
        ..writeln('*WATER*')
        ..writeln('Previous Reading: ${Fmt.reading(b.waterPrev)}')
        ..writeln('Current Reading: ${Fmt.reading(b.waterCurr)}')
        ..writeln('Units Consumed: ${Fmt.reading(b.waterUnits)}')
        ..writeln('Charges: ${Fmt.money(b.waterCharge)}');
    }
    if (b.extraItems.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('*EXTRA CHARGES*');
      for (final e in b.extraItems) {
        buffer.writeln('${e.label}: ${Fmt.money(e.amount)}');
      }
    }
    buffer
      ..writeln()
      ..writeln('Previous Balance: ${Fmt.money(b.previousBalance)}')
      ..writeln()
      ..writeln('*TOTAL AMOUNT DUE: ${Fmt.money(b.totalDue)}*');
    if (bizUpi.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln('Pay via UPI: $bizUpi');
    }
    buffer
      ..writeln()
      ..writeln('Thank you,')
      ..writeln(bizName);
    if (s.owner.isNotEmpty) buffer.writeln('Owner: ${s.owner}');
    if (s.phone.isNotEmpty) buffer.writeln(s.phone);
    if (s.panNumber.isNotEmpty) buffer.writeln('PAN: ${s.panNumber}');
    return buffer.toString();
  }

  static Future<File> _tempFile(String name, Uint8List bytes) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// A shareable file: a temp file on Android, in-memory on the web app.
  static Future<XFile> _xfile(
      String name, Uint8List bytes, String mimeType) async {
    if (kIsWeb) {
      return XFile.fromData(bytes, name: name, mimeType: mimeType);
    }
    final f = await _tempFile(name, bytes);
    return XFile(f.path, mimeType: mimeType);
  }

  /// Opens the share sheet. On the iPhone web app, if Safari refuses the
  /// share (e.g. it took too long to build the PDF), the file is opened
  /// instead so it can still be saved or shared from Safari's preview.
  static Future<void> _share(XFile file, String text) async {
    if (!kIsWeb) {
      await Share.shareXFiles([file], text: text);
      return;
    }
    final bytes = await file.readAsBytes();
    final mime = file.mimeType ?? 'application/octet-stream';
    try {
      // "unavailable" is reported even after a successful browser share, and
      // share_plus downloads by itself when sharing is unsupported, so only
      // fall back on an actual error.
      await Share.shareXFiles([file],
          text: text, fileNameOverrides: [file.name]);
    } catch (_) {
      downloadBytes(bytes, file.name, mime);
    }
  }

  static Future<XFile> _billFile(Bill b, BillFormat format) async {
    if (format == BillFormat.pdf) {
      final bytes = await PdfService.billPdf(b);
      return _xfile('${b.billNumber}.pdf', bytes, 'application/pdf');
    } else {
      final bytes = await ImageService.billImage(b);
      return _xfile('${b.billNumber}.png', bytes, 'image/png');
    }
  }

  /// Shares the bill in the chosen format and marks it sent.
  /// - text: opens the tenant's WhatsApp chat directly with the bill text.
  /// - pdf/image: shares the file (WhatsApp appears in the share sheet).
  /// The bill is marked sent because the user chose to send it (regardless of
  /// what they do in WhatsApp / the share sheet afterwards).
  static Future<void> sendBill(Bill b, BillFormat format) async {
    // Mark sent first so the status is committed even if the external app
    // launch reports an ambiguous result.
    if (b.id != null) {
      await DBHelper.instance.markBillSent(b.id!);
    }
    if (format == BillFormat.text) {
      await whatsAppText(b);
      return;
    }
    final xfile = await _billFile(b, format);
    try {
      await _share(xfile, billText(b));
    } catch (_) {
      // ignore share errors; already marked sent above
    }
  }

  /// Opens the tenant's WhatsApp chat directly (text only).
  static Future<bool> whatsAppText(Bill b) async {
    if (b.id != null) await DBHelper.instance.markBillSent(b.id!);
    var phone = b.tenantPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.length == 10) phone = '91$phone';
    final text = Uri.encodeComponent(billText(b));
    final uri = phone.isEmpty
        ? Uri.parse('https://wa.me/?text=$text')
        : Uri.parse('https://wa.me/$phone?text=$text');
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Share one PDF containing many bills (all rooms), for the given label.
  static Future<void> shareCombinedBills(
      List<Bill> bills, String label) async {
    final bytes = await PdfService.combinedBillsPdf(bills);
    final safe = label.replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_');
    final file = await _xfile('AllBills_$safe.pdf', bytes, 'application/pdf');
    await _share(
      file,
      'All bills - $label - ${AppSettings.instance.businessName}',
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
    final file = await _xfile(
        'Statement_Room_${room.roomNumber}_${months}m.pdf',
        bytes,
        'application/pdf');
    await _share(
      file,
          'Statement - Room ${room.roomNumber} (last $months months) - ${AppSettings.instance.businessName}',
    );
  }
}
