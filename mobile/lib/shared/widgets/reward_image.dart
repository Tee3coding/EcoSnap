import 'package:flutter/material.dart';

// The picture of a reward / voucher. Shows nothing when the reward has no picture.
class RewardImage extends StatelessWidget {
  final String? url;
  final double height;
  const RewardImage({super.key, required this.url, this.height = 140});

  @override
  Widget build(BuildContext context) {
    if (url == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          url!,
          width: double.infinity,
          height: height,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : SizedBox(height: height, child: const Center(child: CircularProgressIndicator())),
          errorBuilder: (context, error, stack) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}
