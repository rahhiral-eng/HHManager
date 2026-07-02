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
    final dbPath = join(await getDatabasesPath(), 'hoodas_homes.db');
    return openDatabase(dbPath,
        version: 2, onCreate: _onCreate, onUpgrade: _onUpgrade);
  }

  Future<void> _onUpgrade(Database db, int oldV, int newV) async {
    if (oldV < 2) {
      await db.execute(
          "ALTER TABLE bills ADD COLUMN sent_at TEXT NOT NULL DEFAULT ''");
    }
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
        notes TEXT NOT NULL DEFAULT ''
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
        sent_at TEXT NOT NULL DEFAULT ''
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
  }

  // ---------------------------------------------------------------- Rooms

  Future<List<Room>> getRooms() async {
    final d = await db;
    final rows = await d.query('rooms', orderBy: 'room_number');
    return rows.map(Room.fromMap).toList();
  }

  Future<Room?> getRoom(int id) async {
    final d = await db;
    final rows = await d.query('rooms', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return Room.fromMap(rows.first);
  }

  Future<int> insertRoom(Room room) async {
    final d = await db;
    final map = room.toMap()..remove('id');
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
    await d.update('rooms', room.toMap()..remove('id'),
        where: 'id = ?', whereArgs: [room.id]);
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

  Future<String> nextBillNumber() async {
    final d = await db;
    final year = DateTime.now().year;
    final rows = await d.rawQuery(
      "SELECT COUNT(*) AS c FROM bills WHERE bill_number LIKE ?",
      ['HH-$year-%'],
    );
    final count = (rows.first['c'] as int?) ?? 0;
    final serial = (count + 1).toString().padLeft(6, '0');
    return 'HH-$year-$serial';
  }

  /// Generates and locks a bill, updates the room's running balance and
  /// last meter reading. Returns the saved bill.
  Future<Bill> generateBill({
    required Room room,
    required double currentReading,
    required double units,
    required String meterNote,
  }) async {
    final d = await db;
    final now = DateTime.now();
    final electricity = units * room.ratePerUnit;
    final totalDue = room.basicRent + electricity + room.balance;
    final billNumber = await nextBillNumber();

    final bill = Bill(
      billNumber: billNumber,
      roomId: room.id!,
      roomNumber: room.roomNumber,
      tenantName: room.tenantName,
      tenantPhone: room.tenantPhone,
      monthKey:
          '${now.year}-${now.month.toString().padLeft(2, '0')}',
      billDate: now.toIso8601String(),
      basicRent: room.basicRent,
      previousReading: room.lastReading,
      currentReading: currentReading,
      units: units,
      ratePerUnit: room.ratePerUnit,
      electricityCharge: electricity,
      previousBalance: room.balance,
      totalDue: totalDue,
      meterNote: meterNote,
    );

    late Bill saved;
    await d.transaction((txn) async {
      final id = await txn.insert('bills', bill.toMap()..remove('id'));
      await txn.update(
        'rooms',
        {'balance': totalDue, 'last_reading': currentReading},
        where: 'id = ?',
        whereArgs: [room.id],
      );
      saved = Bill.fromMap({...bill.toMap(), 'id': id});
    });
    return saved;
  }

  Future<List<Bill>> getBillsForRoom(int roomId) async {
    final d = await db;
    final rows = await d.query('bills',
        where: 'room_id = ?', whereArgs: [roomId], orderBy: 'id DESC');
    return rows.map(Bill.fromMap).toList();
  }

  Future<List<Bill>> getBillsForMonth(String monthKey) async {
    final d = await db;
    final rows = await d.query('bills',
        where: 'month_key = ?', whereArgs: [monthKey], orderBy: 'room_number');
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

  Future<List<Payment>> getPaymentsForMonth(String monthKey) async {
    final d = await db;
    final rows = await d.query('payments',
        where: 'payment_date LIKE ?', whereArgs: ['$monthKey%'],
        orderBy: 'id DESC');
    return rows.map(Payment.fromMap).toList();
  }

  // --------------------------------------------------------------- Stats

  Future<Map<String, double>> dashboardStats(String monthKey) async {
    final d = await db;

    final rooms = await getRooms();
    final total = rooms.length.toDouble();
    final occupied = rooms.where((r) => r.isOccupied).length.toDouble();
    final pending = rooms.fold<double>(
        0, (sum, r) => sum + (r.balance > 0 ? r.balance : 0));

    final billRows = await d.rawQuery(
      'SELECT COALESCE(SUM(total_due), 0) AS s FROM bills WHERE month_key = ?',
      [monthKey],
    );
    final expected = (billRows.first['s'] as num).toDouble();

    final payRows = await d.rawQuery(
      "SELECT COALESCE(SUM(amount), 0) AS s FROM payments WHERE payment_date LIKE ?",
      ['$monthKey%'],
    );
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
