import 'dart:io';
import 'package:flutter/material.dart';
import '../models/book.dart';
import '../services/db_service.dart';
import '../theme/lokabaca_theme.dart';
import 'import_pdf_screen.dart';

class LibraryScreen extends StatefulWidget {
  final AppPalette palette;
  final List<BookCategory> categories;
  final List<Book> books;
  final bool loading;
  final Future<void> Function() onRefresh;
  final VoidCallback onCycleTheme;
  final VoidCallback onManageCategories;
  final Future<void> Function(Book book) onOpenBook;

  const LibraryScreen({
    super.key,
    required this.palette,
    required this.categories,
    required this.books,
    required this.loading,
    required this.onRefresh,
    required this.onCycleTheme,
    required this.onManageCategories,
    required this.onOpenBook,
  });

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  int? _selectedCategoryId;
  String _search = '';
  bool _showSearch = false;

  List<Book> get _filteredBooks {
    return widget.books.where((b) {
      final catOk = _selectedCategoryId == null || b.categoryId == _selectedCategoryId;
      final qOk = _search.trim().isEmpty ||
          b.title.toLowerCase().contains(_search.trim().toLowerCase());
      return catOk && qOk;
    }).toList();
  }

  Future<void> _openImport({Book? relinkBook}) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ImportPdfScreen(
          categories: widget.categories,
          relinkBook: relinkBook,
        ),
      ),
    );
    if (changed == true) {
      await widget.onRefresh();
    }
  }

  Future<void> _handleOpenBook(Book book) async {
    if (!await File(book.filePath).exists()) {
      if (!mounted) return;
      _showMissingFileDialog(book);
      return;
    }
    await widget.onOpenBook(book);
  }

  void _showMissingFileDialog(Book book) {
    final pal = widget.palette;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: pal.surface,
        title: Text('File Asli Tidak Ditemukan', style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold, color: pal.ink)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('File PDF asli di lokasi ini sudah dipindahkan atau dihapus:', style: TextStyle(fontSize: 13, color: pal.ink)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: pal.canvas,
                border: Border(left: BorderSide(color: pal.danger, width: 2.5)),
              ),
              child: Text(book.filePath, style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: pal.ink)),
            ),
            const SizedBox(height: 10),
            Text('Progres terakhir (Hal. ${book.lastPage}) tetap aman.', style: TextStyle(fontSize: 12, color: pal.statusOk, fontWeight: FontWeight.w600)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await DbService.instance.deleteBook(book.id);
              await widget.onRefresh();
            },
            child: Text('Hapus dari Rak', style: TextStyle(color: pal.danger)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: pal.accent),
            onPressed: () {
              Navigator.pop(ctx);
              _openImport(relinkBook: book);
            },
            child: const Text('Tautkan Ulang', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showEditBookSheet(Book book) {
    final pal = widget.palette;
    final titleCtrl = TextEditingController(text: book.title);
    int catId = book.categoryId;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: pal.surface,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(22, 20, 22, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Edit Buku', style: TextStyle(fontFamily: 'serif', fontSize: 20, fontWeight: FontWeight.bold, color: pal.ink)),
                const SizedBox(height: 4),
                Text(book.filePath, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: pal.muted)),
                const SizedBox(height: 16),
                TextField(
                  controller: titleCtrl,
                  style: TextStyle(fontFamily: 'serif', fontSize: 16, fontWeight: FontWeight.bold, color: pal.ink),
                  decoration: InputDecoration(
                    labelText: 'Judul Buku',
                    labelStyle: TextStyle(color: pal.muted),
                    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: pal.hairline)),
                    focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: pal.accent, width: 1.5)),
                  ),
                ),
                const SizedBox(height: 18),
                Text('KATEGORI RAK', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.3, color: pal.muted)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 14,
                  runSpacing: 8,
                  children: widget.categories.map((c) {
                    final active = c.id == catId;
                    return GestureDetector(
                      onTap: () => setModalState(() => catId = c.id),
                      child: Container(
                        padding: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: active ? pal.accent : Colors.transparent, width: 2)),
                        ),
                        child: Text(
                          c.name,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: active ? FontWeight.bold : FontWeight.w500,
                            color: active ? pal.accent : pal.muted,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(side: BorderSide(color: pal.hairline)),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await DbService.instance.updateBookMeta(book.id, lastPage: 1);
                          await widget.onRefresh();
                        },
                        child: Text('Reset Hal. 1', style: TextStyle(color: pal.ink, fontSize: 12)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: pal.accent),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await DbService.instance.updateBookMeta(
                            book.id,
                            title: titleCtrl.text.trim(),
                            categoryId: catId,
                          );
                          await widget.onRefresh();
                        },
                        child: const Text('Simpan', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await DbService.instance.deleteBook(book.id);
                      await widget.onRefresh();
                    },
                    child: Text('Hapus dari Rak (File PDF Asli Tetap Aman)', style: TextStyle(color: pal.danger, fontSize: 12)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = widget.palette;
    final visible = _filteredBooks;
    final activeBook = widget.books.isNotEmpty ? widget.books.first : null;
    final shelfBooks = visible.take(3).toList();

    return SafeArea(
      child: Column(
        children: [
          // Editorial Masthead + 1-Tap Theme Toggle + Search + Add PDF
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 16, 10),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: pal.hairline))),
            child: Row(
              children: [
                Text(
                  'LokaBaca',
                  style: TextStyle(fontFamily: 'serif', fontSize: 25, fontWeight: FontWeight.bold, color: pal.ink, letterSpacing: -0.4),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Ganti Tema (${pal.label})',
                  onPressed: widget.onCycleTheme,
                  icon: Icon(
                    pal.mode == ReaderThemeMode.kertas
                        ? Icons.wb_sunny_outlined
                        : pal.mode == ReaderThemeMode.kayu
                            ? Icons.auto_stories_outlined
                            : Icons.dark_mode_outlined,
                    color: pal.ink,
                    size: 20,
                  ),
                ),
                IconButton(
                  tooltip: 'Cari buku',
                  onPressed: () => setState(() {
                    _showSearch = !_showSearch;
                    if (!_showSearch) _search = '';
                  }),
                  icon: Icon(_showSearch ? Icons.close : Icons.search, color: pal.ink, size: 21),
                ),
                const SizedBox(width: 4),
                GestureDetector(
                  onTap: () => _openImport(),
                  child: Container(
                    padding: const EdgeInsets.only(bottom: 3),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: pal.accent, width: 2))),
                    child: Text(
                      '+ PDF',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.7, color: pal.accent),
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (_showSearch)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: TextField(
                autofocus: true,
                style: TextStyle(color: pal.ink),
                onChanged: (v) => setState(() => _search = v),
                decoration: InputDecoration(
                  hintText: 'Cari judul buku di rak...',
                  hintStyle: TextStyle(color: pal.muted),
                  isDense: true,
                  enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: pal.hairline)),
                  focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: pal.accent, width: 1.5)),
                ),
              ),
            ),

          Expanded(
            child: widget.loading
                ? Center(child: CircularProgressIndicator(color: pal.accent))
                : widget.books.isEmpty
                    ? _buildEmptyState(pal)
                    : ListView(
                        padding: EdgeInsets.zero,
                        children: [
                          if (activeBook != null && _search.isEmpty) _buildReadingDeskHero(activeBook, pal),
                          _buildCategoryTabs(pal),
                          if (shelfBooks.isNotEmpty) _buildStandingShelf(shelfBooks, pal),
                          _buildEditorialIndex(visible, pal),
                        ],
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(AppPalette pal) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('RAK BUKU MASIH KOSONG', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: pal.statusOk)),
          const SizedBox(height: 10),
          Text(
            'Mulai susun perpustakaan offline kamu.',
            style: TextStyle(fontFamily: 'serif', fontSize: 26, fontWeight: FontWeight.bold, height: 1.25, color: pal.ink),
          ),
          const SizedBox(height: 12),
          Text(
            'Pilih file PDF dari folder Download atau Documents. File asli langsung dibaca tanpa duplikasi.',
            style: TextStyle(fontSize: 14, height: 1.55, color: pal.muted),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: pal.accent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => _openImport(),
              child: const Text('PILIH PDF DARI PENYIMPANAN', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadingDeskHero(Book book, AppPalette pal) {
    return GestureDetector(
      onTap: () => _handleOpenBook(book),
      child: Container(
        color: pal.heroBg,
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
        child: Row(
          children: [
            _buildBookVolume(book, width: 88, height: 128, colorIndex: book.id),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('MEJA BACA', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: Color(0xFFC89F76))),
                      GestureDetector(
                        onTap: () => _showEditBookSheet(book),
                        child: Icon(Icons.edit_outlined, size: 17, color: pal.heroMuted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    book.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'serif', fontSize: 18, fontWeight: FontWeight.bold, height: 1.25, color: pal.heroText),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Hal. ${book.lastPage} dari ${book.totalPages} · ${book.categoryName}',
                    style: TextStyle(fontSize: 12, color: pal.heroMuted),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: book.progress,
                      minHeight: 2.5,
                      backgroundColor: const Color(0x33EAE0D0),
                      valueColor: AlwaysStoppedAnimation(pal.accent),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text('Lanjut membaca  →', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFF2C19E))),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryTabs(AppPalette pal) {
    return Container(
      height: 46,
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: pal.hairline))),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          _catTab('Semua', _selectedCategoryId == null, () => setState(() => _selectedCategoryId = null), pal),
          for (final c in widget.categories)
            _catTab(c.name, _selectedCategoryId == c.id, () => setState(() => _selectedCategoryId = c.id), pal),
          GestureDetector(
            onTap: widget.onManageCategories,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 13),
              child: Text('Kelola', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: pal.accent)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _catTab(String label, bool active, VoidCallback onTap, AppPalette pal) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: active ? pal.accent : Colors.transparent, width: 2)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? pal.ink : pal.muted,
          ),
        ),
      ),
    );
  }

  Widget _buildStandingShelf(List<Book> shelfBooks, AppPalette pal) {
    final heights = [138.0, 124.0, 114.0];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('KOLEKSI RAK', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: pal.muted)),
              Text('${shelfBooks.length} jilid', style: TextStyle(fontFamily: 'serif', fontStyle: FontStyle.italic, fontSize: 12, color: pal.muted)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (int i = 0; i < shelfBooks.length; i++) ...[
                Expanded(
                  child: GestureDetector(
                    onTap: () => _handleOpenBook(shelfBooks[i]),
                    onLongPress: () => _showEditBookSheet(shelfBooks[i]),
                    child: _buildBookVolume(
                      shelfBooks[i],
                      width: double.infinity,
                      height: heights[i % heights.length],
                      colorIndex: shelfBooks[i].id + i,
                    ),
                  ),
                ),
                if (i < shelfBooks.length - 1) const SizedBox(width: 12),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Container(
            height: 8,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(2),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF8B684A), Color(0xFF5A3F2B), Color(0xFF3A2719)],
              ),
              boxShadow: const [BoxShadow(color: Color(0x3622150C), blurRadius: 10, offset: Offset(0, 6))],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookVolume(Book book, {required double width, required double height, required int colorIndex}) {
    final hasCover = book.coverPath != null && File(book.coverPath!).existsSync();
    final spineColor = LokaColors.spinePalettes[colorIndex % LokaColors.spinePalettes.length];

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: spineColor,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(3),
          bottomLeft: Radius.circular(3),
          topRight: Radius.circular(9),
          bottomRight: Radius.circular(9),
        ),
        boxShadow: const [BoxShadow(color: Color(0x3D180F09), blurRadius: 14, offset: Offset(4, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasCover)
            Image.file(File(book.coverPath!), fit: BoxFit.cover)
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    book.categoryName.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 8, letterSpacing: 1.2, color: Color(0xFFD8B894)),
                  ),
                  Text(
                    book.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'serif', fontSize: 12, fontWeight: FontWeight.bold, height: 1.2, color: Color(0xFFF8EFE2)),
                  ),
                  Container(width: 22, height: 2, color: const Color(0xFFC2532B)),
                ],
              ),
            ),
          Positioned(
            top: 0,
            bottom: 0,
            left: 0,
            width: 11,
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0x66000000), Color(0x18000000), Colors.transparent]),
                border: Border(right: BorderSide(color: Color(0x38FFFFFF), width: 1)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditorialIndex(List<Book> books, AppPalette pal) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('INDEKS BACAAN', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.4, color: pal.muted)),
          const SizedBox(height: 6),
          if (books.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text('Belum ada buku pada kategori ini.', style: TextStyle(fontFamily: 'serif', fontStyle: FontStyle.italic, color: pal.muted)),
            )
          else
            for (int i = 0; i < books.length; i++)
              InkWell(
                onTap: () => _handleOpenBook(books[i]),
                onLongPress: () => _showEditBookSheet(books[i]),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: pal.hairline))),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 26,
                        child: Text('${i + 1}'.padLeft(2, '0'), style: TextStyle(fontFamily: 'monospace', fontSize: 12, color: pal.muted)),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              books[i].title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontFamily: 'serif', fontSize: 15, fontWeight: FontWeight.bold, color: pal.ink),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${books[i].categoryName} · Hal. ${books[i].lastPage}/${books[i].totalPages} · ${books[i].formattedSize}',
                              style: TextStyle(fontSize: 11.5, color: pal.muted),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit buku',
                        onPressed: () => _showEditBookSheet(books[i]),
                        icon: Icon(Icons.more_horiz, size: 20, color: pal.muted),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
