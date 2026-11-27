import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'book_screen.dart';

class LibraryScreen extends StatefulWidget {
  final int cat;
  final String type;
  final String title;
  final String sort;
  final bool standalone;
  const LibraryScreen({super.key, this.cat = 0, this.type = '', this.title = 'Thư viện sách', this.sort = 'new', this.standalone = false});
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _q = TextEditingController();
  final _scroll = ScrollController();
  Timer? _deb;
  late int cat = widget.cat;
  late String type = widget.type;
  late String sort = widget.sort;
  List<Cat> cats = [];
  List<BookCard> items = [];
  int page = 1, pages = 1, total = 0;
  bool loading = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
    Api.I.cats().then((c) {
      if (mounted) setState(() => cats = c);
    }).catchError((_) {});
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400 && !loading && page < pages) {
        page++;
        _load();
      }
    });
  }

  @override
  void dispose() {
    _deb?.cancel();
    _q.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      page = 1;
      items = [];
    }
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await Api.I.books(q: _q.text.trim(), cat: cat, type: type, sort: sort, page: page);
      if (!mounted) return;
      setState(() {
        items = [...items, ...r.items];
        pages = r.pages;
        total = r.total;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (e) {
      if (mounted) setState(() => error = 'Có lỗi: $e');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _onQuery(String _) {
    setState(() {});
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 450), () => _load(reset: true));
  }

  Future<void> _pickCat() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final roots = cats.where((c) => c.parent == 0).toList();
        List<Widget> tree(Cat c, int depth) => [
              ListTile(
                contentPadding: EdgeInsets.only(left: 16.0 + depth * 18, right: 16),
                title: Text(c.name, style: TextStyle(fontWeight: depth == 0 ? FontWeight.w700 : FontWeight.w400)),
                trailing: Text('${c.count}', style: const TextStyle(color: C.muted)),
                selected: c.id == cat,
                onTap: () => Navigator.pop(ctx, c.id),
              ),
              for (final ch in cats.where((x) => x.parent == c.id)) ...tree(ch, depth + 1),
            ];
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * .7,
            child: ListView(children: [
              ListTile(title: const Text('Tất cả chuyên mục', style: TextStyle(fontWeight: FontWeight.w700)), selected: cat == 0, onTap: () => Navigator.pop(ctx, 0)),
              for (final r in roots) ...tree(r, 0),
            ]),
          ),
        );
      },
    );
    if (picked != null && picked != cat) {
      setState(() => cat = picked);
      _load(reset: true);
    }
  }

  String get catName => cat == 0 ? 'Chuyên mục' : cats.firstWhere((c) => c.id == cat, orElse: () => Cat(0, 'Chuyên mục', 0, 0)).name;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final cols = w >= 900 ? 5 : (w >= 600 ? 4 : 2);
    return Scaffold(
      appBar: AppBar(title: Text(widget.standalone ? widget.title : 'Thư viện sách')),
      body: Column(children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(children: [
            TextField(
              controller: _q,
              onChanged: _onQuery,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(reset: true),
              decoration: InputDecoration(
                hintText: 'Tìm tên sách, chủ đề…',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _q.text.isEmpty
                    ? null
                    : IconButton(icon: const Icon(Icons.close_rounded), onPressed: () {
                        _q.clear();
                        _load(reset: true);
                      }),
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                FilterChip(
                  label: Text(catName),
                  avatar: const Icon(Icons.category_outlined, size: 18),
                  selected: cat != 0,
                  onSelected: (_) => _pickCat(),
                ),
                const SizedBox(width: 8),
                for (final t in const [('', 'Tất cả'), ('book', 'Sách lẻ'), ('combo', 'Combo')]) ...[
                  ChoiceChip(
                    label: Text(t.$2),
                    selected: type == t.$1,
                    onSelected: (_) {
                      setState(() => type = t.$1);
                      _load(reset: true);
                    },
                  ),
                  const SizedBox(width: 6),
                ],
                PopupMenuButton<String>(
                  initialValue: sort,
                  onSelected: (v) {
                    setState(() => sort = v);
                    _load(reset: true);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'new', child: Text('Mới nhất')),
                    PopupMenuItem(value: 'popular', child: Text('Xem nhiều')),
                    PopupMenuItem(value: 'price_asc', child: Text('Giá thấp → cao')),
                    PopupMenuItem(value: 'price_desc', child: Text('Giá cao → thấp')),
                  ],
                  child: const Chip(avatar: Icon(Icons.sort_rounded, size: 18), label: Text('Sắp xếp')),
                ),
              ]),
            ),
          ]),
        ),
        Expanded(
          child: error != null && items.isEmpty
              ? ErrorRetry(message: error!, onRetry: () => _load(reset: true))
              : (items.isEmpty && loading)
                  ? const Center(child: CircularProgressIndicator())
                  : items.isEmpty
                      ? const Center(child: Text('Không tìm thấy sách phù hợp.', style: TextStyle(color: C.muted)))
                      : RefreshIndicator(
                          onRefresh: () => _load(reset: true),
                          child: GridView.builder(
                            controller: _scroll,
                            padding: const EdgeInsets.all(12),
                            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: cols,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: .5,
                            ),
                            itemCount: items.length + (page < pages ? 1 : 0),
                            itemBuilder: (_, i) {
                              if (i >= items.length) return const Center(child: CircularProgressIndicator());
                              final b = items[i];
                              return BookTile(
                                b: b,
                                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BookScreen(id: b.id, preview: b))),
                              );
                            },
                          ),
                        ),
        ),
      ]),
    );
  }
}
