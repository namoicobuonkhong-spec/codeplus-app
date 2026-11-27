import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../format.dart';
import '../models.dart';
import '../theme.dart';

/// Ảnh bìa; sách chưa có ảnh → bìa vẽ sẵn có tên sách.
class Cover extends StatelessWidget {
  final String url;
  final String title;
  final double radius;
  const Cover({super.key, required this.url, required this.title, this.radius = 10});

  @override
  Widget build(BuildContext context) {
    final ph = _Placeholder(title: title);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(
        aspectRatio: 3 / 4.2,
        child: url.isEmpty
            ? ph
            : CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(color: const Color(0xFFE7EEF8)),
                errorWidget: (_, __, ___) => ph,
              ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  final String title;
  const _Placeholder({required this.title});
  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [C.navy, C.blue]),
      ),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text.rich(TextSpan(children: [
            TextSpan(text: 'CODE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 10)),
            TextSpan(text: 'PLUS', style: TextStyle(color: C.lime, fontWeight: FontWeight.w900, fontSize: 10)),
          ])),
          const Spacer(),
          Text(title, maxLines: 4, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13, height: 1.25)),
        ],
      ),
    );
  }
}

class PriceText extends StatelessWidget {
  final int? price;
  final int? old;
  final double size;
  const PriceText({super.key, this.price, this.old, this.size = 15});
  @override
  Widget build(BuildContext context) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: 6,
      children: [
        Text(vnd(price), style: TextStyle(color: price == null ? C.muted : C.red, fontWeight: FontWeight.w800, fontSize: size)),
        if (old != null && price != null && old! > price!)
          Text(vnd(old), style: TextStyle(color: C.muted, fontSize: size - 3, decoration: TextDecoration.lineThrough)),
      ],
    );
  }
}

/// Thẻ sách dọc (lưới / dải ngang).
class BookTile extends StatelessWidget {
  final BookCard b;
  final VoidCallback onTap;
  const BookTile({super.key, required this.b, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(children: [
              Cover(url: b.thumb, title: b.title),
              if (b.combo > 0 || b.badge.isNotEmpty)
                Positioned(
                  left: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(color: b.combo > 0 ? C.navy : C.red, borderRadius: BorderRadius.circular(6)),
                    child: Text(b.combo > 0 ? 'COMBO ${b.combo}' : b.badge.toUpperCase(),
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
                  ),
                ),
            ]),
            const SizedBox(height: 8),
            Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, height: 1.25)),
            const SizedBox(height: 4),
            if (b.pages > 0)
              Text('${b.pages} trang${b.problems > 0 ? ' · ${b.problems} bài' : ''}',
                  style: const TextStyle(color: C.muted, fontSize: 11.5)),
            const Spacer(),
            PriceText(price: b.price, old: b.old, size: 14.5),
          ],
        ),
      ),
    );
  }
}

class ErrorRetry extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorRetry({super.key, required this.message, required this.onRetry});
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.wifi_off_rounded, size: 48, color: C.muted),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center, style: const TextStyle(color: C.muted)),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('Thử lại')),
        ]),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final VoidCallback? onMore;
  const SectionTitle(this.title, {super.key, this.onMore});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 8, 8),
      child: Row(children: [
        Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: C.navy))),
        if (onMore != null) TextButton(onPressed: onMore, child: const Text('Xem tất cả')),
      ]),
    );
  }
}
