import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../core/constants.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Renders a branded bill as a PNG by drawing it on a Canvas. This avoids
/// the `printing` package (and its high-SDK Android dependencies) entirely.
class ImageService {
  static ui.Image? _logoCache;

  static Future<ui.Image> _logo() async {
    if (_logoCache != null) return _logoCache!;
    final data = await rootBundle.load('assets/logo.png');
    final codec =
        await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    _logoCache = frame.image;
    return _logoCache!;
  }

  static const double _w = 1080; // output width in px

  static Future<Uint8List> billImage(Bill b) async {
    final logo = await _logo();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    // Rows shown on the tenant-facing bill (no rate, no paid, no balance-after)
    final rows = <(String, String)>[
      ('Basic Rent', Fmt.money(b.basicRent)),
      ('Previous Meter Reading', Fmt.reading(b.previousReading)),
      ('Current Meter Reading', Fmt.reading(b.currentReading)),
      ('Units Consumed', Fmt.reading(b.units)),
      ('Electricity Charges', Fmt.money(b.electricityCharge)),
      ('Previous Balance', Fmt.money(b.previousBalance)),
    ];

    // Compute total height
    const pad = 48.0;
    double y = 0;
    final double headerH = 220;
    final double metaH = 150;
    final double rowsH = rows.length * 58 + 20;
    final double totalBarH = 110;
    final double footerH = 120;
    final double height =
        headerH + metaH + rowsH + totalBarH + footerH + pad;

    final bg = Paint()..color = const Color(0xFF121212);
    canvas.drawRect(Rect.fromLTWH(0, 0, _w, height), bg);

    // Gold top border
    final gold = Paint()..color = AppColors.gold;
    canvas.drawRect(Rect.fromLTWH(0, 0, _w, 10), gold);

    // Logo
    y = 40;
    final logoSize = 130.0;
    final src = Rect.fromLTWH(
        0, 0, logo.width.toDouble(), logo.height.toDouble());
    final dst = Rect.fromLTWH(pad, y, logoSize, logoSize);
    canvas.drawImageRect(logo, src, dst, Paint());

    // Property name + address (right of logo)
    _text(canvas, Property.name.toUpperCase(),
        offset: Offset(pad + logoSize + 24, y + 8),
        size: 40, color: AppColors.gold, weight: FontWeight.w800);
    _text(canvas, Property.address,
        offset: Offset(pad + logoSize + 24, y + 62),
        size: 22, color: AppColors.textSecondary, maxWidth: 620);
    _text(canvas, Property.phone,
        offset: Offset(pad + logoSize + 24, y + 100),
        size: 22, color: AppColors.textSecondary);

    // "RENT BILL" title
    y += headerH - 40;
    _text(canvas, 'RENT BILL',
        offset: Offset(pad, y), size: 34, color: Colors.white,
        weight: FontWeight.w800);
    _text(canvas, Fmt.monthLabel(b.monthKey),
        offset: Offset(pad, y + 44), size: 24,
        color: AppColors.textSecondary);

    // Bill no / date (right aligned block)
    _text(canvas, 'Bill No: ${b.billNumber}',
        offset: Offset(_w - pad - 380, y), size: 22,
        color: AppColors.textSecondary, maxWidth: 380);
    _text(canvas, 'Date: ${Fmt.date(DateTime.parse(b.billDate))}',
        offset: Offset(_w - pad - 380, y + 34), size: 22,
        color: AppColors.textSecondary, maxWidth: 380);

    // Tenant / room band
    y += 100;
    final band = Paint()..color = const Color(0xFF20180A);
    final bandRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(pad, y, _w - pad * 2, 60),
        const Radius.circular(10));
    canvas.drawRRect(bandRect, band);
    _text(canvas, 'Tenant: ${b.tenantName}',
        offset: Offset(pad + 20, y + 14), size: 26, color: Colors.white,
        weight: FontWeight.w700);
    _text(canvas, 'Room: ${b.roomNumber}',
        offset: Offset(_w - pad - 220, y + 14), size: 26,
        color: AppColors.gold, weight: FontWeight.w700, maxWidth: 200);

    // Line items
    y += 90;
    for (final r in rows) {
      _text(canvas, r.$1,
          offset: Offset(pad, y), size: 26,
          color: AppColors.textSecondary);
      _text(canvas, r.$2,
          offset: Offset(_w - pad - 400, y), size: 26, color: Colors.white,
          weight: FontWeight.w600, maxWidth: 400, alignRight: true);
      // divider
      final div = Paint()
        ..color = const Color(0xFF2A2A2A)
        ..strokeWidth = 1;
      canvas.drawLine(
          Offset(pad, y + 44), Offset(_w - pad, y + 44), div);
      y += 58;
    }

    // Total bar
    y += 10;
    final totalRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(pad, y, _w - pad * 2, 80),
        const Radius.circular(10));
    canvas.drawRRect(totalRect, gold);
    _text(canvas, 'TOTAL AMOUNT DUE',
        offset: Offset(pad + 24, y + 22), size: 30, color: Colors.black,
        weight: FontWeight.w800);
    _text(canvas, Fmt.money(b.totalDue),
        offset: Offset(_w - pad - 400, y + 20), size: 34, color: Colors.black,
        weight: FontWeight.w800, maxWidth: 376, alignRight: true);

    // Footer
    y += 120;
    _text(canvas, 'Please pay at the earliest.',
        offset: Offset(pad, y), size: 22, color: AppColors.textSecondary);
    _text(canvas, 'Thank You!',
        offset: Offset(_w - pad - 240, y), size: 26, color: AppColors.gold,
        weight: FontWeight.w700, maxWidth: 240, alignRight: true);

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
    double maxWidth = 900,
    bool alignRight = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: color, fontSize: size, fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
      textAlign: alignRight ? TextAlign.right : TextAlign.left,
    );
    tp.layout(maxWidth: maxWidth);
    final dx = alignRight ? offset.dx + (maxWidth - tp.width) : offset.dx;
    tp.paint(canvas, Offset(dx, offset.dy));
  }
}
