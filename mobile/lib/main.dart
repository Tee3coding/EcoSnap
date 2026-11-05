import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/app.dart';
import 'package:ecosnap/core/theme/theme_provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()..init()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()..load()),
      ],
      child: const EcoSnapApp(),
    ),
  );
}
