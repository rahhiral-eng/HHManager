import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/models.dart';

class DBHelper {
  DBHelper._();
  static final DBHelper instance = DBHelper._();

  static Database? _db;

  Future<Database> get db async {
    _db ??= await _init();
    return _db!;
  }

  /// Closes the database (used before restoring a backup file).
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  Future<Database> _init() async {
    final dbPath = join(await getDatabasesPath(), 'rentavya.db');
    return openDatabase(dbPath,
        version: 11, onCreate: _onCreate, onUpgrade: _onUpgrade);
  }

  Future<void> _onUpgrade(Database db, int oldV, int newV) async {
    if (oldV < 2) {
      await db.execute(
          "ALTER TABLE bills ADD COLUMN sent_at TEXT NOT NULL DEFAULT ''");
    }
    if (oldV < 3) {
      // Settings (branding, QR, UPI, theme) as key/value.
      await db.execute('''
        CREATE TABLE IF NOT EXISTS settings (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL DEFAULT ''
        )
      ''');
      // Extra/one-off charges (damage, repair, etc.), month-tagged.
      await db.execute('''
        CREATE TABLE IF NOT EXISTS extra_charges (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          room_id INTEGER NOT NULL,
          amount REAL NOT NULL,
          description TEXT NOT NULL DEFAULT '',
          created_date TEXT NOT NULL,
          month_key TEXT NOT NULL,
          billed INTEGER NOT NULL DEFAULT 0,
          bill_id INTEGER
        )
      ''');
      // Metered gas & water + fixed parking/maintenance per room.
      for (final col in [
        'gas_rate REAL NOT NULL DEFAULT 0',
        'gas_reading REAL NOT NULL DEFAULT 0',
        'water_rate REAL NOT NULL DEFAULT 0',
        'water_reading REAL NOT NULL DEFAULT 0',
        'parking REAL NOT NULL DEFAULT 0',
        'maintenance REAL NOT NULL DEFAULT 0',
      ]) {
        await db.execute('ALTER TABLE rooms ADD COLUMN $col');
      }
      // Bill snapshots for the new charge types.
      for (final col in [
        'gas_prev REAL NOT NULL DEFAULT 0',
        'gas_curr REAL NOT NULL DEFAULT 0',
        'gas_units REAL NOT NULL DEFAULT 0',
        'gas_charge REAL NOT NULL DEFAULT 0',
        'water_prev REAL NOT NULL DEFAULT 0',
        'water_curr REAL NOT NULL DEFAULT 0',
        'water_units REAL NOT NULL DEFAULT 0',
        'water_charge REAL NOT NULL DEFAULT 0',
        'parking REAL NOT NULL DEFAULT 0',
        'maintenance REAL NOT NULL DEFAULT 0',
        'extra_total REAL NOT NULL DEFAULT 0',
        'extra_note TEXT NOT NULL DEFAULT \'\'',
      ]) {
        await db.execute('ALTER TABLE bills ADD COLUMN $col');
      }
    }
    if (oldV < 4) {
      await _migrateToProperties(db);
    }
    if (oldV < 5) {
      await _createExpensesTable(db);
    }
    if (oldV < 6) {
      await db.execute(
          "ALTER TABLE rooms ADD COLUMN vacant_since TEXT NOT NULL DEFAULT ''");
      await _createAgreementsTable(db);
    }
    if (oldV < 7) {
      for (final c in [
        'carry_units_elec REAL NOT NULL DEFAULT 0',
        'carry_units_gas REAL NOT NULL DEFAULT 0',
        'carry_units_water REAL NOT NULL DEFAULT 0',
        'tenant_pays_utilities INTEGER NOT NULL DEFAULT 0',
      ]) {
        await db.execute('ALTER TABLE rooms ADD COLUMN $c');
      }
    }
    if (oldV < 8) {
      for (final c in [
        "emergency_contact TEXT NOT NULL DEFAULT ''",
        "blood_group TEXT NOT NULL DEFAULT ''",
      ]) {
        await db.execute('ALTER TABLE rooms ADD COLUMN $c');
      }
    }
    if (oldV < 9) {
      for (final c in [
        "logo_data TEXT NOT NULL DEFAULT ''",
        "qr_data TEXT NOT NULL DEFAULT ''",
      ]) {
        await db.execute('ALTER TABLE properties ADD COLUMN $c');
      }
    }
    if (oldV < 10) {
      // The expenses table may not exist yet on very old installs; guard it.
      await _createExpensesTable(db);
      final cols = await db.rawQuery('PRAGMA table_info(expenses)');
      final hasRoom = cols.any((c) => c['name'] == 'room_id');
      if (!hasRoom) {
        await db.execute(
            'ALTER TABLE expenses ADD COLUMN room_id INTEGER NOT NULL DEFAULT 0');
      }
    }
    if (oldV < 11) {
      await _createLocksTable(db);
    }
  }

  Future<void> _createLocksTable(Database db) async {
    // A period lock: scope 'month' (period_key = yyyy-MM) or 'year'
    // (period_key = yyyy). Once locked, edits within that period are blocked.
    await db.execute('''
      CREATE TABLE IF NOT EXISTS period_locks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        property_id INTEGER NOT NULL DEFAULT 0,
        scope TEXT NOT NULL DEFAULT 'month',
        period_key TEXT NOT NULL DEFAULT '',
        locked_at TEXT NOT NULL DEFAULT ''
      )
    ''');
  }

