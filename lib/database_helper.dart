import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'okiro.db');
    return await openDatabase(
      path,
      version: 2,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        email TEXT UNIQUE,
        password TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE alarms (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        userId INTEGER,
        name TEXT,
        hour INTEGER,
        minute INTEGER,
        duration INTEGER,
        musicPath TEXT,
        FOREIGN KEY (userId) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE alarms ADD COLUMN musicPath TEXT');
    }
  }

  // User methods
  Future<int> registerUser(String email, String password) async {
    final db = await database;
    try {
      return await db.insert('users', {'email': email, 'password': password});
    } catch (e) {
      return -1; // Email already exists or other error
    }
  }

  Future<Map<String, dynamic>?> loginUser(String email, String password) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      where: 'email = ? AND password = ?',
      whereArgs: [email, password],
    );
    if (maps.isNotEmpty) {
      return maps.first;
    }
    return null;
  }

  // Alarm methods
  Future<int> insertAlarm(int userId, Map<String, dynamic> alarm) async {
    final db = await database;
    var alarmData = Map<String, dynamic>.from(alarm);
    alarmData['userId'] = userId;
    return await db.insert('alarms', alarmData);
  }

  Future<int> updateAlarm(int alarmId, Map<String, dynamic> alarm) async {
    final db = await database;
    return await db.update(
      'alarms',
      alarm,
      where: 'id = ?',
      whereArgs: [alarmId],
    );
  }

  Future<List<Map<String, dynamic>>> getAlarms(int userId) async {
    final db = await database;
    return await db.query(
      'alarms',
      where: 'userId = ?',
      whereArgs: [userId],
    );
  }

  Future<int> deleteAlarm(int alarmId) async {
    final db = await database;
    return await db.delete(
      'alarms',
      where: 'id = ?',
      whereArgs: [alarmId],
    );
  }
}
