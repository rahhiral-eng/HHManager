import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../core/constants.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'settings_service.dart';

/// Renders a branded bill as a PNG by drawing it on a Canvas, matching the
/// approved dark mockup (logo + ROOM NO. box, gold total bar). No `printing`
/// dependency is used.
class ImageService {
  static Future<ui.Image> _imageFromBytes(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  static Future<ui.Image> _logoFromPath(String? path) async {
    Uint8List bytes;
    if (!kIsWeb && path != null && path.isNotEmpty && File(path).existsSync()) {
      bytes = await File(path).readAsBytes();
    } else {
      bytes = (await rootBundle.load('assets/logo.png')).buffer.asUint8List();
    }
    return _imageFromBytes(bytes);
  }

  static Future<ui.Image?> _qrFromPath(String? path) async {
    if (kIsWeb || path == null || path.isEmpty || !File(path).existsSync()) return null;
    final bytes = await File(path).readAsBytes();
    return _imageFromBytes(bytes);
  }

  /// Prefer the property's stored base64 (survives backup/restore), then a
  /// live file path, then the bundled app logo.
  static Future<ui.Image> _logoForBill(Bill b) async {
    final prop = await DBHelper.instance.getProperty(b.propertyId);
    if (prop != null && prop.logoData.isNotEmpty) {
      try {
        return _imageFromBytes(base64Decode(prop.logoData));
      } catch (_) {}
    }
    return _logoFromPath(
        b.bizLogo.isNotEmpty ? b.bizLogo : AppSettings.instance.logoPath);
  }

  static Future<ui.Image?> _qrForBill(Bill b) async {
    final prop = await DBHelper.instance.getProperty(b.propertyId);
    if (prop != null && prop.qrData.isNotEmpty) {
      try {
        return _imageFromBytes(base64Decode(prop.qrData));
      } catch (_) {}
    }
    return _qrFromPath(
        b.bizQr.isNotEmpty ? b.bizQr : AppSettings.instance.qrPath);
  }

  static const double _w = 1080;

  static Future<Uint8List> billImage(Bill b) async {
    final bizName =
        b.bizName.isNotEmpty ? b.bizName : AppSettings.instance.businessName;
    final bizTagline =
        b.bizTagline.isNotEmpty ? b.bizTagline : AppSettings.instance.tagline;
    final bizUpi = b.bizUpi.isNotEmpty ? b.bizUpi : AppSettings.instance.upiId;
    final logo = await _logoForBill(b);
    final qr = await _qrForBill(b);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    const pad = 44.0;
    const gold = AppColors.gold;
    const cardBg = Color(0xFF141414);
    const rowLabel = Color(0xFFBDBDBD);

    // Row format: (label, amount). An empty amount ('') marks a section header.
    final rows = <(String, String)>[
      ('RENT & FIXED', ''),
      ('Basic Rent', Fmt.money(b.basicRent)),
      if (b.parking > 0) ('Parking', Fmt.money(b.parking)),
      if (b.maintenance > 0) ('Maintenance', Fmt.money(b.maintenance)),
      if (b.electricityCharge > 0) ...[
        ('ELECTRICITY', ''),
        ('Previous Reading', Fmt.reading(b.previousReading)),
        ('Current Reading', Fmt.reading(b.currentReading)),
        ('Units Consumed', Fmt.reading(b.units)),
        ('Charges', Fmt.money(b.electricityCharge)),
      ],
      if (b.gasCharge > 0) ...[
        ('GAS', ''),
        ('Previous Reading', Fmt.reading(b.gasPrev)),
        ('Current Reading', Fmt.reading(b.gasCurr)),
        ('Units Consumed', Fmt.reading(b.gasUnits)),
        ('Charges', Fmt.money(b.gasCharge)),
      ],
      if (b.waterCharge > 0) ...[
        ('WATER', ''),
        ('Previous Reading', Fmt.reading(b.waterPrev)),
        ('Current Reading', Fmt.reading(b.waterCurr)),
        ('Units Consumed', Fmt.reading(b.waterUnits)),
        ('Charges', Fmt.money(b.waterCharge)),
      ],
      if (b.extraItems.isNotEmpty) ...[
        ('EXTRA CHARGES', ''),
        for (final e in b.extraItems) (e.label, Fmt.money(e.amount)),
      ],
      ('', ''), // spacer
      ('Previous Balance', Fmt.money(b.previousBalance)),
    ];

    // ---- measure ----
    const headerH = 200.0;
    const rowH = 62.0;
    final rowsBlockH = rows.length * rowH;
    const totalBarH = 100.0;
    final hasQr = qr != null || bizUpi.isNotEmpty;
    final footerH = hasQr ? 520.0 : 220.0;
    final height = pad + headerH + rowsBlockH + 30 + totalBarH + footerH + pad;

    // ---- background ----
    canvas.drawRect(
        Rect.fromLTWH(0, 0, _w, height), Paint()..color = const Color(0xFF0B0B0B));
    // subtle gold frame
    final frame = Paint()
      ..color = gold.withOpacity(0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(14, 14, _w - 28, height - 28),
            const Radius.circular(20)),
        frame);

    double y = pad + 8;

    // ---- logo + name ----
    final logoSize = 110.0;
    canvas.drawImageRect(
      logo,
      Rect.fromLTWH(0, 0, logo.width.toDouble(), logo.height.toDouble()),
      Rect.fromLTWH(pad, y, logoSize, logoSize),
      Paint(),
    );
    _text(canvas, bizName.toUpperCase(),
        offset: Offset(pad + logoSize + 20, y + 16),
        size: 38, color: gold, weight: FontWeight.w800);
    _text(canvas, bizTagline,
        offset: Offset(pad + logoSize + 22, y + 66),
        size: 18, color: rowLabel, letterSpacing: 2);

    // ---- ROOM NO. box (right) ----
    final boxW = 150.0, boxH = 120.0;
    final boxRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(_w - pad - boxW, y, boxW, boxH),
        const Radius.circular(12));
    canvas.drawRRect(boxRect, Paint()..color = gold);
    _text(canvas, 'ROOM NO.',
        offset: Offset(_w - pad - boxW, y + 14), size: 18,
        color: Colors.black, weight: FontWeight.w700,
        maxWidth: boxW, center: true);
    _text(canvas, b.roomNumber,
        offset: Offset(_w - pad - boxW, y + 36), size: 52,
        color: Colors.black, weight: FontWeight.w900,
        maxWidth: boxW, center: true);

