import 'dart:io';
import 'dart:ui' as ui;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:permission_handler/permission_handler.dart';

class LocalPdfEntry {
  final String path;
  final String fileName;
  final int sizeBytes;
  final DateTime modified;

  const LocalPdfEntry({
    required this.path,
    required this.fileName,
    required this.sizeBytes,
    required this.modified,
  });

  String get cleanTitle {
    final base = p.basenameWithoutExtension(fileName);
    return base.replaceAll('_', ' ').trim();
  }

  String get formattedSize {
    final mb = sizeBytes / (1024 * 1024);
    if (mb >= 1) return '${mb.toStringAsFixed(1)} MB';
    final kb = sizeBytes / 1024;
    return '${kb.toStringAsFixed(0)} KB';
  }
}

class PdfImportResult {
  final int totalPages;
  final String? coverPath;
  final int sizeBytes;

  const PdfImportResult({
    required this.totalPages,
    required this.coverPath,
    required this.sizeBytes,
  });
}

class PdfImportService {
  PdfImportService._();
  static final PdfImportService instance = PdfImportService._();

  static const Map<String, String> quickFolders = {
    'Download': '/storage/emulated/0/Download',
    'Documents': '/storage/emulated/0/Documents',
    'WhatsApp Docs':
        '/storage/emulated/0/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Documents',
  };

  Future<bool> ensureStoragePermission() async {
    if (await Permission.manageExternalStorage.isGranted) return true;
    final res = await Permission.manageExternalStorage.request();
    if (res.isGranted) return true;
    final legacy = await Permission.storage.request();
    return legacy.isGranted;
  }

  Future<List<LocalPdfEntry>> listPdfsInFolder(String dirPath) async {
    final dir = Directory(dirPath);
    if (!await dir.exists()) return [];
    final results = <LocalPdfEntry>[];
    try {
      await for (final entity in dir.list(recursive: false, followLinks: false)) {
        if (entity is File && entity.path.toLowerCase().endsWith('.pdf')) {
          final stat = await entity.stat();
          results.add(LocalPdfEntry(
            path: entity.path,
            fileName: p.basename(entity.path),
            sizeBytes: stat.size,
            modified: stat.modified,
          ));
        }
      }
    } catch (_) {
      // Directory unreadable or restricted
    }
    results.sort((a, b) => b.modified.compareTo(a.modified));
    return results;
  }

  Future<List<Directory>> listSubdirectories(String dirPath) async {
    final dir = Directory(dirPath);
    if (!await dir.exists()) return [];
    final dirs = <Directory>[];
    try {
      await for (final entity in dir.list(recursive: false, followLinks: false)) {
        if (entity is Directory && !p.basename(entity.path).startsWith('.')) {
          dirs.add(entity);
        }
      }
    } catch (_) {}
    dirs.sort((a, b) => p.basename(a.path).toLowerCase().compareTo(p.basename(b.path).toLowerCase()));
    return dirs;
  }

  /// Opens the PDF at its original path without copying it, reads totalPages,
  /// and renders Page 1 into a lightweight PNG thumbnail (~25-40 KB).
  Future<PdfImportResult> inspectAndGenerateCover(String filePath) async {
    final file = File(filePath);
    final sizeBytes = await file.length();
    final doc = await PdfDocument.openFile(filePath);
    String? coverPath;
    final totalPages = doc.pages.length;

    try {
      if (totalPages > 0) {
        final page = doc.pages.first;
        const targetWidth = 260.0;
        final scale = targetWidth / page.width;
        final targetHeight = (page.height * scale).clamp(260.0, 420.0);

        final rendered = await page.render(
          fullWidth: targetWidth,
          fullHeight: targetHeight,
        );
        if (rendered != null) {
          final uiImage = await rendered.createImage();
          final byteData = await uiImage.toByteData(format: ui.ImageByteFormat.png);
          rendered.dispose();
          uiImage.dispose();

          if (byteData != null) {
            final appDir = await getApplicationSupportDirectory();
            final coversDir = Directory(p.join(appDir.path, 'covers'));
            if (!await coversDir.exists()) {
              await coversDir.create(recursive: true);
            }
            final coverFile = File(
              p.join(coversDir.path, 'cover_${DateTime.now().millisecondsSinceEpoch}.png'),
            );
            await coverFile.writeAsBytes(byteData.buffer.asUint8List());
            coverPath = coverFile.path;
          }
        }
      }
    } catch (_) {
      // Fallback to editorial clothbound cover if thumbnail render fails
    } finally {
      await doc.dispose();
    }

    return PdfImportResult(
      totalPages: totalPages > 0 ? totalPages : 1,
      coverPath: coverPath,
      sizeBytes: sizeBytes,
    );
  }
}
