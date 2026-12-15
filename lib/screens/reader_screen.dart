import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../models/book.dart';
import '../services/db_service.dart';
import '../services/translation_service.dart';
import '../theme/lokabaca_theme.dart';

class ReaderScreen extends StatefulWidget {
  final Book book;
  final ReaderThemeMode initialTheme;
  final int? initialPageOverride;
  final bool enable2020;
  final bool defaultKeepAwake;
  final ValueChanged<ReaderThemeMode>? onThemeChanged;

  const ReaderScreen({
    super.key,
    required this.book,
    this.initialTheme = ReaderThemeMode.kayu,
    this.initialPageOverride,
    this.enable2020 = true,
    this.defaultKeepAwake = true,
    this.onThemeChanged,
  });

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final PdfViewerController _controller = PdfViewerController();

  late ReaderThemeMode _themeMode;
  bool _showOverlay = true; // Starts visible so controls are immediately discoverable!
  late bool _keepAwake;
  bool _show2020Banner = false;
  int _currentPage = 1;
  int _totalPages = 1;
  double _brightness = 0.7;
  Set<int> _bookmarkedPages = {};

  // Offline EN -> ID Translation Mode
  PdfDocument? _pdfDoc;
  bool _translateMode = false;
  bool _isTranslating = false;
  bool _isDownloadingModel = false;
  String? _translatedText;
  String? _translateError;
  double _translateFontSize = 17.0;
  final ScrollController _translateScroll = ScrollController();

  Timer? _saveDebounce;
  Timer? _restTimer;

  @override
  void initState() {
    super.initState();
    _themeMode = widget.initialTheme;
    _keepAwake = widget.defaultKeepAwake;
    _totalPages = widget.book.totalPages > 0 ? widget.book.totalPages : 1;
    final startPage = widget.initialPageOverride ?? widget.book.lastPage;
    _currentPage = startPage.clamp(1, _totalPages);
    _initReaderHardware();
    _loadBookmarks();
    if (widget.enable2020) _start2020Timer();
  }

  Future<void> _loadBookmarks() async {
    final pages = await DbService.instance.getBookmarkedPages(widget.book.id);
    if (mounted) setState(() => _bookmarkedPages = pages);
  }

  Future<void> _initReaderHardware() async {
    try {
      if (_keepAwake) await WakelockPlus.enable();
      final sysBright = await ScreenBrightness.instance.system;
      if (mounted) setState(() => _brightness = sysBright.clamp(0.1, 1.0));
    } catch (_) {}
  }

  void _enterImmersive() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _exitImmersive() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  void _start2020Timer() {
    _restTimer?.cancel();
    _restTimer = Timer.periodic(const Duration(minutes: 20), (_) {
      if (mounted) setState(() => _show2020Banner = true);
    });
  }

  void _toggleOverlay() {
    setState(() => _showOverlay = !_showOverlay);
    if (_showOverlay) {
      _exitImmersive();
    } else {
      _enterImmersive();
    }
  }

  void _setTheme(ReaderThemeMode mode) {
    setState(() => _themeMode = mode);
    widget.onThemeChanged?.call(mode);
  }

