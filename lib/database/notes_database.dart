import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:path/path.dart';

class NotesDatabase {
  static final NotesDatabase instance = NotesDatabase._init();

  NotesDatabase._init();

  Future<sqflite.Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('notes.db');
    return _database!;
  }

  static sqflite.Database? _database;

  Future<sqflite.Database> _initDB(String filePath) async {
    final dpPath = await sqflite.getDatabasesPath();
    final path = join(dpPath, filePath);

    return await sqflite.openDatabase(
      path,
      version: 3,
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }
}

Future<void> _createDB(sqflite.Database db, int version) async {
  await db.execute('''
      CREATE TABLE notes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        date TEXT NOT NULL,
        color INTEGER NOT NULL DEFAULT 0
      )
    ''');
  await db.execute('''
      CREATE TABLE checklist_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        text TEXT NOT NULL,
        is_done INTEGER NOT NULL DEFAULT 0,
        date TEXT NOT NULL
      )
    ''');
  await db.execute('''
      CREATE TABLE checklist_groups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        date TEXT NOT NULL
      )
    ''');
  await db.execute(
    'ALTER TABLE checklist_items ADD COLUMN checklist_group_id INTEGER',
  );
}

Future<void> _upgradeDB(
  sqflite.Database db,
  int oldVersion,
  int newVersion,
) async {
  if (oldVersion < 2) {
    await db.execute('''
      CREATE TABLE checklist_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        text TEXT NOT NULL,
        is_done INTEGER NOT NULL DEFAULT 0,
        date TEXT NOT NULL
      )
    ''');
  }
  if (oldVersion < 3) {
    await db.execute('''
      CREATE TABLE checklist_groups (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        date TEXT NOT NULL
      )
    ''');
    await db.execute(
      'ALTER TABLE checklist_items ADD COLUMN checklist_group_id INTEGER',
    );

    final items = await db.query(
      'checklist_items',
      where: 'checklist_group_id IS NULL',
    );
    if (items.isNotEmpty) {
      final groupId = await db.insert('checklist_groups', {
        'title': 'Checklist',
        'date': items.first['date'],
      });
      await db.update('checklist_items', {
        'checklist_group_id': groupId,
      }, where: 'checklist_group_id IS NULL');
    }
  }
}

Future<int> addNote(
  String title,
  String description,
  String date,
  int color,
) async {
  final db = await NotesDatabase.instance.database;
  return await db.insert('notes', {
    'title': title,
    'description': description,
    'date': date,
    'color': color,
  });
}

Future<List<Map<String, dynamic>>> getNotes() async {
  final db = await NotesDatabase.instance.database;
  return await db.query('notes', orderBy: 'date DESC');
}

Future<int> updateNote(
  int id,
  String title,
  String description,
  String date,
  int color,
) async {
  final db = await NotesDatabase.instance.database;
  return await db.update(
    'notes',
    {'title': title, 'description': description, 'date': date, 'color': color},
    where: 'id = ?',
    whereArgs: [id],
  );
}

Future<int> deleteNote(int id) async {
  final db = await NotesDatabase.instance.database;
  return await db.delete('notes', where: 'id = ?', whereArgs: [id]);
}

Future<void> addChecklistItems(List<String> texts, String date) async {
  await addChecklistGroup('Checklist', texts, date);
}

Future<int> addChecklistGroup(
  String title,
  List<String> texts,
  String date,
) async {
  final db = await NotesDatabase.instance.database;
  return db.transaction<int>((transaction) async {
    final groupId = await transaction.insert('checklist_groups', {
      'title': title,
      'date': date,
    });
    for (final text in texts) {
      await transaction.insert('checklist_items', {
        'text': text,
        'is_done': 0,
        'date': date,
        'checklist_group_id': groupId,
      });
    }
    return groupId;
  });
}

Future<List<Map<String, dynamic>>> getChecklistGroups() async {
  final db = await NotesDatabase.instance.database;
  return db.query('checklist_groups', orderBy: 'date DESC');
}

Future<List<Map<String, dynamic>>> getChecklistItems({int? groupId}) async {
  final db = await NotesDatabase.instance.database;
  if (groupId != null) {
    return db.query(
      'checklist_items',
      where: 'checklist_group_id = ?',
      whereArgs: [groupId],
      orderBy: 'is_done ASC, id ASC',
    );
  }
  return db.query('checklist_items', orderBy: 'is_done ASC, date DESC');
}

Future<int> updateChecklistItemStatus(int id, bool isDone) async {
  final db = await NotesDatabase.instance.database;
  return await db.update(
    'checklist_items',
    {'is_done': isDone ? 1 : 0},
    where: 'id = ?',
    whereArgs: [id],
  );
}

Future<int> deleteChecklistItem(int id) async {
  final db = await NotesDatabase.instance.database;
  return await db.delete('checklist_items', where: 'id = ?', whereArgs: [id]);
}

Future<void> deleteChecklistGroup(int id) async {
  final db = await NotesDatabase.instance.database;
  await db.transaction((transaction) async {
    await transaction.delete(
      'checklist_items',
      where: 'checklist_group_id = ?',
      whereArgs: [id],
    );
    await transaction.delete(
      'checklist_groups',
      where: 'id = ?',
      whereArgs: [id],
    );
  });
}
