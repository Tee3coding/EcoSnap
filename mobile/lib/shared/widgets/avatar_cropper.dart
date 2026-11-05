import 'dart:typed_data';
import 'package:crop_your_image/crop_your_image.dart';
import 'package:flutter/material.dart';

// Lets the user move and resize a round crop area over the picked photo.
// Returns the cropped picture bytes, or null if they cancel.
class AvatarCropper extends StatefulWidget {
  final Uint8List image;
  const AvatarCropper({super.key, required this.image});

  static Future<Uint8List?> open(BuildContext context, Uint8List image) =>
      Navigator.of(context).push<Uint8List>(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => AvatarCropper(image: image),
      ));

  @override
  State<AvatarCropper> createState() => _AvatarCropperState();
}

class _AvatarCropperState extends State<AvatarCropper> {
  final _controller = CropController();
  bool _cropping = false;

  void _onCropped(CropResult result) {
    if (!mounted) return;
    switch (result) {
      case CropSuccess(:final croppedImage):
        Navigator.of(context).pop(croppedImage);
      case CropFailure():
        setState(() => _cropping = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not crop this picture. Try another one.')),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Crop picture'),
        actions: [
          TextButton(
            onPressed: _cropping
                ? null
                : () {
                    setState(() => _cropping = true);
                    _controller.crop();
                  },
            child: const Text('Done'),
          ),
        ],
      ),
      body: Stack(
        children: [
          Crop(
            image: widget.image,
            controller: _controller,
            onCropped: _onCropped,
            aspectRatio: 1,
            withCircleUi: true,
            baseColor: Colors.black,
            maskColor: Colors.black.withValues(alpha: 0.6),
          ),
          if (_cropping) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
