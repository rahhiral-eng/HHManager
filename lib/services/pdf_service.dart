import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import 'settings_service.dart';

/// Builds the tenant-facing PDF bill and period statements, both branded
/// with the property logo. Per the PRD, bills never show the rate per
/// unit, amount paid, or balance after payment.
class PdfService {
  static Future<pw.MemoryImage> _logo() async {
    final d = AppSettings.instance.logoData;
    if (d.isNotEmpty) {
      try {
        return pw.MemoryImage(base64Decode(d));
      } catch (_) {}
    }
    return _logoFromPath(AppSettings.instance.logoPath);
  }

  static Future<pw.MemoryImage> _logoFromPath(String? path) async {
    if (!kIsWeb && path != null && path.isNotEmpty && File(path).existsSync()) {
      return pw.MemoryImage(await File(path).readAsBytes());
    }
    return pw.MemoryImage(
        (await rootBundle.load('assets/logo.png')).buffer.asUint8List());
  }

  static Future<pw.MemoryImage?> _qr() async {
    final d = AppSettings.instance.qrData;
    if (d.isNotEmpty) {
      try {
        return pw.MemoryImage(base64Decode(d));
      } catch (_) {}
    }
    return _qrFromPath(AppSettings.instance.qrPath);
  }

  static Future<pw.MemoryImage?> _qrFromPath(String? path) async {
    if (!kIsWeb && path != null && path.isNotEmpty && File(path).existsSync()) {
      return pw.MemoryImage(await File(path).readAsBytes());
    }
    return null;
  }

  /// Logo for a specific bill: prefer the property's stored base64 (survives
  /// backup/restore), then a live file path, then the bundled app logo.
  static Future<pw.MemoryImage> _logoForBill(Bill b) async {
    final prop = await DBHelper.instance.getProperty(b.propertyId);
    if (prop != null && prop.logoData.isNotEmpty) {
      try {
        return pw.MemoryImage(base64Decode(prop.logoData));
      } catch (_) {}
    }
    return _logoFromPath(
        b.bizLogo.isNotEmpty ? b.bizLogo : AppSettings.instance.logoPath);
  }

  static Future<pw.MemoryImage?> _qrForBill(Bill b) async {
    final prop = await DBHelper.instance.getProperty(b.propertyId);
    if (prop != null && prop.qrData.isNotEmpty) {
      try {
        return pw.MemoryImage(base64Decode(prop.qrData));
      } catch (_) {}
    }
    return _qrFromPath(
        b.bizQr.isNotEmpty ? b.bizQr : AppSettings.instance.qrPath);
  }

  static final PdfColor _gold = PdfColor.fromHex('#B8860B');
  static final PdfColor _dark = PdfColor.fromHex('#1A1A1A');
  static final PdfColor _grey = PdfColor.fromHex('#777777');
  static final PdfColor _lightGold = PdfColor.fromHex('#F6EBC8');

