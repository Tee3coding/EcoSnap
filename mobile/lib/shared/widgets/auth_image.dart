import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ecosnap/features/auth/presentation/auth_provider.dart';

// Shows a private image by downloading it through the API with the login token
class AuthImage extends StatefulWidget {
  final String path;
  final double height;
  const AuthImage({super.key, required this.path, this.height = 300});

  @override
  State<AuthImage> createState() => _AuthImageState();
}

class _AuthImageState extends State<AuthImage> {
  late Future<Uint8List> _future;

  @override
  void initState() {
    super.initState();
    _future = context.read<AuthProvider>().api.getBytes(widget.path);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: FutureBuilder<Uint8List>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError || snap.data == null) {
            return const Center(child: Icon(Icons.broken_image_outlined, size: 48));
          }
          return Image.memory(snap.data!, fit: BoxFit.contain);
        },
      ),
    );
  }
}