  Future<void> _createAgreementsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS agreements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        property_id INTEGER NOT NULL DEFAULT 0,
        room_id INTEGER NOT NULL DEFAULT 0,
        tenant_name TEXT NOT NULL DEFAULT '',
        start_date TEXT NOT NULL DEFAULT '',
        end_date TEXT NOT NULL DEFAULT '',
        deposit REAL NOT NULL DEFAULT 0,
        police_verified INTEGER NOT NULL DEFAULT 0,
        document_paths TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');
  }

  Future<void> _createExpensesTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        property_id INTEGER NOT NULL DEFAULT 0,
        room_id INTEGER NOT NULL DEFAULT 0,
        title TEXT NOT NULL DEFAULT '',
        amount REAL NOT NULL DEFAULT 0,
        category TEXT NOT NULL DEFAULT 'General',
        month_key TEXT NOT NULL DEFAULT '',
        date TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT ''
      )
    ''');
  }

  /// v3 -> v4: introduce multiple properties. Creates the properties table,
  /// seeds ONE property from the existing global branding, and assigns all
  /// existing rooms/bills to it. Adds per-bill branding snapshot columns.
  Future<void> _migrateToProperties(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS properties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL DEFAULT '',
        tagline TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        upi_id TEXT NOT NULL DEFAULT '',
        logo_path TEXT NOT NULL DEFAULT '',
        qr_path TEXT NOT NULL DEFAULT '',
        prefix TEXT NOT NULL DEFAULT 'HH',
        created_at TEXT NOT NULL DEFAULT ''
      )
    ''');

    // Read existing global branding from settings to seed the first property.
    final sRows = await db.query('settings');
    final s = {for (final r in sRows) r['key'] as String: r['value'] as String};
    final name = s['business_name'] ?? 'My Property';
    final prefix = _derivePrefix(name);

    final propId = await db.insert('properties', {
      'name': name,
      'tagline': s['tagline'] ?? '',
      'address': s['address'] ?? '',
      'upi_id': s['upi_id'] ?? '',
      'logo_path': s['logo_path'] ?? '',
      'qr_path': s['qr_path'] ?? '',
      'prefix': prefix,
      'created_at': DateTime.now().toIso8601String(),
    });

    // property_id on rooms and bills.
    await db.execute(
        'ALTER TABLE rooms ADD COLUMN property_id INTEGER NOT NULL DEFAULT 0');
    await db.execute(
        'ALTER TABLE bills ADD COLUMN property_id INTEGER NOT NULL DEFAULT 0');
    await db.update('rooms', {'property_id': propId});
    await db.update('bills', {'property_id': propId});

    // Per-bill branding snapshot so historical bills stay correct.
    for (final col in [
      'biz_name TEXT NOT NULL DEFAULT \'\'',
      'biz_tagline TEXT NOT NULL DEFAULT \'\'',
      'biz_address TEXT NOT NULL DEFAULT \'\'',
      'biz_upi TEXT NOT NULL DEFAULT \'\'',
      'biz_logo TEXT NOT NULL DEFAULT \'\'',
      'biz_qr TEXT NOT NULL DEFAULT \'\'',
    ]) {
      await db.execute('ALTER TABLE bills ADD COLUMN $col');
    }
    // Backfill existing bills with the seed property's branding.
    await db.update('bills', {
      'biz_name': name,
      'biz_tagline': s['tagline'] ?? '',
      'biz_address': s['address'] ?? '',
      'biz_upi': s['upi_id'] ?? '',
      'biz_logo': s['logo_path'] ?? '',
      'biz_qr': s['qr_path'] ?? '',
    });

    // Remember the active property.
    await db.insert('settings', {'key': 'active_property_id', 'value': '$propId'},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static String _derivePrefix(String name) {
    final words = name
        .replaceAll(RegExp(r"[^A-Za-z ]"), '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return 'HH';
    if (words.length == 1) {
      return words.first.substring(0, words.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return (words[0][0] + words[1][0]).toUpperCase();
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE rooms (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        room_number TEXT NOT NULL,
        tenant_name TEXT NOT NULL DEFAULT '',
        tenant_phone TEXT NOT NULL DEFAULT '',
        basic_rent REAL NOT NULL DEFAULT 0,
        rate_per_unit REAL NOT NULL DEFAULT 0,
        security_deposit REAL NOT NULL DEFAULT 0,
        balance REAL NOT NULL DEFAULT 0,
        last_reading REAL NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'vacant',
        notes TEXT NOT NULL DEFAULT '',
        gas_rate REAL NOT NULL DEFAULT 0,
        gas_reading REAL NOT NULL DEFAULT 0,
        water_rate REAL NOT NULL DEFAULT 0,
        water_reading REAL NOT NULL DEFAULT 0,
        parking REAL NOT NULL DEFAULT 0,
        maintenance REAL NOT NULL DEFAULT 0,
        property_id INTEGER NOT NULL DEFAULT 0,
        vacant_since TEXT NOT NULL DEFAULT '',
        carry_units_elec REAL NOT NULL DEFAULT 0,
        carry_units_gas REAL NOT NULL DEFAULT 0,
        carry_units_water REAL NOT NULL DEFAULT 0,
        tenant_pays_utilities INTEGER NOT NULL DEFAULT 0,
        emergency_contact TEXT NOT NULL DEFAULT '',
        blood_group TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute('''
      CREATE TABLE bills (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bill_number TEXT NOT NULL,
        room_id INTEGER NOT NULL,
        room_number TEXT NOT NULL,
        tenant_name TEXT NOT NULL,
        tenant_phone TEXT NOT NULL DEFAULT '',
        month_key TEXT NOT NULL,
        bill_date TEXT NOT NULL,
        basic_rent REAL NOT NULL,
        previous_reading REAL NOT NULL,
        current_reading REAL NOT NULL,
        units REAL NOT NULL,
        rate_per_unit REAL NOT NULL,
        electricity_charge REAL NOT NULL,
        previous_balance REAL NOT NULL,
        total_due REAL NOT NULL,
        amount_paid REAL NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'pending',
        meter_note TEXT NOT NULL DEFAULT '',
        sent_at TEXT NOT NULL DEFAULT '',
        gas_prev REAL NOT NULL DEFAULT 0,
        gas_curr REAL NOT NULL DEFAULT 0,
        gas_units REAL NOT NULL DEFAULT 0,
        gas_charge REAL NOT NULL DEFAULT 0,
        water_prev REAL NOT NULL DEFAULT 0,
        water_curr REAL NOT NULL DEFAULT 0,
        water_units REAL NOT NULL DEFAULT 0,
        water_charge REAL NOT NULL DEFAULT 0,
        parking REAL NOT NULL DEFAULT 0,
        maintenance REAL NOT NULL DEFAULT 0,
        extra_total REAL NOT NULL DEFAULT 0,
        extra_note TEXT NOT NULL DEFAULT '',
        property_id INTEGER NOT NULL DEFAULT 0,
        biz_name TEXT NOT NULL DEFAULT '',
        biz_tagline TEXT NOT NULL DEFAULT '',
        biz_address TEXT NOT NULL DEFAULT '',
        biz_upi TEXT NOT NULL DEFAULT '',
        biz_logo TEXT NOT NULL DEFAULT '',
        biz_qr TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bill_id INTEGER NOT NULL,
        room_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        mode TEXT NOT NULL DEFAULT 'Cash',
        payment_date TEXT NOT NULL,
        remarks TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute('''
      CREATE TABLE tenant_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        room_id INTEGER NOT NULL,
        tenant_name TEXT NOT NULL,
        tenant_phone TEXT NOT NULL DEFAULT '',
        start_date TEXT NOT NULL,
        end_date TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute('''
      CREATE TABLE extra_charges (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        room_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        created_date TEXT NOT NULL,
        month_key TEXT NOT NULL,
        billed INTEGER NOT NULL DEFAULT 0,
        bill_id INTEGER
      )
    ''');
    await db.execute('''
      CREATE TABLE properties (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL DEFAULT '',
        tagline TEXT NOT NULL DEFAULT '',
        address TEXT NOT NULL DEFAULT '',
        upi_id TEXT NOT NULL DEFAULT '',
        logo_path TEXT NOT NULL DEFAULT '',
        qr_path TEXT NOT NULL DEFAULT '',
        logo_data TEXT NOT NULL DEFAULT '',
        qr_data TEXT NOT NULL DEFAULT '',
        prefix TEXT NOT NULL DEFAULT 'HH',
        created_at TEXT NOT NULL DEFAULT ''
      )
    ''');
    // Fresh install starts with NO properties. The user adds their first
    // property from the dashboard. active_property_id stays 0 until then.
    await db.insert('settings',
        {'key': 'active_property_id', 'value': '0'});
    await _createExpensesTable(db);
    await _createAgreementsTable(db);
    await _createLocksTable(db);
  }

  // ------------------------------------------------------------ Properties

  Future<List<Property>> getProperties() async {
    final d = await db;
    final rows = await d.query('properties', orderBy: 'id');
    return rows.map(Property.fromMap).toList();
  }

  Future<Property?> getProperty(int id) async {
    final d = await db;
    final rows =
        await d.query('properties', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Property.fromMap(rows.first);
  }

  Future<int> insertProperty(Property p) async {
    final d = await db;
    return d.insert(
        'properties',
        p.toMap()
          ..remove('id')
          ..['created_at'] = DateTime.now().toIso8601String());
  }

  Future<void> updateProperty(Property p) async {
    final d = await db;
    await d.update('properties', p.toMap(),
        where: 'id = ?', whereArgs: [p.id]);
  }

  /// Deletes a property and everything under it (rooms, bills, payments,
  /// extra charges, tenant history). Blocked if it's the last property.
  Future<bool> deleteProperty(int id) async {
    final d = await db;
    final props = await d.query('properties');
    if (props.length <= 1) return false; // must keep at least one
    await d.transaction((txn) async {
      final rooms =
          await txn.query('rooms', where: 'property_id = ?', whereArgs: [id]);
      for (final r in rooms) {
        final rid = r['id'] as int;
        await txn
            .delete('payments', where: 'room_id = ?', whereArgs: [rid]);
        await txn
            .delete('extra_charges', where: 'room_id = ?', whereArgs: [rid]);
        await txn.delete('tenant_history',
            where: 'room_id = ?', whereArgs: [rid]);
      }
      await txn.delete('bills', where: 'property_id = ?', whereArgs: [id]);
      await txn.delete('rooms', where: 'property_id = ?', whereArgs: [id]);
      await txn.delete('properties', where: 'id = ?', whereArgs: [id]);
    });
    return true;
  }

  Future<int> activePropertyId() async {
    final v = await getSetting('active_property_id');
    final id = int.tryParse(v ?? '');
    if (id != null) return id;
    // Fallback: first property.
    final props = await getProperties();
    return props.isNotEmpty ? props.first.id! : 0;
  }

  Future<void> setActiveProperty(int id) async {
    await setSetting('active_property_id', '$id');
  }

  // ---------------------------------------------------------------- Rooms

  Future<List<Room>> getRooms({int? propertyId}) async {
    final d = await db;
    final rows = propertyId == null
        ? await d.query('rooms')
        : await d.query('rooms',
            where: 'property_id = ?', whereArgs: [propertyId]);
    final rooms = rows.map(Room.fromMap).toList();
    rooms.sort((a, b) => compareRoomNumbers(a.roomNumber, b.roomNumber));
    return rooms;
  }

  /// Natural comparison so "2" comes before "10" and "A2" before "A10".
  /// Falls back to case-insensitive text compare for non-numeric names.
  static int compareRoomNumbers(String a, String b) {
    final na = int.tryParse(a.trim());
    final nb = int.tryParse(b.trim());
    if (na != null && nb != null) return na.compareTo(nb);
    if (na != null) return -1; // pure numbers sort before names
    if (nb != null) return 1;
    return a.toLowerCase().compareTo(b.toLowerCase());
  }

  Future<Room?> getRoom(int id) async {
    final d = await db;
    final rows = await d.query('rooms', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Room.fromMap(rows.first);
  }

  /// True if another room in the SAME property already uses this room number
  /// (case-insensitive). Different properties may reuse the same number.
  Future<bool> roomNumberExists(String roomNumber,
      {int? excludeId, required int propertyId}) async {
    final d = await db;
    final where = StringBuffer('LOWER(TRIM(room_number)) = ? AND property_id = ?');
    final args = <Object?>[roomNumber.trim().toLowerCase(), propertyId];
    if (excludeId != null) {
      where.write(' AND id != ?');
      args.add(excludeId);
    }
    final rows =
        await d.query('rooms', where: where.toString(), whereArgs: args);
    return rows.isNotEmpty;
  }

  Future<int> insertRoom(Room room) async {
    final d = await db;
    final map = room.toMap()..remove('id');
    // Assign to the active property if not explicitly set.
    if ((map['property_id'] as int? ?? 0) == 0) {
      map['property_id'] = await activePropertyId();
    }
    // Vacancy tracking: a room created vacant is vacant from now.
    if (!room.isOccupied && room.vacantSince.isEmpty) {
      map['vacant_since'] = DateTime.now().toIso8601String();
    }
    if (room.isOccupied) map['vacant_since'] = '';
    final id = await d.insert('rooms', map);
    if (room.isOccupied && room.tenantName.trim().isNotEmpty) {
      await d.insert('tenant_history', {
        'room_id': id,
        'tenant_name': room.tenantName,
        'tenant_phone': room.tenantPhone,
        'start_date': DateTime.now().toIso8601String(),
        'end_date': '',
      });
    }
    return id;
  }

  Future<void> updateRoom(Room room) async {
    final d = await db;
    final map = room.toMap()..remove('id');
    // Keep vacant_since consistent with status: stamp when it becomes vacant
    // (and isn't already stamped), clear when occupied.
    if (room.isOccupied) {
      map['vacant_since'] = '';
    } else if (room.vacantSince.isEmpty) {
      map['vacant_since'] = DateTime.now().toIso8601String();
    }
    await d.update('rooms', map, where: 'id = ?', whereArgs: [room.id]);
  }

  Future<void> deleteRoom(int id) async {
    final d = await db;
    await d.delete('rooms', where: 'id = ?', whereArgs: [id]);
    await d.delete('bills', where: 'room_id = ?', whereArgs: [id]);
    await d.delete('payments', where: 'room_id = ?', whereArgs: [id]);
    await d.delete('tenant_history', where: 'room_id = ?', whereArgs: [id]);
  }

  /// Move the current tenant (if any) to history, then set the new tenant.
  /// Pass an empty [newName] to mark the room vacant.
  /// Records a meter replacement/reset on a room (done from the room, outside
  /// billing). [meter] is 'electricity' | 'gas' | 'water'. [oldFinal] is the
  /// old meter's final reading; [newStart] is the new meter's starting value.
  /// The consumption still owed on the old meter (oldFinal - current baseline)
  /// is carried forward so the next bill includes it, and the room's baseline
  /// reading is moved to [newStart]. Returns the updated room.
  Future<Room> applyMeterChange({
    required Room room,
    required String meter,
    required double oldFinal,
    required double newStart,
  }) async {
    Room updated;
    switch (meter) {
      case 'gas':
        final carry = (oldFinal - room.gasReading);
        updated = room.copyWith(
          gasReading: newStart,
          carryUnitsGas: room.carryUnitsGas + (carry < 0 ? 0 : carry),
        );
        break;
      case 'water':
        final carry = (oldFinal - room.waterReading);
        updated = room.copyWith(
          waterReading: newStart,
          carryUnitsWater: room.carryUnitsWater + (carry < 0 ? 0 : carry),
        );
        break;
      default:
        final carry = (oldFinal - room.lastReading);
        updated = room.copyWith(
          lastReading: newStart,
          carryUnitsElec: room.carryUnitsElec + (carry < 0 ? 0 : carry),
        );
    }
    await updateRoom(updated);
    return updated;
  }

  Future<void> changeTenant(Room room, String newName, String newPhone) async {
    final d = await db;
    final now = DateTime.now().toIso8601String();

    if (room.tenantName.trim().isNotEmpty) {
      // Close the open history record for the outgoing tenant.
      await d.update(
        'tenant_history',
        {'end_date': now},
        where: "room_id = ? AND end_date = ''",
        whereArgs: [room.id],
      );
    }

    final occupied = newName.trim().isNotEmpty;
    await updateRoom(room.copyWith(
      tenantName: newName.trim(),
      tenantPhone: newPhone.trim(),
      status: occupied ? RoomStatus.occupied : RoomStatus.vacant,
      balance: occupied ? room.balance : 0,
      // Vacancy tracking: stamp the date it became vacant; clear when filled.
      vacantSince: occupied ? '' : now,
    ));

    if (occupied) {
      await d.insert('tenant_history', {
        'room_id': room.id,
        'tenant_name': newName.trim(),
        'tenant_phone': newPhone.trim(),
        'start_date': now,
        'end_date': '',
      });
    }
  }

  Future<List<TenantHistory>> getTenantHistory(int roomId) async {
    final d = await db;
    final rows = await d.query('tenant_history',
        where: 'room_id = ?', whereArgs: [roomId], orderBy: 'start_date DESC');
    return rows.map(TenantHistory.fromMap).toList();
  }

  // ---------------------------------------------------------------- Bills

  Future<String> nextBillNumber(int propertyId) async {
    final d = await db;
    final year = DateTime.now().year;
    final prop = await getProperty(propertyId);
    final prefix = (prop?.prefix ?? 'HH').toUpperCase();
    // Per-property series: count only this property's bills for the year.
    final rows = await d.rawQuery(
      "SELECT COUNT(*) AS c FROM bills WHERE property_id = ? AND bill_number LIKE ?",
      [propertyId, '$prefix-$year-%'],
    );
    final count = (rows.first['c'] as int?) ?? 0;
    final serial = (count + 1).toString().padLeft(6, '0');
    return '$prefix-$year-$serial';
  }

  /// Generates and locks a bill, updates the room's running balance and
  /// last meter reading. Returns the saved bill.
  Future<Bill> generateBill({
    required Room room,
    required double currentReading,
    required double units,
    required String meterNote,
    double? gasCurrent,
    double? waterCurrent,
  }) async {
    final d = await db;
    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';

    // Effective electricity units include any carry from a meter replacement
    // recorded on the room outside of billing. If the tenant pays utilities
    // directly, the owner does not charge for electricity/gas/water at all.
    final elecUnits = room.tenantPaysUtilities ? 0.0 : units + room.carryUnitsElec;
    final electricity = elecUnits * room.ratePerUnit;

    // Gas (metered) - only if the room has a gas rate and a reading is given,
    // and the tenant does not pay utilities directly.
    double gasUnits = 0, gasCharge = 0, gasCurr = room.gasReading;
    if (!room.tenantPaysUtilities && room.hasGas && gasCurrent != null) {
      gasCurr = gasCurrent;
      gasUnits = (gasCurrent - room.gasReading) + room.carryUnitsGas;
      if (gasUnits < 0) gasUnits = 0;
      gasCharge = gasUnits * room.gasRate;
    }

    // Water (metered).
    double waterUnits = 0, waterCharge = 0, waterCurr = room.waterReading;
    if (!room.tenantPaysUtilities && room.hasWater && waterCurrent != null) {
      waterCurr = waterCurrent;
      waterUnits = (waterCurrent - room.waterReading) + room.carryUnitsWater;
      if (waterUnits < 0) waterUnits = 0;
      waterCharge = waterUnits * room.waterRate;
    }

    // Unbilled extra charges for this room.
    final extraRows = await d.query('extra_charges',
        where: 'room_id = ? AND billed = 0', whereArgs: [room.id]);
    final extras = extraRows.map(ExtraCharge.fromMap).toList();
    final extraTotal = extras.fold<double>(0, (s, e) => s + e.amount);
    // Store each extra as "description|amount", entries joined by ";;", so the
    // bill can itemize them later with descriptions.
    final extraNote = extras
        .map((e) =>
            '${e.description.replaceAll('|', '/').replaceAll(';;', ',')}|${e.amount}')
        .join(';;');

    final totalDue = room.basicRent +
        electricity +
        gasCharge +
        waterCharge +
        room.parking +
        room.maintenance +
        extraTotal +
        room.balance;

    // Property this room belongs to (for numbering + branding snapshot).
    final property = await getProperty(room.propertyId);
    final billNumber = await nextBillNumber(room.propertyId);

    final bill = Bill(
      billNumber: billNumber,
      roomId: room.id!,
      roomNumber: room.roomNumber,
      tenantName: room.tenantName,
      tenantPhone: room.tenantPhone,
      monthKey: monthKey,
      billDate: now.toIso8601String(),
      basicRent: room.basicRent,
      previousReading: room.lastReading,
      currentReading: currentReading,
      units: elecUnits,
      ratePerUnit: room.ratePerUnit,
      electricityCharge: electricity,
      previousBalance: room.balance,
      totalDue: totalDue,
      meterNote: meterNote,
      gasPrev: room.gasReading,
      gasCurr: gasCurr,
      gasUnits: gasUnits,
      gasCharge: gasCharge,
      waterPrev: room.waterReading,
      waterCurr: waterCurr,
      waterUnits: waterUnits,
      waterCharge: waterCharge,
      parking: room.parking,
      maintenance: room.maintenance,
      extraTotal: extraTotal,
      extraNote: extraNote,
      propertyId: room.propertyId,
      bizName: property?.name ?? '',
      bizTagline: property?.tagline ?? '',
      bizAddress: property?.address ?? '',
      bizUpi: property?.upiId ?? '',
      bizLogo: property?.logoPath ?? '',
      bizQr: property?.qrPath ?? '',
    );

    late Bill saved;
    await d.transaction((txn) async {
      final id = await txn.insert('bills', bill.toMap()..remove('id'));
      // Advance the room's readings and set new running balance.
      await txn.update(
        'rooms',
        {
          'balance': totalDue,
          'last_reading': currentReading,
          'gas_reading': gasCurr,
          'water_reading': waterCurr,
          // Carried units have now been billed - clear them.
          'carry_units_elec': 0,
          'carry_units_gas': 0,
          'carry_units_water': 0,
        },
        where: 'id = ?',
        whereArgs: [room.id],
      );
      // Mark the extra charges as billed against this bill.
      for (final e in extras) {
        await txn.update(
          'extra_charges',
          {'billed': 1, 'bill_id': id},
          where: 'id = ?',
          whereArgs: [e.id],
        );
      }
      saved = Bill.fromMap({...bill.toMap(), 'id': id});
    });
    return saved;
  }

  // -------------------------------------------------------- Extra charges

  Future<int> addExtraCharge(ExtraCharge charge) async {
    final d = await db;
    return d.insert('extra_charges', charge.toMap()..remove('id'));
  }

  Future<void> deleteExtraCharge(int id) async {
    final d = await db;
    await d.delete('extra_charges',
        where: 'id = ? AND billed = 0', whereArgs: [id]);
  }

  /// All extra charges for a room (newest first).
  Future<List<ExtraCharge>> getExtraCharges(int roomId) async {
    final d = await db;
    final rows = await d.query('extra_charges',
        where: 'room_id = ?', whereArgs: [roomId], orderBy: 'id DESC');
    return rows.map(ExtraCharge.fromMap).toList();
  }

  /// Unbilled extra charges for a room.
  Future<List<ExtraCharge>> getUnbilledExtraCharges(int roomId) async {
    final d = await db;
    final rows = await d.query('extra_charges',
        where: 'room_id = ? AND billed = 0', whereArgs: [roomId]);
    return rows.map(ExtraCharge.fromMap).toList();
  }

  // ------------------------------------------------------------- Settings

  Future<Map<String, String>> getSettings() async {
    final d = await db;
    final rows = await d.query('settings');
    return {for (final r in rows) r['key'] as String: r['value'] as String};
  }

  Future<String?> getSetting(String key) async {
    final d = await db;
    final rows =
        await d.query('settings', where: 'key = ?', whereArgs: [key]);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    final d = await db;
    await d.insert('settings', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Bill>> getBillsForRoom(int roomId) async {
    final d = await db;
    final rows = await d.query('bills',
        where: 'room_id = ?', whereArgs: [roomId], orderBy: 'id DESC');
    return rows.map(Bill.fromMap).toList();
  }

  Future<List<Bill>> getBillsForMonth(String monthKey,
      {int? propertyId}) async {
    final d = await db;
    final rows = propertyId == null
        ? await d.query('bills',
            where: 'month_key = ?',
            whereArgs: [monthKey],
            orderBy: 'room_number')
        : await d.query('bills',
            where: 'month_key = ? AND property_id = ?',
            whereArgs: [monthKey, propertyId],
            orderBy: 'room_number');
    return rows.map(Bill.fromMap).toList();
  }

  /// All bills from the last [months] months, newest first. Optionally scoped
  /// to a single property.
  Future<List<Bill>> getBillsLastMonths(int months, {int? propertyId}) async {
    final d = await db;
    final now = DateTime.now();
    final cutoff =
        '${DateTime(now.year, now.month - months + 1).year}-'
        '${DateTime(now.year, now.month - months + 1).month.toString().padLeft(2, '0')}';
    final rows = propertyId == null
        ? await d.query('bills',
            where: 'month_key >= ?',
            whereArgs: [cutoff],
            orderBy: 'month_key DESC, room_number ASC')
        : await d.query('bills',
            where: 'month_key >= ? AND property_id = ?',
            whereArgs: [cutoff, propertyId],
            orderBy: 'month_key DESC, room_number ASC');
    return rows.map(Bill.fromMap).toList();
  }

  Future<Bill?> getBill(int id) async {
    final d = await db;
    final rows = await d.query('bills', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Bill.fromMap(rows.first);
  }

  /// The bill for a specific room and month, or null if none generated yet.
  Future<Bill?> getBillForRoomMonth(int roomId, String monthKey) async {
    final d = await db;
    final rows = await d.query('bills',
        where: 'room_id = ? AND month_key = ?',
        whereArgs: [roomId, monthKey],
        limit: 1);
    if (rows.isEmpty) return null;
    return Bill.fromMap(rows.first);
  }

  /// Marks a bill as sent (records the timestamp) if not already set.
  Future<void> markBillSent(int billId) async {
    final d = await db;
    await d.update(
      'bills',
      {'sent_at': DateTime.now().toIso8601String()},
      where: "id = ? AND sent_at = ''",
      whereArgs: [billId],
    );
  }

  /// Edits a locked bill's current reading. Recalculates units, electricity,
  /// and total, and adjusts the room's running balance and last reading by
  /// the difference. Only allowed while nothing has been paid on the bill.
  Future<Bill> editBillReading({
    required Bill bill,
    required double newCurrentReading,
  }) async {
    // Kept for backward compatibility: delegates to the full editor,
    // changing only the electricity current reading.
    return updateBillFull(
      original: bill,
      basicRent: bill.basicRent,
      parking: bill.parking,
      maintenance: bill.maintenance,
      currentReading: newCurrentReading,
      ratePerUnit: bill.ratePerUnit,
      gasCurr: bill.gasCurr,
      gasRate: bill.gasCharge > 0 && bill.gasUnits > 0
          ? bill.gasCharge / bill.gasUnits
          : 0,
      waterCurr: bill.waterCurr,
      waterRate: bill.waterCharge > 0 && bill.waterUnits > 0
          ? bill.waterCharge / bill.waterUnits
          : 0,
      extraItems: bill.extraItems
          .map((e) => (label: e.label, amount: e.amount))
          .toList(),
      previousBalance: bill.previousBalance,
    );
  }

  /// Full edit of an existing (unpaid) bill. Recomputes every charge and the
  /// grand total consistently, and adjusts the room's running balance and
  /// meter readings by the difference. This is the single correct total
  /// formula, matching bill generation.
  Future<Bill> updateBillFull({
    required Bill original,
    required double basicRent,
    required double parking,
    required double maintenance,
    required double currentReading,
    required double ratePerUnit,
    required double gasCurr,
    required double gasRate,
    required double waterCurr,
    required double waterRate,
    required List<({String label, double amount})> extraItems,
    required double previousBalance,
  }) async {
    final d = await db;

    final units = currentReading - original.previousReading;
    final electricity = (units < 0 ? 0 : units) * ratePerUnit;

    final gasUnits = gasCurr - original.gasPrev;
    final gasCharge = (gasUnits < 0 ? 0 : gasUnits) * gasRate;

    final waterUnits = waterCurr - original.waterPrev;
    final waterCharge = (waterUnits < 0 ? 0 : waterUnits) * waterRate;

    final extraTotal = extraItems.fold<double>(0, (s, e) => s + e.amount);
    final extraNote = extraItems
        .map((e) =>
            '${e.label.replaceAll('|', '/').replaceAll(';;', ',')}|${e.amount}')
        .join(';;');

    final newTotal = basicRent +
        electricity +
        gasCharge +
        waterCharge +
        parking +
        maintenance +
        extraTotal +
        previousBalance;
    final totalDelta = newTotal - original.totalDue;

    late Bill updated;
    await d.transaction((txn) async {
      await txn.update(
        'bills',
        {
          'basic_rent': basicRent,
          'parking': parking,
          'maintenance': maintenance,
          'current_reading': currentReading,
          'units': units < 0 ? 0 : units,
          'rate_per_unit': ratePerUnit,
          'electricity_charge': electricity,
          'gas_curr': gasCurr,
          'gas_units': gasUnits < 0 ? 0 : gasUnits,
          'gas_charge': gasCharge,
          'water_curr': waterCurr,
          'water_units': waterUnits < 0 ? 0 : waterUnits,
          'water_charge': waterCharge,
          'extra_total': extraTotal,
          'extra_note': extraNote,
          'previous_balance': previousBalance,
          'total_due': newTotal,
        },
        where: 'id = ?',
        whereArgs: [original.id],
      );
      // Adjust room balance by the change, and update its readings.
      final roomRows = await txn
          .query('rooms', where: 'id = ?', whereArgs: [original.roomId]);
      if (roomRows.isNotEmpty) {
        final room = Room.fromMap(roomRows.first);
        await txn.update(
          'rooms',
          {
            'balance': room.balance + totalDelta,
            'last_reading': currentReading,
            'gas_reading': gasCurr,
            'water_reading': waterCurr,
          },
          where: 'id = ?',
          whereArgs: [room.id],
        );
      }
      final rows =
          await txn.query('bills', where: 'id = ?', whereArgs: [original.id]);
      updated = Bill.fromMap(rows.first);
    });
    return updated;
  }

  /// Deletes a bill and reverts its effect: removes its payments, subtracts
  /// the bill's total from the room balance (and adds back any payments that
  /// were made), and restores the room's last reading to the bill's previous
  /// reading. Intended for correcting a mistaken bill.
  Future<void> deleteBill(Bill bill) async {
    final d = await db;
    await d.transaction((txn) async {
      // Sum payments on this bill (they will be removed).
      final payRows = await txn.rawQuery(
        'SELECT COALESCE(SUM(amount),0) AS s FROM payments WHERE bill_id = ?',
        [bill.id],
      );
      final paidOnBill = (payRows.first['s'] as num).toDouble();

      await txn
          .delete('payments', where: 'bill_id = ?', whereArgs: [bill.id]);
      await txn.delete('bills', where: 'id = ?', whereArgs: [bill.id]);

      final roomRows =
          await txn.query('rooms', where: 'id = ?', whereArgs: [bill.roomId]);
      if (roomRows.isNotEmpty) {
        final room = Room.fromMap(roomRows.first);
        // Remove the bill's charge from balance, and add back payments that
        // had reduced the balance, so the net returns to pre-bill state.
        final newBalance = room.balance - bill.totalDue + paidOnBill;
        await txn.update(
          'rooms',
          {
            'balance': newBalance,
            'last_reading': bill.previousReading,
          },
          where: 'id = ?',
          whereArgs: [room.id],
        );
      }
    });
  }

  // -------------------------------------------------------------- Payments

  /// Records a payment against a bill, updates the bill's paid amount and
  /// status, and reduces the room's running balance.
  Future<void> recordPayment(Payment payment) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.insert('payments', payment.toMap()..remove('id'));

      final billRows = await txn
          .query('bills', where: 'id = ?', whereArgs: [payment.billId]);
      if (billRows.isNotEmpty) {
        final bill = Bill.fromMap(billRows.first);
        final newPaid = bill.amountPaid + payment.amount;
        final status = newPaid >= bill.totalDue
            ? BillStatus.paid
            : (newPaid > 0 ? BillStatus.partial : BillStatus.pending);
        await txn.update(
          'bills',
          {'amount_paid': newPaid, 'status': status},
          where: 'id = ?',
          whereArgs: [bill.id],
        );
      }

      final roomRows = await txn
          .query('rooms', where: 'id = ?', whereArgs: [payment.roomId]);
      if (roomRows.isNotEmpty) {
        final room = Room.fromMap(roomRows.first);
        await txn.update(
          'rooms',
          {'balance': room.balance - payment.amount},
          where: 'id = ?',
          whereArgs: [room.id],
        );
      }
    });
  }

  Future<List<Payment>> getPaymentsForBill(int billId) async {
    final d = await db;
    final rows = await d.query('payments',
        where: 'bill_id = ?', whereArgs: [billId], orderBy: 'id DESC');
    return rows.map(Payment.fromMap).toList();
  }

  Future<List<Payment>> getPaymentsForRoom(int roomId) async {
    final d = await db;
    final rows = await d.query('payments',
        where: 'room_id = ?', whereArgs: [roomId], orderBy: 'id DESC');
    return rows.map(Payment.fromMap).toList();
  }

  Future<List<Payment>> getPaymentsForMonth(String monthKey,
      {int? propertyId}) async {
    final d = await db;
    if (propertyId == null) {
      final rows = await d.query('payments',
          where: 'payment_date LIKE ?',
          whereArgs: ['$monthKey%'],
          orderBy: 'id DESC');
      return rows.map(Payment.fromMap).toList();
    }
    // Scope to a property by joining payments -> rooms.
    final rows = await d.rawQuery(
      'SELECT p.* FROM payments p JOIN rooms r ON p.room_id = r.id '
      'WHERE p.payment_date LIKE ? AND r.property_id = ? ORDER BY p.id DESC',
      ['$monthKey%', propertyId],
    );
    return rows.map(Payment.fromMap).toList();
  }

  // ----------------------------------------------------------- Agreements

  Future<List<Agreement>> getAgreements({int? propertyId}) async {
    final d = await db;
    final rows = propertyId == null
        ? await d.query('agreements', orderBy: 'end_date')
        : await d.query('agreements',
            where: 'property_id = ?',
            whereArgs: [propertyId],
            orderBy: 'end_date');
    return rows.map(Agreement.fromMap).toList();
  }

  Future<Agreement?> getAgreementForRoom(int roomId) async {
    final d = await db;
    final rows = await d.query('agreements',
        where: 'room_id = ?', whereArgs: [roomId], orderBy: 'id DESC', limit: 1);
    if (rows.isEmpty) return null;
    return Agreement.fromMap(rows.first);
  }

  Future<int> insertAgreement(Agreement a) async {
    final d = await db;
    return d.insert('agreements', a.toMap()..remove('id'));
  }

  Future<void> updateAgreement(Agreement a) async {
    final d = await db;
    await d.update('agreements', a.toMap(),
        where: 'id = ?', whereArgs: [a.id]);
  }

  Future<void> deleteAgreement(int id) async {
    final d = await db;
    await d.delete('agreements', where: 'id = ?', whereArgs: [id]);
  }

  /// Agreements expiring within [days] days (and not already expired long ago),
  /// soonest first. Used for renewal reminders.
  Future<List<Agreement>> getExpiringAgreements(
      {int withinDays = 30, int? propertyId}) async {
    final all = await getAgreements(propertyId: propertyId);
    final soon = all.where((a) {
      final d = a.daysToExpiry;
      return d != null && d <= withinDays;
    }).toList();
    soon.sort((a, b) => (a.daysToExpiry ?? 0).compareTo(b.daysToExpiry ?? 0));
    return soon;
  }

  // --------------------------------------------------- Vacancy tracking (#1)

  /// Per-property vacancy stats: vacant unit count, total units, vacancy %,
  /// and estimated rent lost while vacant (prorated from each vacant room's
  /// basic rent over a 30-day month).
  Future<Map<String, double>> vacancyStats({int? propertyId}) async {
    final rooms = await getRooms(propertyId: propertyId);
    final total = rooms.length;
    var vacant = 0;
    var lostRent = 0.0;
    final now = DateTime.now();
    for (final r in rooms) {
      if (r.isOccupied) continue;
      vacant++;
      if (r.vacantSince.isNotEmpty) {
        final since = DateTime.tryParse(r.vacantSince);
        if (since != null) {
          final days = now.difference(since).inDays;
          if (days > 0 && r.basicRent > 0) {
            lostRent += (r.basicRent / 30.0) * days;
          }
        }
      }
    }
    return {
      'total': total.toDouble(),
      'vacant': vacant.toDouble(),
      'vacancyPct': total == 0 ? 0 : (vacant / total) * 100,
      'lostRent': lostRent,
    };
  }

  /// Days a specific room has been vacant (0 if occupied or unknown).
  static int vacantDays(Room room) {
    if (room.isOccupied || room.vacantSince.isEmpty) return 0;
    final since = DateTime.tryParse(room.vacantSince);
    if (since == null) return 0;
    final d = DateTime.now().difference(since).inDays;
    return d < 0 ? 0 : d;
  }

  // ------------------------------------------------------------- Expenses

  Future<List<Expense>> getExpensesForMonth(String monthKey,
      {int? propertyId}) async {
    final d = await db;
    final rows = propertyId == null
        ? await d.query('expenses',
            where: 'month_key = ?', whereArgs: [monthKey], orderBy: 'id DESC')
        : await d.query('expenses',
            where: 'month_key = ? AND property_id = ?',
            whereArgs: [monthKey, propertyId],
            orderBy: 'id DESC');
    return rows.map(Expense.fromMap).toList();
  }

  Future<double> expensesTotalForMonth(String monthKey,
      {int? propertyId}) async {
    final d = await db;
    final rows = propertyId == null
        ? await d.rawQuery(
            'SELECT COALESCE(SUM(amount),0) AS s FROM expenses WHERE month_key = ?',
            [monthKey])
        : await d.rawQuery(
            'SELECT COALESCE(SUM(amount),0) AS s FROM expenses WHERE month_key = ? AND property_id = ?',
            [monthKey, propertyId]);
    return (rows.first['s'] as num).toDouble();
  }

  Future<int> insertExpense(Expense e) async {
    final d = await db;
    return d.insert('expenses', e.toMap()..remove('id'));
  }

  Future<void> updateExpense(Expense e) async {
    final d = await db;
    await d.update('expenses', e.toMap(), where: 'id = ?', whereArgs: [e.id]);
  }

  Future<void> deleteExpense(int id) async {
    final d = await db;
    await d.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  // --------------------------------------------------- Maintenance analytics

  /// Maintenance/Repair expenses for a property, most recent first.
  Future<List<Expense>> getMaintenanceExpenses({required int propertyId}) async {
    final d = await db;
    final rows = await d.query(
      'expenses',
      where: "property_id = ? AND category IN ('Maintenance','Repair')",
      whereArgs: [propertyId],
      orderBy: 'date DESC',
    );
    return rows.map(Expense.fromMap).toList();
  }

  /// Totals maintenance spend grouped by month_key (yyyy-MM) for the property.
  Future<Map<String, double>> maintenanceByMonth(
      {required int propertyId}) async {
    final list = await getMaintenanceExpenses(propertyId: propertyId);
    final out = <String, double>{};
    for (final e in list) {
      out[e.monthKey] = (out[e.monthKey] ?? 0) + e.amount;
    }
    return out;
  }

  /// Per-unit maintenance summary for a property: total spent and repair count
  /// for each room that has tagged maintenance. Returns entries sorted by
  /// total spend (highest first). roomId 0 (whole-property) is grouped under
  /// a null room.
  Future<List<Map<String, dynamic>>> maintenanceByUnit(
      {required int propertyId}) async {
    final list = await getMaintenanceExpenses(propertyId: propertyId);
    final rooms = await getRooms(propertyId: propertyId);
    final roomById = {for (final r in rooms) r.id: r};
    final agg = <int, Map<String, dynamic>>{};
    for (final e in list) {
      final a = agg.putIfAbsent(
          e.roomId,
          () => {
                'roomId': e.roomId,
                'label': e.roomId == 0
                    ? 'Whole property'
                    : 'Room ${roomById[e.roomId]?.roomNumber ?? e.roomId}',
                'total': 0.0,
                'count': 0,
                'titles': <String>[],
              });
      a['total'] = (a['total'] as double) + e.amount;
      a['count'] = (a['count'] as int) + 1;
      (a['titles'] as List<String>).add(e.title);
    }
    final result = agg.values.toList()
      ..sort((a, b) => (b['total'] as double).compareTo(a['total'] as double));
    return result;
  }


  // ------------------------------------------------- Period locks / closing

  /// Whether a given period is locked. scope = 'month' (key yyyy-MM) or
  /// 'year' (key yyyy).
  Future<bool> isPeriodLocked({
    required int propertyId,
    required String scope,
    required String periodKey,
  }) async {
    final d = await db;
    final rows = await d.query('period_locks',
        where: 'property_id = ? AND scope = ? AND period_key = ?',
        whereArgs: [propertyId, scope, periodKey],
        limit: 1);
    return rows.isNotEmpty;
  }

  /// True if the month containing [monthKey] is locked, OR the year that
  /// contains it is locked. Used to guard edits.
  Future<bool> isMonthEditLocked({
    required int propertyId,
    required String monthKey,
  }) async {
    if (monthKey.length < 4) return false;
    final year = monthKey.substring(0, 4);
    if (await isPeriodLocked(
        propertyId: propertyId, scope: 'month', periodKey: monthKey)) {
      return true;
    }
    return isPeriodLocked(
        propertyId: propertyId, scope: 'year', periodKey: year);
  }

  Future<void> lockPeriod({
    required int propertyId,
    required String scope,
    required String periodKey,
  }) async {
    final d = await db;
    final exists = await isPeriodLocked(
        propertyId: propertyId, scope: scope, periodKey: periodKey);
    if (exists) return;
    await d.insert('period_locks', {
      'property_id': propertyId,
      'scope': scope,
      'period_key': periodKey,
      'locked_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> unlockPeriod({
    required int propertyId,
    required String scope,
    required String periodKey,
  }) async {
    final d = await db;
    await d.delete('period_locks',
        where: 'property_id = ? AND scope = ? AND period_key = ?',
        whereArgs: [propertyId, scope, periodKey]);
  }

  /// Pre-close readiness for a month: counts occupied rooms without a bill for
  /// the month, and bills not fully paid. Returns a summary map.
  Future<Map<String, dynamic>> monthCloseReadiness({
    required int propertyId,
    required String monthKey,
  }) async {
    final rooms = await getRooms(propertyId: propertyId);
    final occupied = rooms.where((r) => r.isOccupied).toList();
    final bills = await getBillsForMonth(monthKey, propertyId: propertyId);
    final billedRoomIds = bills.map((b) => b.roomId).toSet();
    final missing = occupied
        .where((r) => !billedRoomIds.contains(r.id))
        .map((r) => 'Room ${r.roomNumber}')
        .toList();
    final unpaid = bills
        .where((b) => b.status != BillStatus.paid)
        .map((b) => 'Room ${b.roomNumber} (${b.status})')
        .toList();
    return {
      'occupiedCount': occupied.length,
      'billedCount': bills.length,
      'missingBills': missing, // occupied rooms with no bill this month
      'unpaidBills': unpaid, // bills pending/partial
      'ready': missing.isEmpty && unpaid.isEmpty,
    };
  }

  /// Annual financial summary for a year (yyyy): totals across the 12 months.
  Future<Map<String, dynamic>> annualSummary({
    required int propertyId,
    required String year,
  }) async {
    double billed = 0, collected = 0, expenses = 0, outstanding = 0;
    for (int m = 1; m <= 12; m++) {
      final mk = '$year-${m.toString().padLeft(2, '0')}';
      final bills = await getBillsForMonth(mk, propertyId: propertyId);
      for (final b in bills) {
        billed += b.totalDue;
        collected += b.amountPaid;
        outstanding += (b.totalDue - b.amountPaid);
      }
      final exp = await getExpensesForMonth(mk, propertyId: propertyId);
      for (final e in exp) {
        expenses += e.amount;
      }
    }
    return {
      'billed': billed,
      'collected': collected,
      'expenses': expenses,
      'outstanding': outstanding,
      'netProfit': collected - expenses,
    };
  }

  // --------------------------------------------------------------- Stats

  Future<Map<String, double>> dashboardStats(String monthKey,
      {int? propertyId}) async {
    final d = await db;

    final rooms = await getRooms(propertyId: propertyId);
    final total = rooms.length.toDouble();
    final occupied = rooms.where((r) => r.isOccupied).length.toDouble();
    final pending = rooms.fold<double>(
        0, (sum, r) => sum + (r.balance > 0 ? r.balance : 0));

    final billRows = propertyId == null
        ? await d.rawQuery(
            'SELECT COALESCE(SUM(total_due), 0) AS s FROM bills WHERE month_key = ?',
            [monthKey])
        : await d.rawQuery(
            'SELECT COALESCE(SUM(total_due), 0) AS s FROM bills WHERE month_key = ? AND property_id = ?',
            [monthKey, propertyId]);
    final expected = (billRows.first['s'] as num).toDouble();

    // Collected: join payments to rooms to scope by property.
    final payRows = propertyId == null
        ? await d.rawQuery(
            "SELECT COALESCE(SUM(amount), 0) AS s FROM payments WHERE payment_date LIKE ?",
            ['$monthKey%'])
        : await d.rawQuery(
            "SELECT COALESCE(SUM(p.amount), 0) AS s FROM payments p "
            "JOIN rooms r ON p.room_id = r.id "
            "WHERE p.payment_date LIKE ? AND r.property_id = ?",
            ['$monthKey%', propertyId]);
    final collected = (payRows.first['s'] as num).toDouble();

    return {
      'totalRooms': total,
      'occupied': occupied,
      'vacant': total - occupied,
      'expected': expected,
      'collected': collected,
      'pending': pending,
    };
  }
}
