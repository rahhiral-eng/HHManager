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
  final double lastReading; // latest meter reading on record
  final String status;
  final String notes;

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
  });

  bool get isOccupied => status == RoomStatus.occupied;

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
  });

  bool get isSent => sentAt.isNotEmpty;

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
