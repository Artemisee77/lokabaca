import 'dart:io';
import 'package:flutter/material.dart';
import '../models/book.dart';
import '../services/db_service.dart';
import '../theme/lokabaca_theme.dart';
import 'library_screen.dart';
import 'reader_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _tabIndex = 0;
  ReaderThemeMode _themeMode = ReaderThemeMode.kertas;
  bool _enable2020 = true;
  bool _defaultKeepAwake = true;

  List<BookCategory> _categories = [];
  List<Book> _books = [];
  List<BookBookmark> _bookmarks = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    final themeStr = await DbService.instance.getSetting('theme_mode');
    final restStr = await DbService.instance.getSetting('enable_2020');
    final awakeStr = await DbService.instance.getSetting('keep_awake');
    final cats = await DbService.instance.getCategories();
    final books = await DbService.instance.getBooks();
    final bms = await DbService.instance.getAllBookmarks();

    if (!mounted) return;
    setState(() {
      if (themeStr == 'kayu') {
        _themeMode = ReaderThemeMode.kayu;
      } else if (themeStr == 'malam') {
        _themeMode = ReaderThemeMode.malam;
      } else if (themeStr == 'kertas') {
        _themeMode = ReaderThemeMode.kertas;
      }
      _enable2020 = restStr != 'false';
      _defaultKeepAwake = awakeStr != 'false';
      _categories = cats;
      _books = books;
      _bookmarks = bms;
      _loading = false;
    });
  }

  Future<void> _setTheme(ReaderThemeMode mode) async {
    setState(() => _themeMode = mode);
    await DbService.instance.setSetting('theme_mode', mode.name);
  }

  Future<void> _cycleTheme() async {
    final next = switch (_themeMode) {
      ReaderThemeMode.kertas => ReaderThemeMode.kayu,
      ReaderThemeMode.kayu => ReaderThemeMode.malam,
      ReaderThemeMode.malam => ReaderThemeMode.kertas,
    };
    await _setTheme(next);
  }

  Future<void> _openBookAt(Book book, {int? page}) async {
    if (!await File(book.filePath).exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File PDF asli tidak ditemukan di penyimpanan.')),
      );
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(
          book: book,
          initialTheme: _themeMode,
          initialPageOverride: page,
          enable2020: _enable2020,
          defaultKeepAwake: _defaultKeepAwake,
          onThemeChanged: _setTheme,
        ),
      ),
    );
    await _loadAll();
  }

  void _openCategoryManager() {
    final pal = AppPalette.of(_themeMode);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: pal.canvas,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Kelola Kategori Rak',
                      style: TextStyle(fontFamily: 'serif', fontSize: 19, fontWeight: FontWeight.bold, color: pal.ink),
                    ),
                    TextButton(
                      onPressed: () async {
                        final name = await _promptTextDialog(ctx, 'Tambah Kategori Baru', 'Mis. Skripsi, Novel');
                        if (name != null && name.isNotEmpty) {
                          await DbService.instance.addCategory(name);
                          await _loadAll();
                          setModalState(() {});
                        }
                      },
                      child: Text('+ Tambah', style: TextStyle(color: pal.accent, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                for (final c in _categories)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: pal.hairline))),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(c.name, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: pal.ink)),
                        ),
                        IconButton(
                          tooltip: 'Ubah nama',
                          icon: Icon(Icons.edit_outlined, size: 19, color: pal.muted),
                          onPressed: () async {
                            final renamed = await _promptTextDialog(ctx, 'Ubah Nama Kategori', c.name, initial: c.name);
                            if (renamed != null && renamed.isNotEmpty) {
                              await DbService.instance.renameCategory(c.id, renamed);
                              await _loadAll();
                              setModalState(() {});
                            }
                          },
                        ),
                        IconButton(
                          tooltip: 'Hapus kategori',
                          icon: Icon(Icons.delete_outline, size: 19, color: _categories.length > 1 ? pal.danger : pal.muted),
                          onPressed: _categories.length <= 1
                              ? null
                              : () async {
                                  await DbService.instance.deleteCategory(c.id);
                                  await _loadAll();
                                  setModalState(() {});
                                },
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<String?> _promptTextDialog(BuildContext ctx, String title, String hint, {String initial = ''}) async {
    final pal = AppPalette.of(_themeMode);
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: ctx,
      builder: (dCtx) => AlertDialog(
        backgroundColor: pal.surface,
        title: Text(title, style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold, color: pal.ink)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: TextStyle(color: pal.ink),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: pal.muted),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dCtx), child: Text('Batal', style: TextStyle(color: pal.muted))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: pal.accent),
            onPressed: () => Navigator.pop(dCtx, ctrl.text.trim()),
            child: const Text('Simpan', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pal = AppPalette.of(_themeMode);

    return Scaffold(
      backgroundColor: pal.canvas,
      body: IndexedStack(
        index: _tabIndex,
        children: [
          LibraryScreen(
            palette: pal,
            categories: _categories,
            books: _books,
            loading: _loading,
            onRefresh: _loadAll,
            onCycleTheme: _cycleTheme,
            onManageCategories: _openCategoryManager,
            onOpenBook: (book) => _openBookAt(book),
          ),
          _buildBookmarksTab(pal),
          _buildSettingsTab(pal),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: pal.surface,
          border: Border(top: BorderSide(color: pal.hairline)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 60,
            child: Row(
              children: [
                _navItem(0, Icons.menu_book_outlined, Icons.menu_book, 'Rak Buku', pal),
                _navItem(1, Icons.bookmark_border, Icons.bookmark, 'Penanda', pal),
                _navItem(2, Icons.tune_outlined, Icons.tune, 'Pengaturan', pal),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _navItem(int idx, IconData icon, IconData activeIcon, String label, AppPalette pal) {
    final active = _tabIndex == idx;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _tabIndex = idx),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(active ? activeIcon : icon, size: 21, color: active ? pal.accent : pal.muted),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? pal.accent : pal.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBookmarksTab(AppPalette pal) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 14),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: pal.hairline))),
            child: Text(
              'Penanda Halaman',
              style: TextStyle(fontFamily: 'serif', fontSize: 24, fontWeight: FontWeight.bold, color: pal.ink),
            ),
          ),
          Expanded(
            child: _bookmarks.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('BELUM ADA PENANDA', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.3, color: pal.accent)),
                        const SizedBox(height: 8),
                        Text(
                          'Simpan halaman penting saat membaca.',
                          style: TextStyle(fontFamily: 'serif', fontSize: 22, fontWeight: FontWeight.bold, color: pal.ink),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Saat membuka buku, ketuk layar untuk memunculkan kontrol lalu tekan ikon Penanda (Bookmark) di pojok kanan atas.',
                          style: TextStyle(fontSize: 13, height: 1.5, color: pal.muted),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                    itemCount: _bookmarks.length,
                    itemBuilder: (ctx, i) {
                      final bm = _bookmarks[i];
                      return InkWell(
                        onTap: () async {
                          final book = await DbService.instance.getBookById(bm.bookId);
                          if (book != null) await _openBookAt(book, page: bm.pageNumber);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: pal.hairline))),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: pal.surface,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: pal.hairline),
                                ),
                                child: Text(
                                  'Hal. ${bm.pageNumber}',
                                  style: TextStyle(fontFamily: 'monospace', fontSize: 11, fontWeight: FontWeight.bold, color: pal.accent),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(bm.bookTitle, style: TextStyle(fontFamily: 'serif', fontSize: 15, fontWeight: FontWeight.bold, color: pal.ink)),
                                    if (bm.note.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(bm.note, style: TextStyle(fontSize: 12, color: pal.muted)),
                                    ],
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.close, size: 18, color: pal.muted),
                                onPressed: () async {
                                  await DbService.instance.deleteBookmark(bm.bookId, bm.pageNumber);
                                  await _loadAll();
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsTab(AppPalette pal) {
    final totalBytes = _books.fold<int>(0, (acc, b) => acc + b.fileSizeBytes);
    final totalMb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 32),
        children: [
          Text('Pengaturan', style: TextStyle(fontFamily: 'serif', fontSize: 24, fontWeight: FontWeight.bold, color: pal.ink)),
          const SizedBox(height: 20),

          Text('TEMA TAMPILAN & RUANG BACA', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.3, color: pal.muted)),
          const SizedBox(height: 12),
          Row(
            children: [
              _themeChoiceCard(ReaderThemeMode.kayu, 'Coklat Kayu', const Color(0xFF2B211A), const Color(0xFFEAE0D0), pal),
              const SizedBox(width: 10),
              _themeChoiceCard(ReaderThemeMode.kertas, 'Kertas', const Color(0xFFF4EDE2), const Color(0xFF1D1612), pal),
              const SizedBox(width: 10),
              _themeChoiceCard(ReaderThemeMode.malam, 'Soft Dark', const Color(0xFF191B1D), const Color(0xFFD2D5D9), pal),
            ],
          ),

          const SizedBox(height: 26),
          Text('KENYAMANAN MATA', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.3, color: pal.muted)),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: pal.accent,
            title: Text('Pengingat Istirahat 20-20-20', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: pal.ink)),
            subtitle: Text('Notifikasi lembut tiap 20 menit di ruang baca', style: TextStyle(fontSize: 12, color: pal.muted)),
            value: _enable2020,
            onChanged: (v) async {
              setState(() => _enable2020 = v);
              await DbService.instance.setSetting('enable_2020', v.toString());
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            activeThumbColor: pal.accent,
            title: Text('Layar Tetap Menyala (Keep-Awake)', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: pal.ink)),
            subtitle: Text('Mencegah layar mati otomatis saat membaca halaman panjang', style: TextStyle(fontSize: 12, color: pal.muted)),
            value: _defaultKeepAwake,
            onChanged: (v) async {
              setState(() => _defaultKeepAwake = v);
              await DbService.instance.setSetting('keep_awake', v.toString());
            },
          ),

          Divider(height: 32, color: pal.hairline),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Kelola Kategori Rak', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: pal.ink)),
            subtitle: Text('${_categories.length} kategori (ubah nama, tambah, atau hapus)', style: TextStyle(fontSize: 12, color: pal.muted)),
            trailing: Icon(Icons.chevron_right, color: pal.muted),
            onTap: _openCategoryManager,
          ),

          Divider(height: 32, color: pal.hairline),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: pal.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: pal.hairline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('EFISIENSI PENYIMPANAN', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.3, color: pal.statusOk)),
                const SizedBox(height: 6),
                Text(
                  '${_books.length} buku tertaut ($totalMb MB file asli)',
                  style: TextStyle(fontFamily: 'serif', fontSize: 16, fontWeight: FontWeight.bold, color: pal.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  '0 MB file PDF diduplikasi. Seluruh file tetap dibaca langsung dari folder aslinya di penyimpanan HP.',
                  style: TextStyle(fontSize: 12, height: 1.45, color: pal.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _themeChoiceCard(ReaderThemeMode mode, String label, Color bg, Color fg, AppPalette pal) {
    final active = _themeMode == mode;
    return Expanded(
      child: GestureDetector(
        onTap: () => _setTheme(mode),
        child: Container(
          height: 76,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: active ? pal.accent : pal.hairline, width: active ? 2.5 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Aa', style: TextStyle(fontFamily: 'serif', fontSize: 18, fontWeight: FontWeight.bold, color: fg)),
              Text(label, style: TextStyle(fontSize: 11, fontWeight: active ? FontWeight.bold : FontWeight.w500, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}
