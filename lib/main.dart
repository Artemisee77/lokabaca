import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'screens/splash_screen.dart';
import 'theme/lokabaca_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  pdfrxFlutterInitialize();
  runApp(const LokaBacaApp());
}

class LokaBacaApp extends StatelessWidget {
  const LokaBacaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LokaBaca',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: LokaColors.linenBg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: LokaColors.terracotta,
          surface: LokaColors.linenBg,
        ),
      ),
      home: const SplashScreen(),
    );
  }
}
