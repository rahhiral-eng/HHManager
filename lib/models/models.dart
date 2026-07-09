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
  final int propertyId;
  final String vacantSince; // ISO date the room became vacant, '' if occupied
  final double carryUnitsElec; // units carried from a replaced/reset meter
  final double carryUnitsGas;
  final double carryUnitsWater;
  final bool tenantPaysUtilities; // tenant pays elec/gas/water directly
  final String emergencyContact; // optional
  final String bloodGroup; // optional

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
    this.propertyId = 0,
    this.vacantSince = '',
    this.carryUnitsElec = 0,
    this.carryUnitsGas = 0,
    this.carryUnitsWater = 0,
    this.tenantPaysUtilities = false,
    this.emergencyContact = '',
    this.bloodGroup = '',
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
    int? propertyId,
    String? vacantSince,
    double? carryUnitsElec,
    double? carryUnitsGas,
    double? carryUnitsWater,
    bool? tenantPaysUtilities,
    String? emergencyContact,
    String? bloodGroup,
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
      propertyId: propertyId ?? this.propertyId,
      vacantSince: vacantSince ?? this.vacantSince,
      carryUnitsElec: carryUnitsElec ?? this.carryUnitsElec,
      carryUnitsGas: carryUnitsGas ?? this.carryUnitsGas,
      carryUnitsWater: carryUnitsWater ?? this.carryUnitsWater,
      tenantPaysUtilities: tenantPaysUtilities ?? this.tenantPaysUtilities,
      emergencyContact: emergencyContact ?? this.emergencyContact,
      bloodGroup: bloodGroup ?? this.bloodGroup,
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
        'property_id': propertyId,
        'vacant_since': vacantSince,
        'carry_units_elec': carryUnitsElec,
        'carry_units_gas': carryUnitsGas,
        'carry_units_water': carryUnitsWater,
        'tenant_pays_utilities': tenantPaysUtilities ? 1 : 0,
        'emergency_contact': emergencyContact,
        'blood_group': bloodGroup,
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
        propertyId: (m['property_id'] as int?) ?? 0,
        vacantSince: (m['vacant_since'] ?? '') as String,
        carryUnitsElec: (m['carry_units_elec'] as num?)?.toDouble() ?? 0,
        carryUnitsGas: (m['carry_units_gas'] as num?)?.toDouble() ?? 0,
        carryUnitsWater: (m['carry_units_water'] as num?)?.toDouble() ?? 0,
        tenantPaysUtilities: ((m['tenant_pays_utilities'] as int?) ?? 0) == 1,
        emergencyContact: (m['emergency_contact'] ?? '') as String,
        bloodGroup: (m['blood_group'] ?? '') as String,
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
  final int propertyId;
  // Branding snapshot (per-property, captured at generation).
  final String bizName;
  final String bizTagline;
  final String bizAddress;
  final String bizUpi;
  final String bizLogo;
  final String bizQr;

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
    this.propertyId = 0,
    this.bizName = '',
    this.bizTagline = '',
    this.bizAddress = '',
    this.bizUpi = '',
    this.bizLogo = '',
    this.bizQr = '',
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
        'property_id': propertyId,
        'biz_name': bizName,
        'biz_tagline': bizTagline,
        'biz_address': bizAddress,
        'biz_upi': bizUpi,
        'biz_logo': bizLogo,
        'biz_qr': bizQr,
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
        propertyId: (m['property_id'] as int?) ?? 0,
        bizName: (m['biz_name'] ?? '') as String,
        bizTagline: (m['biz_tagline'] ?? '') as String,
        bizAddress: (m['biz_address'] ?? '') as String,
        bizUpi: (m['biz_upi'] ?? '') as String,
        bizLogo: (m['biz_logo'] ?? '') as String,
        bizQr: (m['biz_qr'] ?? '') as String,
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

/// A rental property (building). Rooms and bills belong to a property.
/// Holds per-property branding; owner and PAN remain global (in settings).
class Property {
  final int? id;
  final String name;
  final String tagline;
  final String address;
  final String upiId;
  final String logoPath;
  final String qrPath;
  final String logoData; // base64 of logo image (survives DB backup)
  final String qrData;   // base64 of QR image (survives DB backup)
  final String prefix; // bill-number prefix, e.g. HH / DH
  final String createdAt;

  const Property({
    this.id,
    required this.name,
    this.tagline = '',
    this.address = '',
    this.upiId = '',
    this.logoPath = '',
    this.qrPath = '',
    this.logoData = '',
    this.qrData = '',
    this.prefix = 'HH',
    this.createdAt = '',
  });

