/// Room statuses.
class RoomStatus {
  static const String occupied = 'occupied';
  static const String vacant = 'vacant';
}

/// Bill statuses.
class BillStatus {
  static const String pending = 'pending';
  static const String partial = 'partial';
  static const String paid = 'paid';
}

class Room {
  final int? id;
  final String roomNumber;
  final String tenantName;
  final String tenantPhone;
  final double basicRent;
  final double ratePerUnit;
  final double securityDeposit;
  final double balance; // running outstanding balance (internal only)
  final double lastReading; // latest electricity meter reading
  final String status;
  final String notes;
  final double gasRate;
  final double gasReading;
  final double waterRate;
  final double waterReading;
  final double parking;
  final double maintenance;

  const Room({
    this.id,
    required this.roomNumber,
    this.tenantName = '',
    this.tenantPhone = '',
    this.basicRent = 0,
    this.ratePerUnit = 0,
    this.securityDeposit = 0,
    this.balance = 0,
    this.lastReading = 0,
    this.status = RoomStatus.vacant,
    this.notes = '',
    this.gasRate = 0,
    this.gasReading = 0,
    this.waterRate = 0,
    this.waterReading = 0,
    this.parking = 0,
    this.maintenance = 0,
  });

  bool get isOccupied => status == RoomStatus.occupied;
  bool get hasGas => gasRate > 0;
  bool get hasWater => waterRate > 0;

  Room copyWith({
    int? id,
    String? roomNumber,
    String? tenantName,
    String? tenantPhone,
    double? basicRent,
    double? ratePerUnit,
    double? securityDeposit,
    double? balance,
    double? lastReading,
    String? status,
    String? notes,
    double? gasRate,
    double? gasReading,
    double? waterRate,
    double? waterReading,
    double? parking,
    double? maintenance,
  }) {
    return Room(
      id: id ?? this.id,
      roomNumber: roomNumber ?? this.roomNumber,
      tenantName: tenantName ?? this.tenantName,
      tenantPhone: tenantPhone ?? this.tenantPhone,
      basicRent: basicRent ?? this.basicRent,
      ratePerUnit: ratePerUnit ?? this.ratePerUnit,
      securityDeposit: securityDeposit ?? this.securityDeposit,
      balance: balance ?? this.balance,
      lastReading: lastReading ?? this.lastReading,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      gasRate: gasRate ?? this.gasRate,
      gasReading: gasReading ?? this.gasReading,
      waterRate: waterRate ?? this.waterRate,
      waterReading: waterReading ?? this.waterReading,
      parking: parking ?? this.parking,
      maintenance: maintenance ?? this.maintenance,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'room_number': roomNumber,
        'tenant_name': tenantName,
        'tenant_phone': tenantPhone,
        'basic_rent': basicRent,
        'rate_per_unit': ratePerUnit,
        'security_deposit': securityDeposit,
        'balance': balance,
        'last_reading': lastReading,
        'status': status,
        'notes': notes,
        'gas_rate': gasRate,
        'gas_reading': gasReading,
        'water_rate': waterRate,
        'water_reading': waterReading,
        'parking': parking,
        'maintenance': maintenance,
      };

  factory Room.fromMap(Map<String, dynamic> m) => Room(
        id: m['id'] as int?,
        roomNumber: (m['room_number'] ?? '') as String,
        tenantName: (m['tenant_name'] ?? '') as String,
        tenantPhone: (m['tenant_phone'] ?? '') as String,
        basicRent: (m['basic_rent'] as num?)?.toDouble() ?? 0,
        ratePerUnit: (m['rate_per_unit'] as num?)?.toDouble() ?? 0,
        securityDeposit: (m['security_deposit'] as num?)?.toDouble() ?? 0,
        balance: (m['balance'] as num?)?.toDouble() ?? 0,
        lastReading: (m['last_reading'] as num?)?.toDouble() ?? 0,
        status: (m['status'] ?? RoomStatus.vacant) as String,
        notes: (m['notes'] ?? '') as String,
        gasRate: (m['gas_rate'] as num?)?.toDouble() ?? 0,
        gasReading: (m['gas_reading'] as num?)?.toDouble() ?? 0,
        waterRate: (m['water_rate'] as num?)?.toDouble() ?? 0,
        waterReading: (m['water_reading'] as num?)?.toDouble() ?? 0,
        parking: (m['parking'] as num?)?.toDouble() ?? 0,
        maintenance: (m['maintenance'] as num?)?.toDouble() ?? 0,
      );
}

/// A generated bill. All figures are snapshots taken at generation time and
/// are never recalculated afterwards (PRD: bills are locked).
class Bill {
  final int? id;
  final String billNumber;
  final int roomId;
  final String roomNumber;
  final String tenantName;
  final String tenantPhone;
  final String monthKey; // yyyy-MM
  final String billDate; // ISO date string
  final double basicRent;
  final double previousReading;
  final double currentReading;
  final double units;
  final double ratePerUnit; // internal only, never printed on the bill
  final double electricityCharge;
  final double previousBalance;
  final double totalDue;
  final double amountPaid;
  final String status;
  final String meterNote; // e.g. meter replacement details
  final String sentAt; // ISO date when the bill was shared; '' if not sent
  final double gasPrev;
  final double gasCurr;
  final double gasUnits;
  final double gasCharge;
  final double waterPrev;
  final double waterCurr;
  final double waterUnits;
  final double waterCharge;
  final double parking;
  final double maintenance;
  final double extraTotal;
  final String extraNote;

