import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Xem ảnh bìa / trang đọc thử toàn màn hình: vuốt ngang chuyển trang, chụm 2 ngón để phóng to.
class PreviewScreen extends StatefulWidget {
  final String title;
  final List<String> images;
  final int start;
  const PreviewScreen({super.key, required this.title, required this.images, this.start = 0});
  @override
  State<PreviewScreen> createState() => _PreviewScreenState();
}

class _PreviewScreenState extends State<PreviewScreen> {
  late final PageController _pc = PageController(initialPage: widget.start);
  late int page = widget.start;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1B2433),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1B2433),
        title: Text('${widget.title} · ${page + 1}/${widget.images.length}', maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: PageView.builder(
        controller: _pc,
        itemCount: widget.images.length,
        onPageChanged: (i) => setState(() => page = i),
        itemBuilder: (_, i) => InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: Center(
            child: CachedNetworkImage(
              imageUrl: widget.images[i],
              fit: BoxFit.contain,
              placeholder: (_, __) => const Center(child: CircularProgressIndicator(color: Colors.white)),
              errorWidget: (_, __, ___) => const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48),
            ),
          ),
        ),
      ),
    );
  }
}
