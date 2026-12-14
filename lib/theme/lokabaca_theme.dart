import 'package:flutter/material.dart';
import '../models/book.dart';

class LokaColors {
  static const Color linenBg = Color(0xFFF4EDE2);
  static const Color espresso = Color(0xFF1D1612);
  static const Color mutedInk = Color(0xFF786554);
  static const Color hairline = Color(0x221D1612);
  static const Color walnutStage = Color(0xFF261D17);
  static const Color walnutSurface = Color(0xFF2B211A);
  static const Color walnutText = Color(0xFFEAE0D0);
  static const Color terracotta = Color(0xFFB8441E);
  static const Color terracottaWarm = Color(0xFFD9643A);
  static const Color moss = Color(0xFF2E5245);
  static const Color crimson = Color(0xFFA62B2B);

  static const List<Color> spinePalettes = [
    Color(0xFF4F3424),
    Color(0xFF29463C),
    Color(0xFF663123),
    Color(0xFF344154),
    Color(0xFF5B4834),
  ];
}

/// Global App Palette so Library, Bookmarks, Settings, and Reader stay unified!
class AppPalette {
  final ReaderThemeMode mode;
  final String label;
  final Color canvas;
  final Color surface;
  final Color heroBg;
  final Color heroText;
  final Color heroMuted;
  final Color ink;
  final Color muted;
  final Color hairline;
  final Color accent;
  final Color statusOk;
  final Color danger;
  final Brightness brightness;

  const AppPalette({
    required this.mode,
    required this.label,
    required this.canvas,
    required this.surface,
    required this.heroBg,
    required this.heroText,
    required this.heroMuted,
    required this.ink,
    required this.muted,
    required this.hairline,
    required this.accent,
    required this.statusOk,
    required this.danger,
    required this.brightness,
  });

  static AppPalette of(ReaderThemeMode mode) {
    switch (mode) {
      case ReaderThemeMode.kayu:
        return const AppPalette(
          mode: ReaderThemeMode.kayu,
          label: 'Coklat Kayu',
          canvas: Color(0xFF241B15),
          surface: Color(0xFF31251D),
          heroBg: Color(0xFF1B140F),
          heroText: Color(0xFFF3E8D8),
          heroMuted: Color(0xFFB8A28B),
          ink: Color(0xFFEAE0D0),
          muted: Color(0xFFA9937B),
          hairline: Color(0x2AEAE0D0),
          accent: Color(0xFFD9643A),
          statusOk: Color(0xFF6BAE94),
          danger: Color(0xFFE06C6C),
          brightness: Brightness.dark,
        );
      case ReaderThemeMode.kertas:
        return const AppPalette(
          mode: ReaderThemeMode.kertas,
          label: 'Kertas Lembut',
          canvas: Color(0xFFF4EDE2),
          surface: Color(0xFFFAF6EF),
          heroBg: Color(0xFF261D17),
          heroText: Color(0xFFF8EFE2),
          heroMuted: Color(0xFFB9A48E),
          ink: Color(0xFF1D1612),
          muted: Color(0xFF786554),
          hairline: Color(0x221D1612),
          accent: Color(0xFFB8441E),
          statusOk: Color(0xFF2E5245),
          danger: Color(0xFFA62B2B),
          brightness: Brightness.light,
        );
      case ReaderThemeMode.malam:
        return const AppPalette(
          mode: ReaderThemeMode.malam,
          label: 'Soft Dark',
          canvas: Color(0xFF16181A),
          surface: Color(0xFF202326),
          heroBg: Color(0xFF101214),
          heroText: Color(0xFFE4E7EB),
          heroMuted: Color(0xFF8C949E),
          ink: Color(0xFFD6D9DD),
          muted: Color(0xFF8B929B),
          hairline: Color(0x24D6D9DD),
          accent: Color(0xFFD9643A),
          statusOk: Color(0xFF6BAE94),
          danger: Color(0xFFE06C6C),
          brightness: Brightness.dark,
        );
    }
  }
}

class ReaderThemeConfig {
  final String label;
  final Color bgColor;
  final Color fgColor;
  final Color overlayBg;
  final ColorFilter colorFilter;

  const ReaderThemeConfig({
    required this.label,
    required this.bgColor,
    required this.fgColor,
    required this.overlayBg,
    required this.colorFilter,
  });

  static ReaderThemeConfig of(ReaderThemeMode mode) {
    switch (mode) {
      case ReaderThemeMode.kayu:
        return const ReaderThemeConfig(
          label: 'Kayu',
          bgColor: Color(0xFF2B211A),
          fgColor: Color(0xFFEAE0D0),
          overlayBg: Color(0xF0221913),
          colorFilter: ColorFilter.matrix(<double>[
            -0.749, 0, 0, 0, 234,
            0, -0.749, 0, 0, 224,
            0, 0, -0.714, 0, 208,
            0, 0, 0, 1, 0,
          ]),
        );
      case ReaderThemeMode.kertas:
        return const ReaderThemeConfig(
          label: 'Kertas',
          bgColor: Color(0xFFF4EEE2),
          fgColor: Color(0xFF1E1713),
          overlayBg: Color(0xF2F4EEE2),
          colorFilter: ColorFilter.matrix(<double>[
            0.839, 0, 0, 0, 30,
            0, 0.843, 0, 0, 23,
            0, 0, 0.812, 0, 19,
            0, 0, 0, 1, 0,
          ]),
        );
      case ReaderThemeMode.malam:
        return const ReaderThemeConfig(
          label: 'Gelap',
          bgColor: Color(0xFF191B1D),
          fgColor: Color(0xFFD2D5D9),
          overlayBg: Color(0xF016181B),
          colorFilter: ColorFilter.matrix(<double>[
            -0.725, 0, 0, 0, 210,
            0, -0.729, 0, 0, 213,
            0, 0, -0.737, 0, 217,
            0, 0, 0, 1, 0,
          ]),
        );
    }
  }
}
