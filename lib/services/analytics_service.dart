import '../database/db_helper.dart';
import '../models/models.dart';

/// Aggregated metrics for one property in a given month.
class PropertyMetrics {
  final Property property;
  final int totalRooms;
  final int occupiedRooms;
  final int vacantRooms;
  final double billed;
  final double collected;
  final double expenses;
  final double outstanding; // sum of this month's unpaid bill amounts
  final double vacancyPct;
  final double lostRent;

  const PropertyMetrics({
    required this.property,
    required this.totalRooms,
    required this.occupiedRooms,
    required this.vacantRooms,
    required this.billed,
    required this.collected,
    required this.expenses,
    required this.outstanding,
    required this.vacancyPct,
    required this.lostRent,
  });

  double get occupancyRate =>
      totalRooms == 0 ? 0 : occupiedRooms / totalRooms;
  double get collectionRate => billed == 0 ? 1 : (collected / billed).clamp(0, 1);
  double get netProfit => collected - expenses;

  /// Property health score 0-100 (occupancy, collection, outstanding control,
  /// expense control).
  int get healthScore {
    final occ = occupancyRate * 30; // up to 30
    final coll = collectionRate * 35; // up to 35
    final outCtrl =
        (1 - (billed == 0 ? 0 : (outstanding / billed).clamp(0, 1))) * 20;
    final expCtrl =
        (1 - (collected == 0 ? 0 : (expenses / collected).clamp(0, 1))) * 15;
    final score = occ + coll + outCtrl + expCtrl;
    return score.round().clamp(0, 100);
  }

  String get healthLabel {
    final s = healthScore;
    if (s >= 85) return 'Excellent';
    if (s >= 70) return 'Good';
    if (s >= 50) return 'Fair';
    return 'Needs Attention';
  }
}

/// A single insight card.
class Insight {
  final String title;
  final String detail;
  final InsightTone tone;
  const Insight(this.title, this.detail, this.tone);
}

enum InsightTone { positive, warning, negative, neutral }

class AnalyticsService {
  /// Gather metrics for one property for [monthKey].
  static Future<PropertyMetrics> metricsFor(
      Property p, String monthKey) async {
    final db = DBHelper.instance;
    final rooms = await db.getRooms(propertyId: p.id);
    final bills = await db.getBillsForMonth(monthKey, propertyId: p.id);
    final payments = await db.getPaymentsForMonth(monthKey, propertyId: p.id);
    final expenses =
        await db.expensesTotalForMonth(monthKey, propertyId: p.id);
    final vac = await db.vacancyStats(propertyId: p.id);

    final occupied = rooms.where((r) => r.isOccupied).length;
    final billed = bills.fold<double>(0, (s, b) => s + b.totalDue);
    final collected = payments.fold<double>(0, (s, pay) => s + pay.amount);
    final outstanding = bills.fold<double>(0, (s, b) => s + b.outstanding);

    return PropertyMetrics(
      property: p,
      totalRooms: rooms.length,
      occupiedRooms: occupied,
      vacantRooms: rooms.length - occupied,
      billed: billed,
      collected: collected,
      expenses: expenses,
      outstanding: outstanding,
      vacancyPct: vac['vacancyPct'] ?? 0,
      lostRent: vac['lostRent'] ?? 0,
    );
  }

  /// Metrics for all properties, ranked by health score (desc).
  static Future<List<PropertyMetrics>> rankedProperties(
      String monthKey) async {
    final props = await DBHelper.instance.getProperties();
    final list = <PropertyMetrics>[];
    for (final p in props) {
      list.add(await metricsFor(p, monthKey));
    }
    list.sort((a, b) {
      final byScore = b.healthScore.compareTo(a.healthScore);
      if (byScore != 0) return byScore;
      return b.netProfit.compareTo(a.netProfit);
    });
    return list;
  }