  static pw.Widget _header(pw.MemoryImage logo, String title,
      {String? name, String? address}) {
    final s = AppSettings.instance;
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Image(logo, width: 52, height: 52),
        pw.SizedBox(width: 12),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(name ?? s.businessName,
                  style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                      color: _dark)),
              pw.Text(address ?? s.address,
                  style: pw.TextStyle(fontSize: 8, color: _grey)),
              pw.Text(s.phone,
                  style: pw.TextStyle(fontSize: 8, color: _grey)),
            ],
          ),
        ),
        pw.Text(title,
            style: pw.TextStyle(
                fontSize: 14, fontWeight: pw.FontWeight.bold, color: _gold)),
      ],
    );
  }

  static pw.Widget _section(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 8, bottom: 3),
      child: pw.Text(title.toUpperCase(),
          style: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _gold,
              letterSpacing: 0.5)),
    );
  }

  static pw.Widget _kv(String label, String value, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label,
              style: pw.TextStyle(
                  fontSize: 10, color: bold ? _dark : _grey,
                  fontWeight:
                      bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          pw.Text(value,
              style: pw.TextStyle(
                  fontSize: 10,
                  color: _dark,
                  fontWeight:
                      bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        ],
      ),
    );
  }

  /// One PDF containing every bill in a given list, one bill per page.
  /// Used for "download all bills" (current month, or last N months).
  /// Builds the full list of widgets for one bill (used by both the single
  /// bill PDF and the combined all-rooms PDF, so they always match).
  static List<pw.Widget> _billWidgets(
      Bill b, pw.MemoryImage logo, pw.MemoryImage? qr) {
    final s = AppSettings.instance;
    final bizName = b.bizName.isNotEmpty ? b.bizName : s.businessName;
    final bizAddress = b.bizAddress.isNotEmpty ? b.bizAddress : s.address;
    final bizUpi = b.bizUpi.isNotEmpty ? b.bizUpi : s.upiId;
    return [
      _header(logo, 'RENT BILL', name: bizName, address: bizAddress),
      pw.SizedBox(height: 8),
      pw.Divider(color: _gold, thickness: 1.2),
      pw.SizedBox(height: 4),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('Bill No: ${b.billNumber}',
              style: pw.TextStyle(fontSize: 9, color: _grey)),
          pw.Text('Date: ${Fmt.date(DateTime.parse(b.billDate))}',
              style: pw.TextStyle(fontSize: 9, color: _grey)),
        ],
      ),
      pw.SizedBox(height: 10),
      pw.Container(
        padding: const pw.EdgeInsets.all(8),
        decoration: pw.BoxDecoration(
          color: _lightGold,
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('Tenant: ${b.tenantName}',
                style: pw.TextStyle(
                    fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.Text('Room: ${b.roomNumber}',
                style: pw.TextStyle(
                    fontSize: 14, fontWeight: pw.FontWeight.bold)),
          ],
        ),
      ),
      pw.SizedBox(height: 12),
      pw.Text('Month: ${Fmt.monthLabel(b.monthKey)}',
          style: pw.TextStyle(fontSize: 10, color: _grey)),
      pw.SizedBox(height: 4),
      _section('Rent & Fixed Charges'),
      _kv('Basic Rent', Fmt.moneyRs(b.basicRent)),
      if (b.parking > 0) _kv('Parking', Fmt.moneyRs(b.parking)),
      if (b.maintenance > 0) _kv('Maintenance', Fmt.moneyRs(b.maintenance)),
      if (b.electricityCharge > 0) ...[
        _section('Electricity'),
        _kv('Previous Reading', Fmt.reading(b.previousReading)),
        _kv('Current Reading', Fmt.reading(b.currentReading)),
        _kv('Units Consumed', Fmt.reading(b.units)),
        _kv('Electricity Charges', Fmt.moneyRs(b.electricityCharge)),
      ],
      if (b.gasCharge > 0) ...[
        _section('Gas'),
        _kv('Previous Reading', Fmt.reading(b.gasPrev)),
        _kv('Current Reading', Fmt.reading(b.gasCurr)),
        _kv('Units Consumed', Fmt.reading(b.gasUnits)),
        _kv('Gas Charges', Fmt.moneyRs(b.gasCharge)),
      ],
      if (b.waterCharge > 0) ...[
        _section('Water'),
        _kv('Previous Reading', Fmt.reading(b.waterPrev)),
        _kv('Current Reading', Fmt.reading(b.waterCurr)),
        _kv('Units Consumed', Fmt.reading(b.waterUnits)),
        _kv('Water Charges', Fmt.moneyRs(b.waterCharge)),
      ],
      if (b.extraItems.isNotEmpty) ...[
        _section('Extra Charges'),
        for (final e in b.extraItems) _kv(e.label, Fmt.moneyRs(e.amount)),
      ],
      pw.SizedBox(height: 4),
      _kv('Previous Balance', Fmt.moneyRs(b.previousBalance)),
      pw.SizedBox(height: 10),
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: pw.BoxDecoration(
          color: _gold,
          borderRadius: pw.BorderRadius.circular(4),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('TOTAL AMOUNT DUE',
                style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white)),
            pw.Text(Fmt.moneyRs(b.totalDue),
                style: pw.TextStyle(
                    fontSize: 13,
                    fontWeight: pw.FontWeight.bold,
                    color: PdfColors.white)),
          ],
        ),
      ),
      pw.SizedBox(height: 14),
      if (qr != null || bizUpi.isNotEmpty)
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            if (qr != null) pw.Image(qr, width: 90, height: 90),
            pw.SizedBox(width: 12),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Scan to Pay',
                    style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: _dark)),
                if (bizUpi.isNotEmpty)
                  pw.Text('UPI: $bizUpi',
                      style: pw.TextStyle(fontSize: 9, color: _grey)),
              ],
            ),
          ],
        ),
      pw.SizedBox(height: 14),
      pw.Divider(color: _grey),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (s.owner.isNotEmpty)
                pw.Text('Owner: ${s.owner}',
                    style: pw.TextStyle(fontSize: 9, color: _dark)),
              if (s.panNumber.isNotEmpty)
                pw.Text('PAN: ${s.panNumber}',
                    style: pw.TextStyle(fontSize: 9, color: _grey)),
              if (s.phone.isNotEmpty)
                pw.Text(s.phone,
                    style: pw.TextStyle(fontSize: 9, color: _grey)),
            ],
          ),
          pw.Text('Thank You!',
              style: pw.TextStyle(
                  fontSize: 11,
                  fontStyle: pw.FontStyle.italic,
                  color: _gold)),
        ],
      ),
    ];
  }

  static Future<Uint8List> combinedBillsPdf(List<Bill> bills) async {
    final doc = pw.Document();

    if (bills.isEmpty) {
      doc.addPage(pw.Page(
        build: (ctx) => pw.Center(
          child: pw.Text('No bills for the selected period.'),
        ),
      ));
      return doc.save();
    }

    for (final b in bills) {
      final logo = await _logoForBill(b);
      final qr = await _qrForBill(b);
      doc.addPage(pw.MultiPage(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(24),
        build: (ctx) => _billWidgets(b, logo, qr),
      ));
    }

    return doc.save();
  }

  /// Rent bill PDF (A5, portrait).
  static Future<Uint8List> billPdf(Bill b) async {
    final logo = await _logoForBill(b);
    final qr = await _qrForBill(b);
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a5,
      margin: const pw.EdgeInsets.all(24),
      build: (ctx) => _billWidgets(b, logo, qr),
    ));
    return doc.save();
  }

  /// Statement of the last N months for one room: bills and payments.
  static Future<Uint8List> statementPdf({
    required Room room,
    required List<Bill> bills,
    required List<Payment> payments,
    required int months,
  }) async {
    final logo = await _logo();
    final doc = pw.Document();

    final billed = bills.fold<double>(0, (s, b) => s + b.totalDue);
    final paid = bills.fold<double>(0, (s, b) => s + b.amountPaid);

    pw.Widget cell(String text, {bool head = false, bool right = false}) =>
        pw.Padding(
          padding:
              const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: pw.Text(
            text,
            textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight:
                  head ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: head ? PdfColors.white : _dark,
            ),
          ),
        );

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (ctx) => [
        _header(logo, 'STATEMENT'),
        pw.SizedBox(height: 8),
        pw.Divider(color: _gold, thickness: 1.2),
        pw.SizedBox(height: 6),
        pw.Text(
          'Room ${room.roomNumber} - ${room.tenantName.isEmpty ? "Vacant" : room.tenantName}',
          style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text('Last $months months  |  Generated ${Fmt.date(DateTime.now())}',
            style: pw.TextStyle(fontSize: 9, color: _grey)),
        pw.SizedBox(height: 12),
        pw.Table(
          border: pw.TableBorder.all(color: PdfColor.fromHex('#DDDDDD')),
          columnWidths: {
            0: const pw.FlexColumnWidth(2),
            1: const pw.FlexColumnWidth(2.4),
            2: const pw.FlexColumnWidth(1.6),
            3: const pw.FlexColumnWidth(1.6),
            4: const pw.FlexColumnWidth(1.4),
          },
          children: [
            pw.TableRow(
              decoration: pw.BoxDecoration(color: _gold),
              children: [
                cell('Month', head: true),
                cell('Bill No', head: true),
                cell('Total Due', head: true, right: true),
                cell('Paid', head: true, right: true),
                cell('Status', head: true),
              ],
            ),
            ...bills.map((b) => pw.TableRow(children: [
                  cell(Fmt.monthLabel(b.monthKey)),
                  cell(b.billNumber),
                  cell(Fmt.moneyRs(b.totalDue), right: true),
                  cell(Fmt.moneyRs(b.amountPaid), right: true),
                  cell(b.status.toUpperCase()),
                ])),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text('Total billed: ${Fmt.moneyRs(billed)}',
                  style: pw.TextStyle(fontSize: 10)),
              pw.Text('Total received: ${Fmt.moneyRs(paid)}',
                  style: pw.TextStyle(fontSize: 10)),
              pw.Text('Outstanding: ${Fmt.moneyRs(billed - paid)}',
                  style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                      color: _gold)),
            ],
          ),
        ),
        if (payments.isNotEmpty) ...[
          pw.SizedBox(height: 14),
          pw.Text('Payments received',
              style:
                  pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.Table(
            border: pw.TableBorder.all(color: PdfColor.fromHex('#DDDDDD')),
            columnWidths: {
              0: const pw.FlexColumnWidth(2),
              1: const pw.FlexColumnWidth(1.6),
              2: const pw.FlexColumnWidth(1.4),
              3: const pw.FlexColumnWidth(3),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: _gold),
                children: [
                  cell('Date', head: true),
                  cell('Amount', head: true, right: true),
                  cell('Mode', head: true),
                  cell('Remarks', head: true),
                ],
              ),
              ...payments.map((p) => pw.TableRow(children: [
                    cell(Fmt.date(DateTime.parse(p.paymentDate))),
                    cell(Fmt.moneyRs(p.amount), right: true),
                    cell(p.mode),
                    cell(p.remarks),
                  ])),
            ],
          ),
        ],
      ],
    ));

    return doc.save();
  }
}
