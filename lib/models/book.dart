enum ReaderThemeMode {
  kayu,
  kertas,
  malam,
}

class BookCategory {
  final int id;
  final String name;

  const BookCategory({required this.id, required this.name});

  factory BookCategory.fromMap(Map<String, Object?> map) {
    return BookCategory(
      id: map['id'] as int,
      name: map['name'] as String,
    );
  }
}

class Book {
  final int id;
  final String title;
  final String filePath;
  final String? coverPath;
  final int categoryId;
  final String categoryName;
  final int totalPages;
  final int lastPage;
  final int fileSizeBytes;
  final int lastReadAt;

  const Book({
    required this.id,
    required this.title,
    required this.filePath,
    required this.coverPath,
    required this.categoryId,
    required this.categoryName,
    required this.totalPages,
    required this.lastPage,
    required this.fileSizeBytes,
    required this.lastReadAt,
  });

  double get progress =>
      totalPages <= 0 ? 0.0 : (lastPage / totalPages).clamp(0.0, 1.0);

  String get formattedSize {
    final mb = fileSizeBytes / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    final kb = fileSizeBytes / 1024;
    return '${kb.toStringAsFixed(0)} KB';
  }

  factory Book.fromMap(Map<String, Object?> map) {
    return Book(
      id: map['id'] as int,
      title: map['title'] as String,
      filePath: map['file_path'] as String,
      coverPath: map['cover_path'] as String?,
      categoryId: map['category_id'] as int,
      categoryName: (map['category_name'] as String?) ?? 'Umum',
      totalPages: (map['total_pages'] as int?) ?? 1,
      lastPage: (map['last_page'] as int?) ?? 1,
      fileSizeBytes: (map['file_size_bytes'] as int?) ?? 0,
      lastReadAt: (map['last_read_at'] as int?) ?? 0,
    );
  }
}

class BookBookmark {
  final int id;
  final int bookId;
  final String bookTitle;
  final String bookFilePath;
  final int pageNumber;
  final String note;
  final int createdAt;

  const BookBookmark({
    required this.id,
    required this.bookId,
    required this.bookTitle,
    required this.bookFilePath,
    required this.pageNumber,
    required this.note,
    required this.createdAt,
  });

  factory BookBookmark.fromMap(Map<String, Object?> map) {
    return BookBookmark(
      id: map['id'] as int,
      bookId: map['book_id'] as int,
      bookTitle: (map['book_title'] as String?) ?? 'Buku',
      bookFilePath: (map['book_file_path'] as String?) ?? '',
      pageNumber: map['page_number'] as int,
      note: (map['note'] as String?) ?? '',
      createdAt: (map['created_at'] as int?) ?? 0,
    );
  }
}
