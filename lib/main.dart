import 'package:flutter/material.dart';
import 'screens/login_screen.dart';

void main() {
  runApp(const SezaPosApp());
}

class SezaPosApp extends StatelessWidget {
  const SezaPosApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'XSeza AI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF050816),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF10A5FF),
          secondary: Color(0xFF38BDF8),
        ),
        fontFamily: 'SF Pro Text',
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF020617),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFF1E293B)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: Color(0xFF1E293B)),
          ),
        ),
      ),
      initialRoute: '/login',
      routes: {
        '/login': (_) => const LoginScreen(),
        // '/resellerHome' is navigated via MaterialPageRoute with args
        '/resellerHome': (_) => const Placeholder(), // not used directly
      },
    );
  }
}