    y += logoSize + 24;

    // ---- RENT BILL title + meta ----
    _text(canvas, 'RENT BILL',
        offset: Offset(pad, y), size: 40, color: Colors.white,
        weight: FontWeight.w800);
    y += 60;
    _text(canvas, 'Bill No:   ${b.billNumber}',
        offset: Offset(pad, y), size: 24, color: rowLabel);
    _text(canvas, 'Tenant',
        offset: Offset(_w - pad - 420, y - 42), size: 20, color: rowLabel,
        maxWidth: 420, alignRight: true);
    _text(canvas, b.tenantName,
        offset: Offset(_w - pad - 420, y - 12), size: 40, color: Colors.white,
        weight: FontWeight.w800, maxWidth: 420, alignRight: true);
    y += 36;
    _text(canvas, 'Date:      ${Fmt.date(DateTime.parse(b.billDate))}',
        offset: Offset(pad, y), size: 24, color: rowLabel);
    y += 36;
    _text(canvas, 'Month:    ${Fmt.monthLabel(b.monthKey)}',
        offset: Offset(pad, y), size: 24, color: rowLabel);

    // ---- line items card ----
    y += 54;
    final cardTop = y;
    final cardRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(pad, cardTop, _w - pad * 2, rowsBlockH),
        const Radius.circular(12));
    canvas.drawRRect(cardRect, Paint()..color = cardBg);

    const gold2 = AppColors.gold;
    double ry = cardTop + 16;
    for (final r in rows) {
      final isHeader = r.$2.isEmpty && r.$1.isNotEmpty &&
          r.$1 == r.$1.toUpperCase();
      final isSpacer = r.$1.isEmpty && r.$2.isEmpty;
      if (isSpacer) {
        ry += rowH * 0.4;
        continue;
      }
      if (isHeader) {
        _text(canvas, r.$1,
            offset: Offset(pad + 22, ry), size: 22, color: gold2,
            weight: FontWeight.w800, letterSpacing: 1);
      } else {
        _text(canvas, r.$1,
            offset: Offset(pad + 22, ry), size: 25, color: rowLabel);
        _text(canvas, r.$2,
            offset: Offset(_w - pad - 400 - 22, ry), size: 25,
            color: Colors.white, weight: FontWeight.w600,
            maxWidth: 400, alignRight: true);
      }
      ry += rowH;
    }

    // ---- total bar ----
    y = cardTop + rowsBlockH + 30;
    final totalRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(pad, y, _w - pad * 2, totalBarH),
        const Radius.circular(12));
    canvas.drawRRect(totalRect, Paint()..color = gold);
    _text(canvas, 'TOTAL AMOUNT DUE',
        offset: Offset(pad + 24, y + 32), size: 30, color: Colors.black,
        weight: FontWeight.w800);
    _text(canvas, Fmt.money(b.totalDue),
        offset: Offset(_w - pad - 420, y + 26), size: 40, color: Colors.black,
        weight: FontWeight.w900, maxWidth: 396, alignRight: true);

    // ---- footer ----
    y += totalBarH + 26;
    _text(canvas, 'Please Pay Before The Due Date.',
        offset: Offset(pad, y), size: 22, color: rowLabel);
    _text(canvas, 'Thank You!',
        offset: Offset(_w - pad - 260, y - 4), size: 28, color: gold,
        weight: FontWeight.w700, maxWidth: 260, alignRight: true,
        italic: true);

    // ---- payment QR + UPI ----
    if (qr != null || bizUpi.isNotEmpty) {
      y += 44;
      final qrSize = 190.0;
      if (qr != null) {
        // White backing so dark-theme background doesn't ruin scannability.
        final bg = RRect.fromRectAndRadius(
            Rect.fromLTWH(pad - 8, y - 8, qrSize + 16, qrSize + 16),
            const Radius.circular(10));
        canvas.drawRRect(bg, Paint()..color = Colors.white);
        canvas.drawImageRect(
          qr,
          Rect.fromLTWH(0, 0, qr.width.toDouble(), qr.height.toDouble()),
          Rect.fromLTWH(pad, y, qrSize, qrSize),
          Paint(),
        );
      }
      final textX = qr != null ? pad + qrSize + 30 : pad;
      _text(canvas, 'Scan To Pay',
          offset: Offset(textX, y + 20), size: 26, color: gold,
          weight: FontWeight.w700);
      if (bizUpi.isNotEmpty) {
        _text(canvas, 'UPI: $bizUpi',
            offset: Offset(textX, y + 60), size: 22, color: rowLabel,
            maxWidth: _w - textX - pad);
      }
      y += qrSize + 24;
    } else {
      y += 50;
    }

    // ---- owner / PAN block ----
    final s2 = AppSettings.instance;
    if (s2.owner.isNotEmpty) {
      _text(canvas, 'Owner: ${s2.owner}',
          offset: Offset(pad, y), size: 22, color: Colors.white,
          weight: FontWeight.w600, maxWidth: _w - pad * 2);
      y += 32;
    }
    if (s2.panNumber.isNotEmpty) {
      _text(canvas, 'PAN: ${s2.panNumber}',
          offset: Offset(pad, y), size: 20, color: rowLabel,
          maxWidth: _w - pad * 2);
      y += 30;
    }

    final picture = recorder.endRecording();
    final img = await picture.toImage(_w.toInt(), height.toInt());
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    return bytes!.buffer.asUint8List();
  }

  static void _text(
    Canvas canvas,
    String text, {
    required Offset offset,
    required double size,
    required Color color,
    FontWeight weight = FontWeight.normal,
    double maxWidth = 1000,
    bool alignRight = false,
    bool center = false,
    bool italic = false,
    double letterSpacing = 0,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontWeight: weight,
          letterSpacing: letterSpacing,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: center
          ? TextAlign.center
          : (alignRight ? TextAlign.right : TextAlign.left),
    );
    tp.layout(maxWidth: maxWidth);
    double dx = offset.dx;
    if (center) {
      dx = offset.dx + (maxWidth - tp.width) / 2;
    } else if (alignRight) {
      dx = offset.dx + (maxWidth - tp.width);
    }
    tp.paint(canvas, Offset(dx, offset.dy));
  }
}
