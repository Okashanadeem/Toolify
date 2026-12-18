import 'package:flutter/material.dart';
import 'pages/shell_page.dart';

void main() {
  runApp(const MyToolsApp());
}

class MyToolsApp extends StatelessWidget {
  const MyToolsApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF0F172A);

    return MaterialApp(
      title: 'My Tools',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF8FAFC),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seed,
          brightness: Brightness.dark,
        ),
      ),
      home: const ShellPage(),
    );
  }
}
