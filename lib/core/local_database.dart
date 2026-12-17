import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local source of truth. Core farm operations never require internet.
class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();
  static const fileName = 'dairytrack.db';
  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    final root = await getDatabasesPath();
    _database = await openDatabase(
      p.join(root, fileName),
      version: 2,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
        // PRAGMAs that return a row must go through rawQuery on Android.
        await db.rawQuery('PRAGMA journal_mode = WAL');
      },
      onCreate: createSchema,
      onUpgrade: (db, from, to) async {
        if (from < 2) await _createBreeding(db);
      },
    );
    return _database!;
  }

  /// Test hook: inject an in-memory database.
  void useForTesting(Database db) => _database = db;

  static Future<void> createSchema(Database db, int version) async {
    await db.execute("""CREATE TABLE cows (
      id TEXT PRIMARY KEY, code TEXT NOT NULL UNIQUE, name TEXT NOT NULL,
      breed TEXT, date_of_birth TEXT, acquired_on TEXT, photo_path TEXT,
      status TEXT NOT NULL DEFAULT 'lactating', health_status TEXT NOT NULL DEFAULT 'healthy',
      notes TEXT, is_archived INTEGER NOT NULL DEFAULT 0, created_at TEXT NOT NULL, updated_at TEXT NOT NULL)""");
    await db.execute("""CREATE TABLE milk_records (
      id TEXT PRIMARY KEY, cow_id TEXT NOT NULL, recorded_on TEXT NOT NULL,
      session TEXT NOT NULL CHECK(session IN ('morning','afternoon','evening')),
      litres REAL NOT NULL CHECK(litres >= 0), note TEXT, created_at TEXT NOT NULL, updated_at TEXT NOT NULL,
      FOREIGN KEY(cow_id) REFERENCES cows(id), UNIQUE(cow_id, recorded_on, session))""");
    await db.execute("""CREATE TABLE customers (
      id TEXT PRIMARY KEY, name TEXT NOT NULL, type TEXT NOT NULL, phone TEXT, location TEXT,
      payment_terms TEXT, is_active INTEGER NOT NULL DEFAULT 1, created_at TEXT NOT NULL)""");
    await db.execute("""CREATE TABLE customer_prices (
      id TEXT PRIMARY KEY, customer_id TEXT NOT NULL, price_per_litre REAL NOT NULL CHECK(price_per_litre >= 0),
      effective_from TEXT NOT NULL, effective_to TEXT, FOREIGN KEY(customer_id) REFERENCES customers(id))""");
    await db.execute("""CREATE TABLE milk_sales (
      id TEXT PRIMARY KEY, customer_id TEXT NOT NULL, sold_on TEXT NOT NULL, litres REAL NOT NULL CHECK(litres > 0),
      price_per_litre REAL NOT NULL, total_amount REAL NOT NULL, note TEXT, created_at TEXT NOT NULL,
      FOREIGN KEY(customer_id) REFERENCES customers(id))""");
    await db.execute("""CREATE TABLE payments (
      id TEXT PRIMARY KEY, customer_id TEXT NOT NULL, sale_id TEXT, paid_on TEXT NOT NULL,
      amount REAL NOT NULL CHECK(amount > 0), method TEXT NOT NULL, reference TEXT, note TEXT,
      FOREIGN KEY(customer_id) REFERENCES customers(id), FOREIGN KEY(sale_id) REFERENCES milk_sales(id))""");
    await db.execute("""CREATE TABLE expenses (
      id TEXT PRIMARY KEY, category TEXT NOT NULL, amount REAL NOT NULL CHECK(amount > 0),
      spent_on TEXT NOT NULL, description TEXT, payment_method TEXT, created_at TEXT NOT NULL)""");
    await db.execute("""CREATE TABLE health_records (
      id TEXT PRIMARY KEY, cow_id TEXT NOT NULL, event_type TEXT NOT NULL, event_date TEXT NOT NULL,
      description TEXT, medicine TEXT, withdrawal_until TEXT, vet_name TEXT, created_at TEXT NOT NULL,
      FOREIGN KEY(cow_id) REFERENCES cows(id))""");
    await db.execute("""CREATE TABLE inventory_movements (
      id TEXT PRIMARY KEY, movement_date TEXT NOT NULL, movement_type TEXT NOT NULL,
      litres REAL NOT NULL CHECK(litres > 0), sale_id TEXT, note TEXT, created_at TEXT NOT NULL,
      FOREIGN KEY(sale_id) REFERENCES milk_sales(id))""");
    await db.execute('CREATE TABLE app_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
    await db.execute('CREATE INDEX idx_milk_records_date ON milk_records(recorded_on)');
    await db.execute('CREATE INDEX idx_sales_date ON milk_sales(sold_on)');
    await db.execute('CREATE INDEX idx_health_cow_date ON health_records(cow_id, event_date)');
    await db.execute('CREATE INDEX idx_prices_customer ON customer_prices(customer_id, effective_from)');
    await _createBreeding(db);
  }

  static Future<void> _createBreeding(Database db) async {
    await db.execute("""CREATE TABLE IF NOT EXISTS breeding_records (
      id TEXT PRIMARY KEY, cow_id TEXT NOT NULL, event_type TEXT NOT NULL, event_date TEXT NOT NULL,
      expected_calving TEXT, notes TEXT, created_at TEXT NOT NULL,
      FOREIGN KEY(cow_id) REFERENCES cows(id))""");
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
