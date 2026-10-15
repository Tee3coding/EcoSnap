import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// Chrome uses localhost; the Android emulator reaches your PC at 10.0.2.2
final String apiBase = kIsWeb ? 'http://localhost:3000/api' : 'http://10.0.2.2:3000/api';

class EcoSnapApp extends StatelessWidget {
  const EcoSnapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EcoSnap',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
      home: const HealthScreen(),
    );
  }
}

class HealthScreen extends StatefulWidget {
  const HealthScreen({super.key});

  @override
  State<HealthScreen> createState() => _HealthScreenState();
}

class _HealthScreenState extends State<HealthScreen> {
  String result = 'Checking...';

  @override
  void initState() {
    super.initState();
    check();
  }

  Future<void> check() async {
    try {
      final res = await http.get(Uri.parse('$apiBase/health'));
      setState(() => result = jsonDecode(res.body).toString());
    } catch (e) {
      setState(() => result = 'Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('EcoSnap')),
      body: Center(child: Text(result)),
    );
  }
}