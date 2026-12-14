import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../models/book.dart';
import '../services/db_service.dart';
import '../services/pdf_import_service.dart';
import '../theme/lokabaca_theme.dart';

class ImportPdfScreen extends StatefulWidget {
  final List<BookCategory> categories;
  final Book? relinkBook;

  const ImportPdfScreen({
    super.key,
    required this.categories,
    this.relinkBook,
  });

  @override
  State<ImportPdfScreen> createState() => _ImportPdfScreenState();
}

class _ImportPdfScreenState extends State<ImportPdfScreen> {
  String _currentDir = PdfImportService.quickFolders['Download']!;
  List<LocalPdfEntry> _pdfs = [];
  List<Directory> _subDirs = [];
  Set<String> _existingPaths = {};
  bool _hasPermission = false;
  bool _loading = true;
  bool _importing = false;
  late int _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.categories.isNotEmpty ? widget.categories.first.id : 1;
    _init();
  }

  Future<void> _init() async {
    final granted = await PdfImportService.instance.ensureStoragePermission();
    final books = await DbService.instance.getBooks();
    if (!mounted) return;
    setState(() {
      _hasPermission = granted;
      _existingPaths = books.map((b) => b.filePath).toSet();
    });
    if (granted) {
      await _browse(_currentDir);
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _browse(String dirPath) async {
    setState(() {
      _loading = true;
      _currentDir = dirPath;
    });
    final pdfs = await PdfImportService.instance.listPdfsInFolder(dirPath);
    final dirs = await PdfImportService.instance.listSubdirectories(dirPath);
    if (!mounted) return;
    setState(() {
      _pdfs = pdfs;
      _subDirs = dirs;
      _loading = false;
    });
  }

  Future<void> _importEntry(LocalPdfEntry entry) async {
    if (widget.relinkBook != null) {
      setState(() => _importing = true);
      await DbService.instance.updateBookMeta(widget.relinkBook!.id, filePath: entry.path);
      if (!mounted) return;
      Navigator.pop(context, true);
      return;
    }

    final titleCtrl = TextEditingController(text: entry.cleanTitle);
    int catId = _selectedCategoryId;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LokaColors.linenBg,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(22, 20, 22, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'DAFTARKAN PDF (TANPA DUPLIKASI)',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.3, color: LokaColors.moss),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                style: const TextStyle(fontFamily: 'serif', fontSize: 17, fontWeight: FontWeight.bold),
                decoration: const InputDecoration(
                  labelText: 'Judul di Rak',
                  border: UnderlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Lokasi asli (${entry.formattedSize}):\n${entry.path}',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: LokaColors.mutedInk),
              ),
              const SizedBox(height: 16),
              const Text(
                'KATEGORI RAK',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: 1.3, color: LokaColors.mutedInk),
              ),
              const SizedBox(height: 8),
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
                        border: Border(
                          bottom: BorderSide(
                            color: active ? LokaColors.terracotta : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                      child: Text(
                        c.name,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: active ? FontWeight.bold : FontWeight.w500,
                          color: active ? LokaColors.terracotta : LokaColors.mutedInk,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: LokaColors.walnutStage,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('SIMPAN KE RAK BUKU', style: TextStyle(fontWeight: FontWeight.w700, color: LokaColors.linenBg)),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed != true) return;
    setState(() => _importing = true);
    try {
      final info = await PdfImportService.instance.inspectAndGenerateCover(entry.path);
      await DbService.instance.insertBook(
        title: titleCtrl.text.trim().isEmpty ? entry.cleanTitle : titleCtrl.text.trim(),
        filePath: entry.path,
        coverPath: info.coverPath,
        categoryId: catId,
        totalPages: info.totalPages,
        fileSizeBytes: info.sizeBytes,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _importing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membaca PDF: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canGoUp = _currentDir != '/storage/emulated/0' && _currentDir.startsWith('/storage/emulated/0/');

    return Scaffold(
      backgroundColor: LokaColors.linenBg,
      appBar: AppBar(
        backgroundColor: LokaColors.linenBg,
        foregroundColor: LokaColors.espresso,
        elevation: 0,
        title: Text(
          widget.relinkBook != null ? 'Tautkan Ulang PDF' : 'Pilih PDF Lokal',
          style: const TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold),
        ),
      ),
      body: Stack(
        children: [
          if (!_hasPermission)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'IZIN AKSES PENYIMPANAN DIPERLUKAN',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.3, color: LokaColors.terracotta),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Izinkan LokaBaca membaca file PDF asli di penyimpanan HP tanpa menduplikasinya.',
                    style: TextStyle(fontFamily: 'serif', fontSize: 20, fontWeight: FontWeight.bold, height: 1.3),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: LokaColors.walnutStage),
                    onPressed: _init,
                    child: const Text('Berikan Izin Akses File', style: TextStyle(color: LokaColors.linenBg)),
                  ),
                ],
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Quick Folder Tabs
                Container(
                  height: 44,
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: LokaColors.hairline))),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    children: [
                      for (final entry in PdfImportService.quickFolders.entries)
                        _folderTab(entry.key, entry.value),
                      _folderTab('Internal', '/storage/emulated/0'),
                    ],
                  ),
                ),

                // Current path breadcrumb
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
                  child: Row(
                    children: [
                      if (canGoUp)
                        GestureDetector(
                          onTap: () => _browse(p.dirname(_currentDir)),
                          child: const Padding(
                            padding: EdgeInsets.only(right: 10),
                            child: Text('↑ Naik', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: LokaColors.terracotta)),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          _currentDir.replaceFirst('/storage/emulated/0', 'Internal'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: LokaColors.mutedInk),
                        ),
                      ),
                    ],
                  ),
                ),

                Expanded(
                  child: _loading
                      ? const Center(child: CircularProgressIndicator(color: LokaColors.terracotta))
                      : ListView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                          children: [
                            for (final d in _subDirs)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.folder_outlined, color: LokaColors.mutedInk, size: 20),
                                title: Text(p.basename(d.path), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                                trailing: const Icon(Icons.chevron_right, size: 18, color: LokaColors.mutedInk),
                                onTap: () => _browse(d.path),
                              ),
                            if (_pdfs.isEmpty && _subDirs.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 32),
                                child: Text(
                                  'Tidak ada file PDF di folder ini.',
                                  style: TextStyle(fontFamily: 'serif', fontStyle: FontStyle.italic, color: LokaColors.mutedInk),
                                ),
                              ),
                            for (final pdf in _pdfs)
                              InkWell(
                                onTap: () => _importEntry(pdf),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: LokaColors.hairline))),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              pdf.fileName,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontFamily: 'serif', fontSize: 14, fontWeight: FontWeight.bold, color: LokaColors.espresso),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${pdf.formattedSize}${_existingPaths.contains(pdf.path) ? " · Sudah di rak" : ""}',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: _existingPaths.contains(pdf.path) ? LokaColors.moss : LokaColors.mutedInk,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      const Text('+ Pilih', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: LokaColors.terracotta)),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          if (_importing)
            Container(
              color: const Color(0x991D1612),
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: LokaColors.linenBg),
                    SizedBox(height: 14),
                    Text('Membuat sampul Halaman 1...', style: TextStyle(color: LokaColors.linenBg, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _folderTab(String label, String path) {
    final active = _currentDir == path;
    return GestureDetector(
      onTap: () => _browse(path),
      child: Container(
        margin: const EdgeInsets.only(right: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: active ? LokaColors.terracotta : Colors.transparent, width: 2)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.bold : FontWeight.w500,
            color: active ? LokaColors.espresso : LokaColors.mutedInk,
          ),
        ),
      ),
    );
  }
}