  void _onPageChanged(int? pageNumber) {
    if (pageNumber == null || pageNumber <= 0) return;
    setState(() => _currentPage = pageNumber);
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 400), () {
      DbService.instance.updateLastPage(
        widget.book.id,
        pageNumber,
        totalPages: _totalPages,
      );
    });
    if (_translateMode) {
      _loadTranslationForPage(pageNumber);
    }
  }

  Future<void> _toggleTranslateMode() async {
    if (_translateMode) {
      setState(() => _translateMode = false);
      return;
    }

    if (_pdfDoc == null && _controller.isReady) {
      _pdfDoc = _controller.document;
    }

    if (_pdfDoc == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tunggu sebentar, halaman PDF masih dimuat...')),
      );
      return;
    }

    bool ready = false;
    try {
      ready = await TranslationService.instance.areEnIdModelsDownloaded().timeout(
        const Duration(seconds: 8),
        onTimeout: () => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _translateMode = true;
        _isDownloadingModel = false;
        _isTranslating = false;
        _translateError = 'Gagal memeriksa kamus offline: $e';
      });
      return;
    }

    if (!ready) {
      if (!mounted) return;
      final cfg = ReaderThemeConfig.of(_themeMode);
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: cfg.bgColor,
          title: Text(
            'Unduh Kamus Offline (EN → ID)',
            style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold, color: cfg.fgColor),
          ),
          content: Text(
            'Paket bahasa Inggris ke Indonesia (~30 MB) hanya perlu diunduh sekali. Setelah terunduh, semua terjemahan novel berjalan 100% offline tanpa kuota.',
            style: TextStyle(color: cfg.fgColor.withValues(alpha: 0.85), height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Batal', style: TextStyle(color: cfg.fgColor.withValues(alpha: 0.7))),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: LokaColors.terracotta),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Unduh & Terjemahkan', style: TextStyle(color: Colors.white)),
            ),
          ],
        ),
      );
      if (confirm != true) return;

      setState(() {
        _translateMode = true;
        _isDownloadingModel = true;
        _translateError = null;
      });
      try {
        final ok = await TranslationService.instance.downloadEnIdModels().timeout(
          const Duration(seconds: 120),
          onTimeout: () => false,
        );
        if (!mounted) return;
        setState(() => _isDownloadingModel = false);
        if (!ok) {
          setState(() => _translateError = 'Gagal mengunduh model bahasa. Pastikan HP terhubung ke internet lalu coba lagi.');
          return;
        }
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _isDownloadingModel = false;
          _translateError = 'Gagal mengunduh model bahasa: $e';
        });
        return;
      }
    } else {
      setState(() => _translateMode = true);
    }

    await _loadTranslationForPage(_currentPage);
  }

  Future<void> _loadTranslationForPage(int pageNumber, {bool forceRefresh = false}) async {
    final doc = _pdfDoc;
    if (doc == null) return;
    setState(() {
      _isTranslating = true;
      _translateError = null;
    });
    try {
      final res = await TranslationService.instance.translatePage(
        bookId: widget.book.id,
        pageNumber: pageNumber,
        document: doc,
        forceRefresh: forceRefresh,
      );
      if (!mounted || pageNumber != _currentPage) return;
      setState(() {
        _isTranslating = false;
        if (res.isEmptyText) {
          _translatedText = null;
          _translateError = 'Halaman ini tidak memiliki teks yang bisa diekstrak (kemungkinan halaman gambar/scan).';
        } else {
          _translatedText = res.text;
        }
      });
      if (_translateScroll.hasClients) {
        _translateScroll.jumpTo(0);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isTranslating = false;
        _translateError = 'Gagal menerjemahkan halaman: $e';
      });
    }
  }

  void _goToPage(int pageNumber) {
    final p = pageNumber.clamp(1, _totalPages);
    _controller.goToPage(pageNumber: p);
    setState(() => _currentPage = p);
    DbService.instance.updateLastPage(widget.book.id, p, totalPages: _totalPages);
    if (_translateMode) {
      _loadTranslationForPage(p);
    }
  }

  Future<void> _setBrightness(double val) async {
    setState(() => _brightness = val);
    try {
      await ScreenBrightness.instance.setApplicationScreenBrightness(val);
    } catch (_) {}
  }

  Future<void> _toggleKeepAwake() async {
    final next = !_keepAwake;
    setState(() => _keepAwake = next);
    try {
      if (next) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {}
  }

  Future<void> _toggleBookmark() async {
    final isMarked = _bookmarkedPages.contains(_currentPage);
    if (isMarked) {
      await DbService.instance.deleteBookmark(widget.book.id, _currentPage);
      await _loadBookmarks();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Penanda Hal. $_currentPage dihapus'), duration: const Duration(seconds: 1)),
      );
      return;
    }

    final noteCtrl = TextEditingController();
    final cfg = ReaderThemeConfig.of(_themeMode);
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cfg.bgColor,
        title: Text('Tandai Halaman $_currentPage', style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold, color: cfg.fgColor)),
        content: TextField(
          controller: noteCtrl,
          autofocus: true,
          style: TextStyle(color: cfg.fgColor),
          decoration: InputDecoration(
            hintText: 'Catatan singkat (opsional)...',
            hintStyle: TextStyle(color: cfg.fgColor.withValues(alpha: 0.55)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Batal', style: TextStyle(color: cfg.fgColor.withValues(alpha: 0.7)))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: LokaColors.terracotta),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Simpan Penanda', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (save == true) {
      await DbService.instance.upsertBookmark(widget.book.id, _currentPage, noteCtrl.text);
      await _loadBookmarks();
    }
  }

  Future<void> _jumpToPageDialog() async {
    final ctrl = TextEditingController(text: '$_currentPage');
    final cfg = ReaderThemeConfig.of(_themeMode);
    final target = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cfg.bgColor,
        title: Text('Lompat ke Halaman', style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold, color: cfg.fgColor)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: TextStyle(color: cfg.fgColor, fontSize: 18, fontFamily: 'monospace'),
          decoration: InputDecoration(
            hintText: '1 - $_totalPages',
            hintStyle: TextStyle(color: cfg.fgColor.withValues(alpha: 0.55)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text('Batal', style: TextStyle(color: cfg.fgColor.withValues(alpha: 0.7)))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: LokaColors.terracotta),
            onPressed: () {
              final n = int.tryParse(ctrl.text.trim());
              Navigator.pop(ctx, n);
            },
            child: const Text('Buka', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (target != null) {
      _goToPage(target);
    }
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    _restTimer?.cancel();
    _translateScroll.dispose();
    DbService.instance.updateLastPage(widget.book.id, _currentPage, totalPages: _totalPages);
    _exitImmersive();
    WakelockPlus.disable().catchError((_) {});
    ScreenBrightness.instance.resetApplicationScreenBrightness().catchError((_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cfg = ReaderThemeConfig.of(_themeMode);
    final isMarked = _bookmarkedPages.contains(_currentPage);

    return Scaffold(
      backgroundColor: cfg.bgColor,
      body: Stack(
        children: [
          // Full-Screen Edge-to-Edge Vertical Scroll PDF with reliable onGeneralTap!
          Positioned.fill(
            child: ColorFiltered(
              colorFilter: cfg.colorFilter,
              child: PdfViewer.file(
                widget.book.filePath,
                controller: _controller,
                initialPageNumber: _currentPage,
                params: PdfViewerParams(
                  backgroundColor: Colors.white,
                  layoutStrategy: const SequentialPagesLayout(margin: 0, spacing: 2),
                  onGeneralTap: (context, controller, details) {
                    if (details.type == PdfViewerGeneralTapType.tap) {
                      _toggleOverlay();
                      return true;
                    }
                    return false;
                  },
                  onViewerReady: (document, controller) {
                    _pdfDoc = document;
                    if (mounted && document.pages.length != _totalPages) {
                      setState(() => _totalPages = document.pages.length);
                    }
                  },
                  onPageChanged: _onPageChanged,
                ),
              ),
            ),
          ),

          // Full-Screen Indonesian Translation Reading View (same eye-comfort theme!)
          if (_translateMode)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _toggleOverlay,
                child: Container(
                  color: cfg.bgColor,
                  child: SafeArea(
                    child: _buildTranslatedBody(cfg),
                  ),
                ),
              ),
            ),

          // 20-20-20 Eye-Rest Banner
          if (_show2020Banner)
            Positioned(
              top: MediaQuery.of(context).padding.top + 66,
              left: 16,
              right: 16,
              child: Material(
                color: LokaColors.moss,
                borderRadius: BorderRadius.circular(12),
                elevation: 8,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Istirahat Mata · 20-20-20', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFFF4EFE6))),
                            SizedBox(height: 2),
                            Text('Sudah 20 menit. Pandang objek jauh 20 detik.', style: TextStyle(fontSize: 11, color: Color(0xFFDDE7E2))),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _show2020Banner = false),
                        child: const Text('Tutup', style: TextStyle(color: Color(0xFFF4EFE6), fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Floating Top Overlay Bar
          AnimatedPositioned(
            duration: const Duration(milliseconds: 200),
            top: _showOverlay ? 0 : -120,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(8, MediaQuery.of(context).padding.top + 6, 8, 8),
              decoration: BoxDecoration(
                color: cfg.overlayBg,
                border: Border(bottom: BorderSide(color: cfg.fgColor.withValues(alpha: 0.14))),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.arrow_back, color: cfg.fgColor, size: 22),
                  ),
                  Expanded(
                    child: Text(
                      widget.book.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'serif', fontSize: 15, fontWeight: FontWeight.bold, color: cfg.fgColor),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Material(
                      color: _translateMode ? LokaColors.terracotta : cfg.fgColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        onTap: _toggleTranslateMode,
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: _translateMode ? LokaColors.terracottaWarm : cfg.fgColor.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.translate,
                                size: 15,
                                color: _translateMode ? Colors.white : cfg.fgColor,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _translateMode ? 'ID' : 'Asli',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: _translateMode ? Colors.white : cfg.fgColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isMarked ? 'Hapus Penanda' : 'Tandai Halaman',
                    onPressed: _toggleBookmark,
                    icon: Icon(
                      isMarked ? Icons.bookmark : Icons.bookmark_border,
                      color: isMarked ? LokaColors.terracottaWarm : cfg.fgColor,
                      size: 22,
                    ),
                  ),
                  IconButton(
                    tooltip: _keepAwake ? 'Layar Tetap Nyala (Aktif)' : 'Layar Normal',
                    onPressed: _toggleKeepAwake,
                    icon: Icon(
                      _keepAwake ? Icons.visibility : Icons.visibility_off_outlined,
                      color: _keepAwake ? const Color(0xFFD8A47F) : cfg.fgColor.withValues(alpha: 0.6),
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Floating Bottom Control Dock
          AnimatedPositioned(
            duration: const Duration(milliseconds: 200),
            bottom: _showOverlay ? 0 : -200,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(18, 12, 18, MediaQuery.of(context).padding.bottom + 14),
              decoration: BoxDecoration(
                color: cfg.overlayBg,
                border: Border(top: BorderSide(color: cfg.fgColor.withValues(alpha: 0.14))),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Page Scrubber + Tap page count to jump directly!
                  Row(
                    children: [
                      GestureDetector(
                        onTap: _jumpToPageDialog,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: cfg.fgColor.withValues(alpha: 0.25)),
                          ),
                          child: Text(
                            '$_currentPage / $_totalPages',
                            style: TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.bold, color: cfg.fgColor),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Slider(
                          value: _currentPage.toDouble().clamp(1, _totalPages.toDouble().clamp(1, 99999)),
                          min: 1,
                          max: _totalPages.toDouble().clamp(1, 99999),
                          activeColor: LokaColors.terracottaWarm,
                          inactiveColor: cfg.fgColor.withValues(alpha: 0.2),
                          onChanged: (v) => setState(() => _currentPage = v.round()),
                          onChangeEnd: (v) => _goToPage(v.round()),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  // 3 Eye-Comfort Theme Modes + Independent Brightness
                  Row(
                    children: [
                      _modeChip(ReaderThemeMode.kayu, 'Kayu', const Color(0xFF2B211A), const Color(0xFFEAE0D0)),
                      const SizedBox(width: 8),
                      _modeChip(ReaderThemeMode.kertas, 'Kertas', const Color(0xFFF4EEE2), const Color(0xFF1E1713)),
                      const SizedBox(width: 8),
                      _modeChip(ReaderThemeMode.malam, 'Gelap', const Color(0xFF191B1D), const Color(0xFFD2D5D9)),
                      const Spacer(),
                      Icon(Icons.brightness_6_outlined, size: 16, color: cfg.fgColor.withValues(alpha: 0.85)),
                      SizedBox(
                        width: 92,
                        child: Slider(
                          value: _brightness,
                          min: 0.05,
                          max: 1.0,
                          activeColor: LokaColors.terracottaWarm,
                          inactiveColor: cfg.fgColor.withValues(alpha: 0.2),
                          onChanged: _setBrightness,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTranslatedBody(ReaderThemeConfig cfg) {
    if (_isDownloadingModel) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(color: LokaColors.terracottaWarm),
              const SizedBox(height: 18),
              Text(
                'Mengunduh Kamus Offline (EN → ID)...',
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'serif', fontSize: 16, fontWeight: FontWeight.bold, color: cfg.fgColor),
              ),
              const SizedBox(height: 8),
              Text(
                'Hanya dilakukan sekali (~30 MB). Mohon tunggu sebentar.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: cfg.fgColor.withValues(alpha: 0.7)),
              ),
            ],
          ),
        ),
      );
    }

    if (_isTranslating) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: LokaColors.terracottaWarm),
            const SizedBox(height: 16),
            Text(
              'Menerjemahkan Halaman $_currentPage...',
              style: TextStyle(fontFamily: 'serif', fontSize: 15, color: cfg.fgColor),
            ),
          ],
        ),
      );
    }

    if (_translateError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.translate, size: 40, color: cfg.fgColor.withValues(alpha: 0.5)),
              const SizedBox(height: 14),
              Text(
                _translateError!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: cfg.fgColor.withValues(alpha: 0.85), height: 1.5),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  OutlinedButton(
                    onPressed: () => setState(() => _translateMode = false),
                    style: OutlinedButton.styleFrom(side: BorderSide(color: cfg.fgColor.withValues(alpha: 0.35))),
                    child: Text('Lihat PDF Asli', style: TextStyle(color: cfg.fgColor)),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: LokaColors.terracotta),
                    onPressed: () => _loadTranslationForPage(_currentPage, forceRefresh: true),
                    child: const Text('Coba Lagi', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final text = _translatedText ?? '';
    return SingleChildScrollView(
      controller: _translateScroll,
      padding: EdgeInsets.fromLTRB(22, _showOverlay ? 68 : 24, 22, _showOverlay ? 148 : 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: LokaColors.moss.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: LokaColors.moss),
                ),
                child: Text(
                  'TERJEMAHAN OFFLINE · HAL. $_currentPage',
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.8, color: cfg.fgColor),
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Perkecil huruf',
                onPressed: () => setState(() => _translateFontSize = (_translateFontSize - 1.5).clamp(13.0, 26.0)),
                icon: Text('A-', style: TextStyle(fontWeight: FontWeight.bold, color: cfg.fgColor)),
              ),
              IconButton(
                tooltip: 'Perbesar huruf',
                onPressed: () => setState(() => _translateFontSize = (_translateFontSize + 1.5).clamp(13.0, 26.0)),
                icon: Text('A+', style: TextStyle(fontWeight: FontWeight.bold, color: cfg.fgColor)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SelectableText(
            text,
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: _translateFontSize,
              height: 1.75,
              color: cfg.fgColor,
            ),
          ),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (_currentPage > 1)
                OutlinedButton.icon(
                  onPressed: () => _goToPage(_currentPage - 1),
                  style: OutlinedButton.styleFrom(side: BorderSide(color: cfg.fgColor.withValues(alpha: 0.3))),
                  icon: Icon(Icons.chevron_left, color: cfg.fgColor),
                  label: Text('Hal. ${_currentPage - 1}', style: TextStyle(color: cfg.fgColor)),
                )
              else
                const SizedBox.shrink(),
              if (_currentPage < _totalPages)
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: LokaColors.terracotta),
                  onPressed: () => _goToPage(_currentPage + 1),
                  icon: const Icon(Icons.chevron_right, color: Colors.white),
                  label: Text('Hal. ${_currentPage + 1}', style: const TextStyle(color: Colors.white)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _modeChip(ReaderThemeMode mode, String label, Color bg, Color fg) {
    final active = _themeMode == mode;
    return GestureDetector(
      onTap: () => _setTheme(mode),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? LokaColors.terracottaWarm : fg.withValues(alpha: 0.3),
            width: active ? 2 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: active ? FontWeight.bold : FontWeight.w500, color: fg),
        ),
      ),
    );
  }
}
