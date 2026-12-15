import 'package:flutter/material.dart';
import '../models/book.dart';
import '../services/db_service.dart';
import '../theme/lokabaca_theme.dart';
import 'home_shell.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _bookFade;
  late final Animation<double> _bookSlide;
  late final Animation<double> _coverOpen;
  late final Animation<double> _titleFade;
  late final Animation<double> _lineExpand;

  ReaderThemeMode _themeMode = ReaderThemeMode.kayu;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    );

    _bookFade = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
    );
    _bookSlide = Tween<double>(begin: 18, end: 0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.0, 0.55, curve: Curves.easeOutCubic),
      ),
    );
    _coverOpen = Tween<double>(begin: 0.0, end: 0.32).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.22, 0.72, curve: Curves.easeOutCubic),
      ),
    );
    _titleFade = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.35, 0.80, curve: Curves.easeOut),
    );
    _lineExpand = CurvedAnimation(
      parent: _ctrl,
      curve: const Interval(0.45, 0.95, curve: Curves.easeOutCubic),
    );

    _boot();
  }

  Future<void> _boot() async {
    final saved = await DbService.instance.getSetting('theme_mode');
    if (mounted) {
      setState(() {
        if (saved == 'kertas') {
          _themeMode = ReaderThemeMode.kertas;
        } else if (saved == 'malam') {
          _themeMode = ReaderThemeMode.malam;
        } else {
          _themeMode = ReaderThemeMode.kayu;
        }
      });
    }

    if (!mounted) return;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    if (reduceMotion) {
      _goHome();
      return;
    }

    await _ctrl.forward();
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (mounted) _goHome();
  }

  void _goHome() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 360),
        pageBuilder: (_, _, _) => const HomeShell(),
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pal = AppPalette.of(_themeMode);

    return Scaffold(
      backgroundColor: pal.canvas,
      body: Center(
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Sculpted clothbound book emblem with subtle opening cover
                Opacity(
                  opacity: _bookFade.value,
                  child: Transform.translate(
                    offset: Offset(0, _bookSlide.value),
                    child: SizedBox(
                      width: 68,
                      height: 88,
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Back pages block
                          Positioned.fill(
                            left: 4,
                            top: 3,
                            bottom: 3,
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFFE7DCCB),
                                borderRadius: const BorderRadius.only(
                                  topRight: Radius.circular(7),
                                  bottomRight: Radius.circular(7),
                                  topLeft: Radius.circular(2),
                                  bottomLeft: Radius.circular(2),
                                ),
                                border: Border.all(color: pal.hairline),
                              ),
                            ),
                          ),
                          // Front clothbound cover gently opening along left spine
                          Transform(
                            alignment: Alignment.centerLeft,
                            transform: Matrix4.identity()
                              ..setEntry(3, 2, 0.002)
                              ..rotateY(-_coverOpen.value),
                            child: Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFF4A3324),
                                borderRadius: const BorderRadius.only(
                                  topLeft: Radius.circular(3),
                                  bottomLeft: Radius.circular(3),
                                  topRight: Radius.circular(8),
                                  bottomRight: Radius.circular(8),
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x45120B07),
                                    blurRadius: 16,
                                    offset: Offset(4, 8),
                                  ),
                                ],
                              ),
                              child: Stack(
                                children: [
                                  // Spine crease
                                  Positioned(
                                    top: 0,
                                    bottom: 0,
                                    left: 0,
                                    width: 10,
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [Color(0x66000000), Colors.transparent],
                                        ),
                                        border: Border(
                                          right: BorderSide(color: Color(0x38FFFFFF), width: 1),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Terracotta bookmark ribbon
                                  Positioned(
                                    top: 0,
                                    right: 11,
                                    child: Container(
                                      width: 8,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: pal.accent,
                                        borderRadius: const BorderRadius.only(
                                          bottomLeft: Radius.circular(2),
                                          bottomRight: Radius.circular(2),
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Embossed hairline mark
                                  Positioned(
                                    left: 18,
                                    right: 12,
                                    bottom: 16,
                                    child: Container(
                                      height: 2,
                                      color: const Color(0x88E5C79E),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Serif Brand Title
                Opacity(
                  opacity: _titleFade.value,
                  child: Text(
                    'LokaBaca',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 30,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                      color: pal.ink,
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                // Expanding Terracotta Hairline Rule
                SizedBox(
                  width: 96,
                  height: 2,
                  child: Align(
                    alignment: Alignment.center,
                    child: Container(
                      width: 96 * _lineExpand.value,
                      height: 2,
                      color: pal.accent,
                    ),
                  ),
                ),

                const SizedBox(height: 10),

                Opacity(
                  opacity: _titleFade.value * 0.85,
                  child: Text(
                    'Baca Tenang, Offline.',
                    style: TextStyle(
                      fontSize: 12,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w500,
                      color: pal.muted,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