  Property copyWith({
    int? id,
    String? name,
    String? tagline,
    String? address,
    String? upiId,
    String? logoPath,
    String? qrPath,
    String? logoData,
    String? qrData,
    String? prefix,
    String? createdAt,
  }) {
    return Property(
      id: id ?? this.id,
      name: name ?? this.name,
      tagline: tagline ?? this.tagline,
      address: address ?? this.address,
      upiId: upiId ?? this.upiId,
      logoPath: logoPath ?? this.logoPath,
      qrPath: qrPath ?? this.qrPath,
      logoData: logoData ?? this.logoData,
      qrData: qrData ?? this.qrData,
      prefix: prefix ?? this.prefix,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'tagline': tagline,
        'address': address,
        'upi_id': upiId,
        'logo_path': logoPath,
        'qr_path': qrPath,
        'logo_data': logoData,
        'qr_data': qrData,
        'prefix': prefix,
        'created_at': createdAt,
      };

  factory Property.fromMap(Map<String, dynamic> m) => Property(
        id: m['id'] as int?,
        name: (m['name'] ?? '') as String,
        tagline: (m['tagline'] ?? '') as String,
        address: (m['address'] ?? '') as String,
        upiId: (m['upi_id'] ?? '') as String,
        logoPath: (m['logo_path'] ?? '') as String,
        qrPath: (m['qr_path'] ?? '') as String,
        logoData: (m['logo_data'] ?? '') as String,
        qrData: (m['qr_data'] ?? '') as String,
        prefix: (m['prefix'] ?? 'HH') as String,
        createdAt: (m['created_at'] ?? '') as String,
      );
}

/// A property expense for a given month (repairs, salaries, supplies, etc.).
class Expense {
  final int? id;
  final int propertyId;
  final int roomId; // 0 = whole property; else a specific unit
  final String title;
  final double amount;
  final String category;
  final String monthKey; // yyyy-MM
  final String date; // ISO
  final String notes;

  const Expense({
    this.id,
    required this.propertyId,
    this.roomId = 0,
    required this.title,
    required this.amount,
    this.category = 'General',
    required this.monthKey,
    required this.date,
    this.notes = '',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'property_id': propertyId,
        'room_id': roomId,
        'title': title,
        'amount': amount,
        'category': category,
        'month_key': monthKey,
        'date': date,
        'notes': notes,
      };

  factory Expense.fromMap(Map<String, dynamic> m) => Expense(
        id: m['id'] as int?,
        propertyId: (m['property_id'] as int?) ?? 0,
        roomId: (m['room_id'] as int?) ?? 0,
        title: (m['title'] ?? '') as String,
        amount: (m['amount'] as num?)?.toDouble() ?? 0,
        category: (m['category'] ?? 'General') as String,
        monthKey: (m['month_key'] ?? '') as String,
        date: (m['date'] ?? '') as String,
        notes: (m['notes'] ?? '') as String,
      );
}

/// A rental agreement for a room/tenant, with dates, deposit, verification,
/// document paths, and notes.
class Agreement {
  final int? id;
  final int propertyId;
  final int roomId;
  final String tenantName;
  final String startDate; // ISO
  final String endDate; // ISO
  final double deposit;
  final bool policeVerified;
  final String documentPaths; // ';;'-separated file paths
  final String notes;

  const Agreement({
    this.id,
    required this.propertyId,
    required this.roomId,
    required this.tenantName,
    this.startDate = '',
    this.endDate = '',
    this.deposit = 0,
    this.policeVerified = false,
    this.documentPaths = '',
    this.notes = '',
  });

  List<String> get documents =>
      documentPaths.isEmpty ? const [] : documentPaths.split(';;');

  /// Days until the agreement expires (negative if already expired), or null
  /// if no end date is set.
  int? get daysToExpiry {
    if (endDate.isEmpty) return null;
    final end = DateTime.tryParse(endDate);
    if (end == null) return null;
    final today = DateTime.now();
    return DateTime(end.year, end.month, end.day)
        .difference(DateTime(today.year, today.month, today.day))
        .inDays;
  }

  Agreement copyWith({
    int? id,
    int? propertyId,
    int? roomId,
    String? tenantName,
    String? startDate,
    String? endDate,
    double? deposit,
    bool? policeVerified,
    String? documentPaths,
    String? notes,
  }) {
    return Agreement(
      id: id ?? this.id,
      propertyId: propertyId ?? this.propertyId,
      roomId: roomId ?? this.roomId,
      tenantName: tenantName ?? this.tenantName,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      deposit: deposit ?? this.deposit,
      policeVerified: policeVerified ?? this.policeVerified,
      documentPaths: documentPaths ?? this.documentPaths,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'property_id': propertyId,
        'room_id': roomId,
        'tenant_name': tenantName,
        'start_date': startDate,
        'end_date': endDate,
        'deposit': deposit,
        'police_verified': policeVerified ? 1 : 0,
        'document_paths': documentPaths,
        'notes': notes,
      };

  factory Agreement.fromMap(Map<String, dynamic> m) => Agreement(
        id: m['id'] as int?,
        propertyId: (m['property_id'] as int?) ?? 0,
        roomId: (m['room_id'] as int?) ?? 0,
        tenantName: (m['tenant_name'] ?? '') as String,
        startDate: (m['start_date'] ?? '') as String,
        endDate: (m['end_date'] ?? '') as String,
        deposit: (m['deposit'] as num?)?.toDouble() ?? 0,
        policeVerified: ((m['police_verified'] as int?) ?? 0) == 1,
        documentPaths: (m['document_paths'] ?? '') as String,
        notes: (m['notes'] ?? '') as String,
      );
}
