import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../core/constants.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'settings_service.dart';

/// Renders a branded bill as a PNG by drawing it on a Canvas, matching the
/// approved dark mockup (logo + ROOM NO. box, gold total bar). No `printing`
/// dependency is used.
class ImageService {
  static Future<ui.Image> _logo() async {
    final path = AppSettings.instance.logoPath;
    Uint8List bytes;
    if (path != null && File(path).existsSync()) {
      bytes = await File(path).readAsBytes();
    } else {
      bytes = (await rootBundle.load('assets/logo.png')).buffer.asUint8List();
    }
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  static const double _w = 1080;

  static Future<Uint8List> billImage(Bill b) async {
    final logo = await _logo();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    const pad = 44.0;
    const gold = AppColors.gold;
    const cardBg = Color(0xFF141414);
    const rowLabel = Color(0xFFBDBDBD);

    final rows = <(String, String)>[
      ('Basic Rent', Fmt.money(b.basicRent)),
      ('Previous Meter Reading', Fmt.reading(b.previousReading)),
      ('Current Meter Reading', Fmt.reading(b.currentReading)),
      ('Units Consumed', Fmt.reading(b.units)),
      ('Electricity Charges', Fmt.money(b.electricityCharge)),
      if (b.gasCharge > 0) ('Gas Charges', Fmt.money(b.gasCharge)),
      if (b.waterCharge > 0) ('Water Charges', Fmt.money(b.waterCharge)),
      if (b.parking > 0) ('Parking', Fmt.money(b.parking)),
      if (b.maintenance > 0) ('Maintenance', Fmt.money(b.maintenance)),
      if (b.extraTotal > 0) ('Other Charges', Fmt.money(b.extraTotal)),
      ('Previous Balance', Fmt.money(b.previousBalance)),
    ];

    // ---- measure ----
    const headerH = 200.0;
    const rowH = 62.0;
    final rowsBlockH = rows.length * rowH;
    const totalBarH = 100.0;
    const footerH = 90.0;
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
    _text(canvas, AppSettings.instance.businessName.toUpperCase(),
        offset: Offset(pad + logoSize + 20, y + 16),
        size: 38, color: gold, weight: FontWeight.w800);
    _text(canvas, AppSettings.instance.tagline,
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
        offset: Offset(_w - pad - 260, y - 30), size: 20, color: rowLabel,
        maxWidth: 260, alignRight: true);
    _text(canvas, b.tenantName,
        offset: Offset(_w - pad - 260, y), size: 26, color: Colors.white,
        weight: FontWeight.w700, maxWidth: 260, alignRight: true);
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

    double ry = cardTop + 16;
    for (final r in rows) {
      _text(canvas, r.$1,
          offset: Offset(pad + 22, ry), size: 25, color: rowLabel);
      _text(canvas, r.$2,
          offset: Offset(_w - pad - 400 - 22, ry), size: 25,
          color: Colors.white, weight: FontWeight.w600,
          maxWidth: 400, alignRight: true);
      ry += rowH;
      if (r != rows.last) {
        final div = Paint()
          ..color = const Color(0xFF2A2A2A)
          ..strokeWidth = 1;
        canvas.drawLine(Offset(pad + 22, ry - 14),
            Offset(_w - pad - 22, ry - 14), div);
      }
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
    _text(canvas, 'Please pay before the due date.',
        offset: Offset(pad, y), size: 22, color: rowLabel);
    _text(canvas, 'Thank You!',
        offset: Offset(_w - pad - 260, y - 4), size: 28, color: gold,
        weight: FontWeight.w700, maxWidth: 260, alignRight: true,
        italic: true);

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
