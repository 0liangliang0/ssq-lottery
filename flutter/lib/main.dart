import 'package:flutter/material.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const SSQApp());
}

class SSQApp extends StatelessWidget {
  const SSQApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '双色球选号助手',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.red,
        primaryColor: const Color(0xFFC62828),
        scaffoldBackgroundColor: const Color(0xFFF5F5F5),
        fontFamily: 'System',
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFC62828),
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
        ),
        useMaterial3: false,
      ),
      home: const HomeScreen(),
    );
  }
}