  /// Unit (room) health score 0-100, based on the data we track: unpaid
  /// balance vs rent, vacancy duration, and recent bill payment rate.
  static Future<({int score, List<String> reasons})> unitHealth(
      Room room) async {
    final reasons = <String>[];

    // Payment health (40): lower unpaid balance relative to rent is better.
    double payHealth;
    if (room.basicRent <= 0) {
      payHealth = 40;
    } else {
      final ratio = (room.balance / room.basicRent).clamp(0, 1);
      payHealth = (1 - ratio) * 40;
      if (room.balance > 0) {
        reasons.add('Outstanding balance of Rs. ${room.balance.round()}');
      }
    }

    // Occupancy / vacancy (30).
    double occHealth;
    if (room.isOccupied) {
      occHealth = 30;
    } else {
      final days = DBHelper.vacantDays(room);
      // Lose points the longer it's vacant (0 at ~90 days).
      occHealth = (1 - (days / 90).clamp(0, 1)) * 30;
      reasons.add(days > 0 ? 'Vacant for $days days' : 'Currently vacant');
    }

    // Recent bill payment rate (30): last up to 6 bills.
    final bills = await DBHelper.instance.getBillsForRoom(room.id!);
    double billHealth;
    if (bills.isEmpty) {
      billHealth = 30;
    } else {
      final recent = bills.take(6).toList();
      final paid =
          recent.where((b) => b.status == BillStatus.paid).length;
      billHealth = (paid / recent.length) * 30;
      final unpaid = recent.length - paid;
      if (unpaid > 0) {
        reasons.add('$unpaid of last ${recent.length} bills unpaid/partial');
      }
    }

    final score = (payHealth + occHealth + billHealth).round().clamp(0, 100);
    if (reasons.isEmpty) reasons.add('No issues detected');
    return (score: score, reasons: reasons);
  }

  /// Rule-based insights for a property, comparing this month to last month.
  static Future<List<Insight>> insightsFor(
      Property p, String monthKey) async {
    final db = DBHelper.instance;
    final now = _parseMonth(monthKey);
    final prevKey = _monthKey(DateTime(now.year, now.month - 1));

    final cur = await metricsFor(p, monthKey);
    final prev = await metricsFor(p, prevKey);
    final rooms = await db.getRooms(propertyId: p.id);
    final insights = <Insight>[];

    // Collection trend.
    if (prev.collected > 0) {
      final change =
          ((cur.collected - prev.collected) / prev.collected) * 100;
      if (change <= -15) {
        insights.add(Insight('Collection dropped',
            'Collection is down ${change.abs().round()}% vs last month.',
            InsightTone.negative));
      } else if (change >= 15) {
        insights.add(Insight('Collection improved',
            'Collection is up ${change.round()}% vs last month.',
            InsightTone.positive));
      }
    }

    // Expense trend.
    if (prev.expenses > 0) {
      final change = ((cur.expenses - prev.expenses) / prev.expenses) * 100;
      if (change >= 25) {
        insights.add(Insight('Expenses rising',
            'Expenses are up ${change.round()}% vs last month - review maintenance and utility costs.',
            InsightTone.warning));
      }
    } else if (cur.expenses > 0 && prev.expenses == 0) {
      insights.add(Insight('New expenses logged',
          'Rs. ${cur.expenses.round()} in expenses this month (none last month).',
          InsightTone.neutral));
    }

    // Long-vacant units.
    final longVacant = rooms
        .where((r) => !r.isOccupied && DBHelper.vacantDays(r) >= 30)
        .toList();
    if (longVacant.isNotEmpty) {
      final rms = longVacant.map((r) => r.roomNumber).join(', ');
      insights.add(Insight('Long-vacant units',
          'Room(s) $rms vacant 30+ days. Estimated lost rent Rs. ${cur.lostRent.round()}.',
          InsightTone.warning));
    }

    // Occupancy change.
    if (prev.totalRooms > 0 &&
        (cur.occupancyRate - prev.occupancyRate).abs() >= 0.15) {
      final up = cur.occupancyRate > prev.occupancyRate;
      insights.add(Insight(up ? 'Occupancy improved' : 'Occupancy declined',
          'Occupancy is now ${(cur.occupancyRate * 100).round()}% (was ${(prev.occupancyRate * 100).round()}% last month).',
          up ? InsightTone.positive : InsightTone.negative));
    }

    // Outstanding dues.
    if (cur.outstanding > 0) {
      insights.add(Insight('Outstanding dues',
          'Rs. ${cur.outstanding.round()} still uncollected this month.',
          InsightTone.warning));
    }

    // Profit.
    if (cur.netProfit > 0 && cur.billed > 0) {
      insights.add(Insight('Profit this month',
          'Net (collected minus expenses) is Rs. ${cur.netProfit.round()}.',
          InsightTone.positive));
    } else if (cur.netProfit < 0) {
      insights.add(Insight('Running at a loss',
          'Expenses exceeded collections by Rs. ${cur.netProfit.abs().round()} this month.',
          InsightTone.negative));
    }

    if (insights.isEmpty) {
      insights.add(const Insight('All steady',
          'No unusual activity detected this month.', InsightTone.neutral));
    }
    return insights;
  }

  static DateTime _parseMonth(String key) {
    final parts = key.split('-');
    return DateTime(int.parse(parts[0]), int.parse(parts[1]));
  }

  static String _monthKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';
}
