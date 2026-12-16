import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'screens/home_screen.dart';
import 'services/theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await ThemeController.instance.load();
  runApp(const DhakaFlixPlayerApp());
}

class DhakaFlixPlayerApp extends StatelessWidget {
  const DhakaFlixPlayerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: ThemeController.instance,
      builder: (_, __) => MaterialApp(
        title: 'DhakaFlix Player',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeController.instance.mode,
        theme: ThemeController.build(Brightness.light),
        darkTheme: ThemeController.build(Brightness.dark),
        home: const HomeScreen(),
      ),
    );
  }
}