  const Bill({
    this.id,
    required this.billNumber,
    required this.roomId,
    required this.roomNumber,
    required this.tenantName,
    required this.tenantPhone,
    required this.monthKey,
    required this.billDate,
    required this.basicRent,
    required this.previousReading,
    required this.currentReading,
    required this.units,
    required this.ratePerUnit,
    required this.electricityCharge,
    required this.previousBalance,
    required this.totalDue,
    this.amountPaid = 0,
    this.status = BillStatus.pending,
    this.meterNote = '',
    this.sentAt = '',
    this.gasPrev = 0,
    this.gasCurr = 0,
    this.gasUnits = 0,
    this.gasCharge = 0,
    this.waterPrev = 0,
    this.waterCurr = 0,
    this.waterUnits = 0,
    this.waterCharge = 0,
    this.parking = 0,
    this.maintenance = 0,
    this.extraTotal = 0,
    this.extraNote = '',
  });

  bool get isSent => sentAt.isNotEmpty;

  /// Parses [extraNote] ("desc|amount;;desc|amount") into (label, amount) pairs
  /// for itemized display on the bill.
  List<({String label, double amount})> get extraItems {
    if (extraNote.trim().isEmpty) return const [];
    final out = <({String label, double amount})>[];
    for (final part in extraNote.split(';;')) {
      final i = part.lastIndexOf('|');
      if (i == -1) continue;
      final label = part.substring(0, i).trim();
      final amt = double.tryParse(part.substring(i + 1).trim()) ?? 0;
      out.add((label: label.isEmpty ? 'Extra charge' : label, amount: amt));
    }
    return out;
  }

  double get outstanding =>
      (totalDue - amountPaid) < 0 ? 0 : totalDue - amountPaid;

  Map<String, dynamic> toMap() => {
        'id': id,
        'bill_number': billNumber,
        'room_id': roomId,
        'room_number': roomNumber,
        'tenant_name': tenantName,
        'tenant_phone': tenantPhone,
        'month_key': monthKey,
        'bill_date': billDate,
        'basic_rent': basicRent,
        'previous_reading': previousReading,
        'current_reading': currentReading,
        'units': units,
        'rate_per_unit': ratePerUnit,
        'electricity_charge': electricityCharge,
        'previous_balance': previousBalance,
        'total_due': totalDue,
        'amount_paid': amountPaid,
        'status': status,
        'meter_note': meterNote,
        'sent_at': sentAt,
        'gas_prev': gasPrev,
        'gas_curr': gasCurr,
        'gas_units': gasUnits,
        'gas_charge': gasCharge,
        'water_prev': waterPrev,
        'water_curr': waterCurr,
        'water_units': waterUnits,
        'water_charge': waterCharge,
        'parking': parking,
        'maintenance': maintenance,
        'extra_total': extraTotal,
        'extra_note': extraNote,
      };

