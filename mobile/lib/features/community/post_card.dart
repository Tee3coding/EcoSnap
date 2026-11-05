import 'package:flutter/material.dart';
import 'package:ecosnap/shared/utils/format.dart';
import 'package:ecosnap/shared/widgets/user_avatar.dart';

class PostCard extends StatelessWidget {
  final Map<String, dynamic> post;
  final VoidCallback? onOpen; // when null, the comment count is shown as plain text
  final VoidCallback? onAuthorTap;
  final VoidCallback? onDelete; // only given for the author's own posts
  final VoidCallback? onEdit; // only given for the author's own posts

  const PostCard({super.key, required this.post, this.onOpen, this.onAuthorTap, this.onDelete, this.onEdit});

  @override
  Widget build(BuildContext context) {
    final author = post['author'] as Map<String, dynamic>;
    final name = author['name'] as String;
    final content = (post['content'] as String?) ?? '';
    final imageUrl = post['imageUrl'] as String?;
    final comments = (post['commentCount'] as num?)?.toInt() ?? 0;
    final commentText = comments == 1 ? '1 comment' : '$comments comments';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InkWell(
                  onTap: onAuthorTap,
                  customBorder: const CircleBorder(),
                  child: UserAvatar(url: author['avatarUrl'] as String?, name: name),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InkWell(
                    onTap: onAuthorTap,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
                        Text.rich(TextSpan(
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                          children: [
                            TextSpan(text: timeAgo(post['createdAt'] as String?)),
                            if (post['editedAt'] != null)
                              const TextSpan(text: '  (edited)', style: TextStyle(fontSize: 10)),
                          ],
                        )),
                      ],
                    ),
                  ),
                ),
                if (onDelete != null || onEdit != null)
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'delete') onDelete?.call();
                      if (v == 'edit') onEdit?.call();
                    },
                    itemBuilder: (_) => [
                      if (onEdit != null) const PopupMenuItem(value: 'edit', child: Text('Edit post')),
                      if (onDelete != null) const PopupMenuItem(value: 'delete', child: Text('Delete post')),
                    ],
                  ),
              ],
            ),
            if (content.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(content),
            ],
            if (imageUrl != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  imageUrl,
                  width: double.infinity,
                  height: 240,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : const SizedBox(height: 240, child: Center(child: CircularProgressIndicator())),
                  errorBuilder: (context, error, stack) => Container(
                    height: 120,
                    color: Colors.black12,
                    child: const Center(child: Icon(Icons.broken_image_outlined)),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            if (onOpen != null)
              TextButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.chat_bubble_outline),
                label: Text(commentText),
              )
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(commentText, style: const TextStyle(color: Colors.grey)),
              ),
          ],
        ),
      ),
    );
  }
}
