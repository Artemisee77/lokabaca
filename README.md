# LokaBaca — Local Eye-Comfort E-Book Reader

**LokaBaca** adalah aplikasi pembaca PDF **100% offline** untuk Android berbasis **Flutter** dan **PDFium (`pdfrx`)** yang dirancang ringan, bebas iklan, hemat penyimpanan, dan nyaman untuk membaca dalam durasi lama.

## Fitur Utama

- **Tanpa Duplikasi File Fisik (`0 MB` copy):** LokaBaca langsung membaca path file PDF asli di penyimpanan HP (`/sdcard/Download`, `Documents`, `WhatsApp Documents`, dll.) tanpa menyalin ulang PDF ke memori internal aplikasi. Hanya metadata ringan dan 1 thumbnail sampul Halaman 1 (~30 KB) yang disimpan di SQLite.
- **3 Tema Ramah Mata (*Eye-Comfort*):**
  - **Coklat Kayu (`#2B211A`):** Nuansa kayu walnut gelap dengan tinta krem gading (`#EAE0D0`) — bebas silau putih dan bebas kontras hitam pekat.
  - **Kertas Lembut (`#F4EEE2`):** Nuansa kertas buku hangat untuk ruangan terang.
  - **Soft Dark (`#191B1D`):** Abu arang lembut untuk membaca malam hari.
  - Seluruh filter warna halaman PDF dijalankan secara instan di GPU (`ColorFiltered` matrix) tanpa mengubah file PDF asli.
- **Ruang Baca Layar Penuh + Scroll Vertikal:** Setiap halaman PDF tampil penuh *edge-to-edge* dengan gulir vertikal mulus (*lazy rendering* per halaman via PDFium). Ketuk layar sekali untuk membuka/menyembunyikan kontrol mengambang (*Immersive Mode*).
- **Kontrol Baca Lengkap:** Kecerahan layar independen (kembali normal saat keluar), *Keep-Awake* (layar tetap menyala), pengingat istirahat mata **Aturan 20-20-20**, **Penanda Halaman (*Bookmark*) + catatan**, serta **Lompat ke Halaman** langsung.
- **Rak Buku Editorial & Kelola Penuh:** Kartu *Meja Baca* untuk buku terakhir, rak jilid buku berdiri, indeks bacaan, pencarian judul, **Edit Buku** (ubah judul, pindah kategori, reset progres), serta **Kelola Kategori** (tambah, ubah nama, hapus).

## Instalasi Langsung (Android)

1. Buka halaman [**Releases**](https://github.com/Artemisee77/lokabaca/releases) di repositori ini.
2. Unduh file **`LokaBaca-v1.0.0-arm64.apk`**.
3. Pasang di HP Android (aktifkan *Install from unknown sources* jika diminta).
4. Saat pertama kali menekan **`+ PDF`**, izinkan akses kelola semua file agar LokaBaca dapat membaca PDF langsung dari folder aslinya tanpa duplikasi.

## Build dari Source Code

Prasyarat: **Flutter SDK (stable)** dan **Android SDK (API 37 / NDK)**.

```bash
git clone https://github.com/Artemisee77/lokabaca.git
cd lokabaca
flutter pub get
flutter build apk --release --target-platform android-arm64
```

File APK hasil build akan berada di:
`build/app/outputs/flutter-apk/app-release.apk`

## Arsitektur Singkat

- `lib/models/book.dart` — Model `Book`, `BookCategory`, `BookBookmark`, dan `ReaderThemeMode`.
- `lib/services/db_service.dart` — Database lokal SQLite (`categories`, `books`, `bookmarks`, `app_settings`).
- `lib/services/pdf_import_service.dart` — Pemindai folder lokal tanpa salin file + generator sampul Halaman 1 (`pdfrx`).
- `lib/theme/lokabaca_theme.dart` — Palet 3 tema global (`AppPalette`) & matriks warna GPU (`ReaderThemeConfig`).
- `lib/screens/` — `HomeShell` (3 tab), `LibraryScreen`, `ImportPdfScreen`, dan `ReaderScreen`.

## Lisensi

Dirilis di bawah lisensi [MIT](LICENSE).
