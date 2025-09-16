import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';
import 'package:ytalk/models/user.dart';
import 'package:ytalk/models/chat.dart';
import 'package:ytalk/models/message.dart';
import 'dart:io';

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  Database? _database;
  
  // Static method to initialize sqflite for desktop platforms
  static Future<void> initializePlatform() async {
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'ytalk.db');
    return await openDatabase(
      path,
      version: 2, // Increased version for uid field
      onCreate: _createTables,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _createTables(Database db, int version) async {
    // Users table
    await db.execute('''
      CREATE TABLE users(
        id TEXT PRIMARY KEY,
        displayName TEXT NOT NULL,
        ipAddress TEXT,
        port INTEGER,
        createdAt INTEGER NOT NULL,
        lastSeen INTEGER NOT NULL,
        isOnline INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // Chats table
    await db.execute('''
      CREATE TABLE chats(
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type INTEGER NOT NULL,
        participantIds TEXT NOT NULL,
        creatorId TEXT,
        createdAt INTEGER NOT NULL,
        lastActivity INTEGER NOT NULL,
        lastMessageId TEXT,
        isActive INTEGER NOT NULL DEFAULT 1,
        hostIp TEXT,
        hostPort INTEGER
      )
    ''');

    // Messages table - field names according to technical specification
    await db.execute('''
      CREATE TABLE messages(
        id TEXT PRIMARY KEY,
        roomId TEXT NOT NULL,
        author TEXT NOT NULL,
        authorName TEXT NOT NULL,
        text TEXT NOT NULL,
        type INTEGER NOT NULL,
        timestamp INTEGER NOT NULL,
        isDelivered INTEGER NOT NULL DEFAULT 0,
        isRead INTEGER NOT NULL DEFAULT 0,
        metadata TEXT,
        uid TEXT UNIQUE,
        FOREIGN KEY (roomId) REFERENCES chats (id) ON DELETE CASCADE
      )
    ''');

    // Create indices for better performance
    await db.execute('CREATE INDEX idx_messages_roomId ON messages(roomId)');
    await db.execute('CREATE INDEX idx_messages_timestamp ON messages(timestamp)');
    await db.execute('CREATE INDEX idx_messages_uid ON messages(uid)');
    await db.execute('CREATE INDEX idx_chats_lastActivity ON chats(lastActivity DESC)');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Handle database upgrades
    if (oldVersion < 2 && newVersion >= 2) {
      // Add uid column to messages table for deduplication
      await db.execute('ALTER TABLE messages ADD COLUMN uid TEXT');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_messages_uid ON messages(uid)');
    }
  }

  Future<void> initialize() async {
    await database;
  }

  // User operations
  Future<void> insertUser(User user) async {
    final db = await database;
    await db.insert(
      'users',
      user.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<User?> getUserById(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return User.fromMap(maps.first);
    }
    return null;
  }

  Future<List<User>> getAllContacts() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'users',
      orderBy: 'displayName ASC',
    );

    return List.generate(maps.length, (i) {
      return User.fromMap(maps[i]);
    });
  }

  Future<void> deleteUser(String id) async {
    final db = await database;
    await db.delete(
      'users',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Chat operations
  Future<void> insertChat(Chat chat) async {
    final db = await database;
    await db.insert(
      'chats',
      chat.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Chat?> getChatById(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'chats',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return Chat.fromMap(maps.first);
    }
    return null;
  }

  Future<List<Chat>> getAllChats() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'chats',
      where: 'isActive = ?',
      whereArgs: [1],
      orderBy: 'lastActivity DESC',
    );

    return List.generate(maps.length, (i) {
      return Chat.fromMap(maps[i]);
    });
  }

  Future<void> deleteChat(String id) async {
    final db = await database;
    // Delete chat and all its messages (CASCADE should handle messages)
    await db.delete(
      'chats',
      where: 'id = ?',
      whereArgs: [id],
    );
    // Also delete messages manually to be sure
    await db.delete(
      'messages',
      where: 'chatId = ?',
      whereArgs: [id],
    );
  }

  // Message operations
  Future<void> insertMessage(Message message) async {
    final db = await database;
    try {
      await db.insert(
        'messages',
        message.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore, // Ignore duplicates based on uid
      );
    } catch (e) {
      // Log duplicate message attempts but don't fail
      print('Message with uid ${message.uid} already exists, skipping insert');
    }
  }

  Future<Message?> getMessageById(String id) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'messages',
      where: 'id = ?',
      whereArgs: [id],
    );

    if (maps.isNotEmpty) {
      return Message.fromMap(maps.first);
    }
    return null;
  }

  Future<List<Message>> getMessagesForChat(String chatId, {int limit = 100}) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'messages',
      where: 'roomId = ?', // Updated field name per TS
      whereArgs: [chatId],
      orderBy: 'timestamp ASC',
      limit: limit,
    );

    return List.generate(maps.length, (i) {
      return Message.fromMap(maps[i]);
    });
  }

  Future<List<Message>> getRecentMessages(String chatId, {int limit = 50}) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'messages',
      where: 'roomId = ?', // Updated field name per TS
      whereArgs: [chatId],
      orderBy: 'timestamp DESC',
      limit: limit,
    );

    // Reverse to get chronological order
    return List.generate(maps.length, (i) {
      return Message.fromMap(maps[maps.length - 1 - i]);
    });
  }

  Future<void> markMessageDelivered(String messageId) async {
    final db = await database;
    await db.update(
      'messages',
      {'isDelivered': 1},
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  Future<void> markMessageRead(String messageId) async {
    final db = await database;
    await db.update(
      'messages',
      {'isRead': 1},
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  Future<int> getUnreadMessagesCount(String chatId) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'messages',
      columns: ['COUNT(*) as count'],
      where: 'roomId = ? AND isRead = ?', // Updated field name per TS
      whereArgs: [chatId, 0],
    );

    return maps.first['count'] as int;
  }

  Future<void> deleteMessage(String messageId) async {
    final db = await database;
    await db.delete(
      'messages',
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  // Search operations
  Future<List<Message>> searchMessages(String query, {String? chatId}) async {
    final db = await database;
    
    String whereClause = 'content LIKE ?';
    List<dynamic> whereArgs = ['%$query%'];
    
    if (chatId != null) {
      whereClause += ' AND roomId = ?'; // Updated field name per TS
      whereArgs.add(chatId);
    }
    
    final List<Map<String, dynamic>> maps = await db.query(
      'messages',
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: 'timestamp DESC',
      limit: 100,
    );

    return List.generate(maps.length, (i) {
      return Message.fromMap(maps[i]);
    });
  }

  // Cleanup operations
  Future<void> cleanupOldMessages({int daysToKeep = 30}) async {
    final db = await database;
    final cutoffDate = DateTime.now().subtract(Duration(days: daysToKeep));
    
    await db.delete(
      'messages',
      where: 'timestamp < ?',
      whereArgs: [cutoffDate.millisecondsSinceEpoch],
    );
  }

  Future<void> clearAllData() async {
    final db = await database;
    await db.delete('messages');
    await db.delete('chats');
    await db.delete('users');
  }

  Future<void> close() async {
    final db = await database;
    await db.close();
  }
}
