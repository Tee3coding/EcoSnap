import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/app.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => AuthProvider()..init(),
      child: const EcoSnapApp(),
    ),
  );
}