  factory Bill.fromMap(Map<String, dynamic> m) => Bill(
        id: m['id'] as int?,
        billNumber: (m['bill_number'] ?? '') as String,
        roomId: m['room_id'] as int,
        roomNumber: (m['room_number'] ?? '') as String,
        tenantName: (m['tenant_name'] ?? '') as String,
        tenantPhone: (m['tenant_phone'] ?? '') as String,
        monthKey: (m['month_key'] ?? '') as String,
        billDate: (m['bill_date'] ?? '') as String,
        basicRent: (m['basic_rent'] as num?)?.toDouble() ?? 0,
        previousReading: (m['previous_reading'] as num?)?.toDouble() ?? 0,
        currentReading: (m['current_reading'] as num?)?.toDouble() ?? 0,
        units: (m['units'] as num?)?.toDouble() ?? 0,
        ratePerUnit: (m['rate_per_unit'] as num?)?.toDouble() ?? 0,
        electricityCharge: (m['electricity_charge'] as num?)?.toDouble() ?? 0,
        previousBalance: (m['previous_balance'] as num?)?.toDouble() ?? 0,
        totalDue: (m['total_due'] as num?)?.toDouble() ?? 0,
        amountPaid: (m['amount_paid'] as num?)?.toDouble() ?? 0,
        status: (m['status'] ?? BillStatus.pending) as String,
        meterNote: (m['meter_note'] ?? '') as String,
        sentAt: (m['sent_at'] ?? '') as String,
        gasPrev: (m['gas_prev'] as num?)?.toDouble() ?? 0,
        gasCurr: (m['gas_curr'] as num?)?.toDouble() ?? 0,
        gasUnits: (m['gas_units'] as num?)?.toDouble() ?? 0,
        gasCharge: (m['gas_charge'] as num?)?.toDouble() ?? 0,
        waterPrev: (m['water_prev'] as num?)?.toDouble() ?? 0,
        waterCurr: (m['water_curr'] as num?)?.toDouble() ?? 0,
        waterUnits: (m['water_units'] as num?)?.toDouble() ?? 0,
        waterCharge: (m['water_charge'] as num?)?.toDouble() ?? 0,
        parking: (m['parking'] as num?)?.toDouble() ?? 0,
        maintenance: (m['maintenance'] as num?)?.toDouble() ?? 0,
        extraTotal: (m['extra_total'] as num?)?.toDouble() ?? 0,
        extraNote: (m['extra_note'] ?? '') as String,
      );
}

class Payment {
  final int? id;
  final int billId;
  final int roomId;
  final double amount;
  final String mode; // Cash / UPI / Bank
  final String paymentDate; // ISO date string
  final String remarks;

  const Payment({
    this.id,
    required this.billId,
    required this.roomId,
    required this.amount,
    required this.mode,
    required this.paymentDate,
    this.remarks = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'bill_id': billId,
        'room_id': roomId,
        'amount': amount,
        'mode': mode,
        'payment_date': paymentDate,
        'remarks': remarks,
      };

  factory Payment.fromMap(Map<String, dynamic> m) => Payment(
        id: m['id'] as int?,
        billId: m['bill_id'] as int,
        roomId: m['room_id'] as int,
        amount: (m['amount'] as num?)?.toDouble() ?? 0,
        mode: (m['mode'] ?? 'Cash') as String,
        paymentDate: (m['payment_date'] ?? '') as String,
        remarks: (m['remarks'] ?? '') as String,
      );
}

class TenantHistory {
  final int? id;
  final int roomId;
  final String tenantName;
  final String tenantPhone;
  final String startDate;
  final String endDate; // empty while tenant is current

  const TenantHistory({
    this.id,
    required this.roomId,
    required this.tenantName,
    this.tenantPhone = '',
    required this.startDate,
    this.endDate = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'room_id': roomId,
        'tenant_name': tenantName,
        'tenant_phone': tenantPhone,
        'start_date': startDate,
        'end_date': endDate,
      };

  factory TenantHistory.fromMap(Map<String, dynamic> m) => TenantHistory(
        id: m['id'] as int?,
        roomId: m['room_id'] as int,
        tenantName: (m['tenant_name'] ?? '') as String,
        tenantPhone: (m['tenant_phone'] ?? '') as String,
        startDate: (m['start_date'] ?? '') as String,
        endDate: (m['end_date'] ?? '') as String,
      );
}

/// A one-off charge (damage, repair, etc.) added to a room during a month,
/// pulled into that room's next generated bill.
class ExtraCharge {
  final int? id;
  final int roomId;
  final double amount;
  final String description;
  final String createdDate; // ISO
  final String monthKey; // yyyy-MM it was recorded for
  final bool billed;
  final int? billId;

  const ExtraCharge({
    this.id,
    required this.roomId,
    required this.amount,
    this.description = '',
    required this.createdDate,
    required this.monthKey,
    this.billed = false,
    this.billId,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'room_id': roomId,
        'amount': amount,
        'description': description,
        'created_date': createdDate,
        'month_key': monthKey,
        'billed': billed ? 1 : 0,
        'bill_id': billId,
      };

  factory ExtraCharge.fromMap(Map<String, dynamic> m) => ExtraCharge(
        id: m['id'] as int?,
        roomId: m['room_id'] as int,
        amount: (m['amount'] as num?)?.toDouble() ?? 0,
        description: (m['description'] ?? '') as String,
        createdDate: (m['created_date'] ?? '') as String,
        monthKey: (m['month_key'] ?? '') as String,
        billed: ((m['billed'] as int?) ?? 0) == 1,
        billId: m['bill_id'] as int?,
      );
}
