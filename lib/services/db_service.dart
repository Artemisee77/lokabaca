import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/book.dart';

class DbService {
  DbService._();
  static final DbService instance = DbService._();

  Database? _db;

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dbDir = await getDatabasesPath();
    final dbPath = p.join(dbDir, 'lokabaca.db');
    _db = await openDatabase(
      dbPath,
      version: 3,
      onCreate: (database, version) async {
        await database.execute('''
          CREATE TABLE categories (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL UNIQUE,
            created_at INTEGER NOT NULL
          )
        ''');
        await database.execute('''
          CREATE TABLE books (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            title TEXT NOT NULL,
            file_path TEXT NOT NULL UNIQUE,
            cover_path TEXT,
            category_id INTEGER NOT NULL,
            total_pages INTEGER NOT NULL DEFAULT 1,
            last_page INTEGER NOT NULL DEFAULT 1,
            file_size_bytes INTEGER NOT NULL DEFAULT 0,
            last_read_at INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY (category_id) REFERENCES categories(id)
          )
        ''');
        await _createV2Tables(database);
        await _createV3Tables(database);

        final now = DateTime.now().millisecondsSinceEpoch;
        for (final name in ['Teknis', 'Materi Kuliah', 'Jurnal', 'Novel']) {
          await database.insert('categories', {'name': name, 'created_at': now});
        }
      },
      onUpgrade: (database, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createV2Tables(database);
        }
        if (oldVersion < 3) {
          await _createV3Tables(database);
        }
      },
    );
    return _db!;
  }

  Future<void> _createV2Tables(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS bookmarks (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_id INTEGER NOT NULL,
        page_number INTEGER NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        created_at INTEGER NOT NULL,
        UNIQUE(book_id, page_number),
        FOREIGN KEY (book_id) REFERENCES books(id) ON DELETE CASCADE
      )
    ''');
    await database.execute('''
      CREATE TABLE IF NOT EXISTS app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');
  }

  Future<void> _createV3Tables(Database database) async {
    await database.execute('''
      CREATE TABLE IF NOT EXISTS page_translations (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        book_id INTEGER NOT NULL,
        page_number INTEGER NOT NULL,
        lang_pair TEXT NOT NULL DEFAULT 'en-id',
        translated_text TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        UNIQUE(book_id, page_number, lang_pair),
        FOREIGN KEY (book_id) REFERENCES books(id) ON DELETE CASCADE
      )
    ''');
  }

  // --- Page Translations Cache ---
  Future<String?> getCachedTranslation(int bookId, int pageNumber, {String langPair = 'en-id'}) async {
    final database = await db;
    final rows = await database.query(
      'page_translations',
      columns: ['translated_text'],
      where: 'book_id = ? AND page_number = ? AND lang_pair = ?',
      whereArgs: [bookId, pageNumber, langPair],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['translated_text'] as String?;
  }

  Future<void> saveCachedTranslation(int bookId, int pageNumber, String text, {String langPair = 'en-id'}) async {
    final database = await db;
    await database.insert(
      'page_translations',
      {
        'book_id': bookId,
        'page_number': pageNumber,
        'lang_pair': langPair,
        'translated_text': text,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- Settings ---
  Future<String?> getSetting(String key) async {
    final database = await db;
    final rows = await database.query('app_settings', where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final database = await db;
    await database.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- Categories CRUD ---
  Future<List<BookCategory>> getCategories() async {
    final database = await db;
    final rows = await database.query('categories', orderBy: 'id ASC');
    return rows.map(BookCategory.fromMap).toList();
  }

  Future<int> addCategory(String name) async {
    final database = await db;
    return database.insert(
      'categories',
      {'name': name.trim(), 'created_at': DateTime.now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<void> renameCategory(int id, String newName) async {
    final database = await db;
    await database.update(
      'categories',
      {'name': newName.trim()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<bool> deleteCategory(int id) async {
    final database = await db;
    final cats = await getCategories();
    if (cats.length <= 1) return false; // Always keep at least 1 category
    final fallback = cats.firstWhere((c) => c.id != id);
    await database.update(
      'books',
      {'category_id': fallback.id},
      where: 'category_id = ?',
      whereArgs: [id],
    );
    await database.delete('categories', where: 'id = ?', whereArgs: [id]);
    return true;
  }

  // --- Books CRUD ---
  Future<List<Book>> getBooks() async {
    final database = await db;
    final rows = await database.rawQuery('''
      SELECT b.*, c.name AS category_name
      FROM books b
      LEFT JOIN categories c ON b.category_id = c.id
      ORDER BY b.last_read_at DESC, b.id DESC
    ''');
    return rows.map(Book.fromMap).toList();
  }

  Future<Book?> getBookById(int id) async {
    final database = await db;
    final rows = await database.rawQuery('''
      SELECT b.*, c.name AS category_name
      FROM books b
      LEFT JOIN categories c ON b.category_id = c.id
      WHERE b.id = ?
      LIMIT 1
    ''', [id]);
    if (rows.isEmpty) return null;
    return Book.fromMap(rows.first);
  }

  Future<int> insertBook({
    required String title,
    required String filePath,
    required String? coverPath,
    required int categoryId,
    required int totalPages,
    required int fileSizeBytes,
  }) async {
    final database = await db;
    return database.insert(
      'books',
      {
        'title': title.trim(),
        'file_path': filePath,
        'cover_path': coverPath,
        'category_id': categoryId,
        'total_pages': totalPages,
        'last_page': 1,
        'file_size_bytes': fileSizeBytes,
        'last_read_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateLastPage(int bookId, int page, {int? totalPages}) async {
    final database = await db;
    final data = <String, Object?>{
      'last_page': page,
      'last_read_at': DateTime.now().millisecondsSinceEpoch,
    };
    if (totalPages != null && totalPages > 0) data['total_pages'] = totalPages;
    await database.update('books', data, where: 'id = ?', whereArgs: [bookId]);
  }

  Future<void> updateBookMeta(
    int bookId, {
    String? title,
    int? categoryId,
    String? filePath,
    int? lastPage,
  }) async {
    final database = await db;
    final data = <String, Object?>{};
    if (title != null && title.trim().isNotEmpty) data['title'] = title.trim();
    if (categoryId != null) data['category_id'] = categoryId;
    if (filePath != null) data['file_path'] = filePath;
    if (lastPage != null) data['last_page'] = lastPage;
    if (data.isEmpty) return;
    await database.update('books', data, where: 'id = ?', whereArgs: [bookId]);
  }

  Future<void> deleteBook(int bookId) async {
    final database = await db;
    await database.delete('page_translations', where: 'book_id = ?', whereArgs: [bookId]);
    await database.delete('bookmarks', where: 'book_id = ?', whereArgs: [bookId]);
    await database.delete('books', where: 'id = ?', whereArgs: [bookId]);
  }

  // --- Bookmarks CRUD ---
  Future<List<BookBookmark>> getAllBookmarks() async {
    final database = await db;
    final rows = await database.rawQuery('''
      SELECT bm.*, b.title AS book_title, b.file_path AS book_file_path
      FROM bookmarks bm
      INNER JOIN books b ON bm.book_id = b.id
      ORDER BY bm.created_at DESC
    ''');
    return rows.map(BookBookmark.fromMap).toList();
  }

  Future<Set<int>> getBookmarkedPages(int bookId) async {
    final database = await db;
    final rows = await database.query(
      'bookmarks',
      columns: ['page_number'],
      where: 'book_id = ?',
      whereArgs: [bookId],
    );
    return rows.map((r) => r['page_number'] as int).toSet();
  }

  Future<void> upsertBookmark(int bookId, int pageNumber, String note) async {
    final database = await db;
    await database.insert(
      'bookmarks',
      {
        'book_id': bookId,
        'page_number': pageNumber,
        'note': note.trim(),
        'created_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteBookmark(int bookId, int pageNumber) async {
    final database = await db;
    await database.delete(
      'bookmarks',
      where: 'book_id = ? AND page_number = ?',
      whereArgs: [bookId, pageNumber],
    );
  }
}
