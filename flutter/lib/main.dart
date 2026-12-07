import 'package:flutter/material.dart';

import 'pages/root_page.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.instance.init();
  runApp(const CleanLiteApp());
}

class CleanLiteApp extends StatelessWidget {
  const CleanLiteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '净空间',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF2F2F7),
        colorSchemeSeed: const Color(0xFF0A84FF),
        fontFamily: null,
      ),
      home: const RootPage(),
    );
  }
}
