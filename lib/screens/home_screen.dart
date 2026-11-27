import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'book_screen.dart';
import 'library_screen.dart';

class HomeScreen extends StatefulWidget {
  final VoidCallback onOpenLibrary;
  const HomeScreen({super.key, required this.onOpenLibrary});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<HomeData> _f = Api.I.home();

  Future<void> _reload() async {
    final f = Api.I.home();
    setState(() => _f = f);
    await f.catchError((_) => HomeData(const [], null, const [], const []));
  }

  void _open(BookCard b) => Navigator.push(context, MaterialPageRoute(builder: (_) => BookScreen(id: b.id, preview: b)));

  void _list({int cat = 0, String type = '', String title = 'Thư viện sách', String sort = 'new'}) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => LibraryScreen(cat: cat, type: type, title: title, sort: sort, standalone: true)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text.rich(TextSpan(children: [
          TextSpan(text: 'CODE', style: TextStyle(fontWeight: FontWeight.w900)),
          TextSpan(text: 'PLUS', style: TextStyle(fontWeight: FontWeight.w900, color: C.lime)),
          TextSpan(text: '  Sách', style: TextStyle(fontWeight: FontWeight.w500, color: Color(0xFFCFE0FF))),
        ])),
        actions: [
          IconButton(icon: const Icon(Icons.search_rounded), tooltip: 'Tìm sách', onPressed: widget.onOpenLibrary),
        ],
      ),
      body: FutureBuilder<HomeData>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorRetry(message: snap.error.toString(), onRetry: _reload);
          }
          final d = snap.data!;
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _Hero(slides: d.slides, featured: d.featured, onFeatured: _open, onShop: () => _list()),
                if (d.cats.isNotEmpty) ...[
                  const SectionTitle('Chuyên mục'),
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: d.cats.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => ActionChip(
                        label: Text('${d.cats[i].name} (${d.cats[i].count})'),
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: C.line),
                        onPressed: () => _list(cat: d.cats[i].id, title: d.cats[i].name),
                      ),
                    ),
                  ),
                ],
                for (final s in d.sections) ...[
                  SectionTitle(s.title,
                      onMore: () => _list(
                            type: s.key == 'combo' ? 'combo' : (s.key == 'new' ? 'book' : ''),
                            sort: s.key == 'hot' ? 'popular' : 'new',
                            title: s.title,
                          )),
                  SizedBox(
                    height: 300,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: s.items.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, i) => SizedBox(width: 150, child: BookTile(b: s.items[i], onTap: () => _open(s.items[i]))),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Hero extends StatefulWidget {
  final List<Slide> slides;
  final BookCard? featured;
  final void Function(BookCard) onFeatured;
  final VoidCallback onShop;
  const _Hero({required this.slides, required this.featured, required this.onFeatured, required this.onShop});
  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  int page = 0;
  @override
  Widget build(BuildContext context) {
    final slides = widget.slides.isNotEmpty
        ? widget.slides
        : [Slide('Sách lập trình thi đấu', 'Nhận PDF ngay sau khi quét QR', 'Đọc thử miễn phí trước khi mua. Cập nhật bản mới miễn phí.', '', '')];
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [C.navy, C.blue]),
      ),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: 150,
          child: PageView.builder(
            itemCount: slides.length,
            onPageChanged: (i) => setState(() => page = i),
            itemBuilder: (_, i) {
              final s = slides[i];
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (s.badge.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(20)),
                    child: Text(s.badge, style: const TextStyle(color: C.yellow, fontWeight: FontWeight.w700, fontSize: 12)),
                  ),
                const SizedBox(height: 8),
                Text(s.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800, height: 1.2)),
                const SizedBox(height: 6),
                Text(s.desc, maxLines: 3, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFFD6E4FF), fontSize: 13.5, height: 1.35)),
              ]);
            },
          ),
        ),
        if (slides.length > 1)
          Row(children: [
            for (var i = 0; i < slides.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.only(right: 5),
                width: i == page ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(color: i == page ? C.yellow : Colors.white38, borderRadius: BorderRadius.circular(3)),
              ),
          ]),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: C.yellow, foregroundColor: C.navy),
              onPressed: widget.onShop,
              icon: const Icon(Icons.menu_book_rounded),
              label: const Text('Xem thư viện sách'),
            ),
          ),
          if (widget.featured != null) ...[
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70)),
                onPressed: () => widget.onFeatured(widget.featured!),
                child: const Text('Sách nổi bật'),
              ),
            ),
          ],
        ]),
      ]),
    );
  }
}
