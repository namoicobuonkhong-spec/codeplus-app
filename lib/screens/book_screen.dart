import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../cart.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'checkout_screen.dart';
import 'preview_screen.dart';

class BookScreen extends StatefulWidget {
  final int id;
  final BookCard? preview;
  const BookScreen({super.key, required this.id, this.preview});
  @override
  State<BookScreen> createState() => _BookScreenState();
}

class _BookScreenState extends State<BookScreen> {
  late Future<BookDetail> _f = Api.I.book(widget.id);
  String aud = Cart.I.aud;
  int img = 0;

  AudPrice? _price(BookDetail d) {
    if (d.prices.isEmpty) return null;
    return d.prices.firstWhere((p) => p.aud == aud, orElse: () => d.prices.first);
  }

  CartItem? _item(BookDetail d) {
    final p = _price(d);
    if (p == null || p.price == null) return null;
    return CartItem(id: d.card.id, title: d.card.title, thumb: d.card.thumb, aud: p.aud, audLabel: p.label, price: p.price!);
  }

  void _addToCart(BookDetail d, {bool buyNow = false}) {
    final it = _item(d);
    if (it == null) return;
    if (buyNow) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => CheckoutScreen(items: [it])));
      return;
    }
    Cart.I.add(it);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Đã thêm "${d.card.title}" (${it.audLabel}) vào giỏ'),
        action: SnackBarAction(label: 'Xem giỏ', onPressed: () => Navigator.popUntil(context, (r) => r.isFirst)),
      ));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<BookDetail>(
      future: _f,
      builder: (context, snap) {
        final d = snap.data;
        return Scaffold(
          appBar: AppBar(
            title: Text(d?.card.title ?? widget.preview?.title ?? 'Chi tiết sách', maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              if (d != null && d.url.isNotEmpty)
                IconButton(
                  tooltip: 'Mở trên web',
                  icon: const Icon(Icons.open_in_browser_rounded),
                  onPressed: () => launchUrl(Uri.parse(d.url), mode: LaunchMode.externalApplication),
                ),
            ],
          ),
          body: snap.connectionState != ConnectionState.done
              ? const Center(child: CircularProgressIndicator())
              : snap.hasError
                  ? ErrorRetry(message: snap.error.toString(), onRetry: () => setState(() => _f = Api.I.book(widget.id)))
                  : _body(d!),
          bottomNavigationBar: d == null ? null : _buyBar(d),
        );
      },
    );
  }

  Widget _buyBar(BookDetail d) {
    final p = _price(d);
    final soon = p == null || p.price == null;
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, -2))]),
        child: Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: soon ? null : () => _addToCart(d),
              icon: const Icon(Icons.add_shopping_cart_rounded),
              label: const Text('Thêm vào giỏ'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: C.yellow, foregroundColor: C.navy),
              onPressed: soon ? null : () => _addToCart(d, buyNow: true),
              child: Text(soon ? 'Sắp phát hành' : 'Mua ngay'),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _body(BookDetail d) {
    final p = _price(d);
    final pics = d.gallery.isNotEmpty ? d.gallery : (d.card.cover.isNotEmpty ? [d.card.cover] : <String>[]);
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        // Ảnh bìa + album
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          child: Column(children: [
            SizedBox(
              height: 320,
              child: pics.isEmpty
                  ? Center(child: SizedBox(width: 220, child: Cover(url: '', title: d.card.title)))
                  : PageView.builder(
                      itemCount: pics.length,
                      onPageChanged: (i) => setState(() => img = i),
                      itemBuilder: (_, i) => GestureDetector(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PreviewScreen(title: d.card.title, images: pics, start: i))),
                        child: CachedNetworkImage(imageUrl: pics[i], fit: BoxFit.contain),
                      ),
                    ),
            ),
            if (pics.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < pics.length; i++)
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      width: i == img ? 16 : 6,
                      height: 6,
                      decoration: BoxDecoration(color: i == img ? C.blue : C.line, borderRadius: BorderRadius.circular(3)),
                    ),
                ]),
              ),
          ]),
        ),
        // Tên, thông tin, giá
        Container(
          color: Colors.white,
          margin: const EdgeInsets.only(top: 1),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 6, children: [
              if (d.level.isNotEmpty) _chip(d.level, const Color(0xFFDBEAFE), C.navy),
              if (d.card.cat.isNotEmpty) _chip(d.card.cat, const Color(0xFFEFF4FA), C.muted),
              if (d.card.combo > 0) _chip('Combo ${d.card.combo} cuốn', C.navy, Colors.white),
            ]),
            const SizedBox(height: 8),
            Text(d.card.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.25, color: C.navy)),
            const SizedBox(height: 6),
            Text(
              [
                if (d.author.isNotEmpty) 'Tác giả: ${d.author}',
                if (d.card.pages > 0) '${d.card.pages} trang',
                if (d.card.problems > 0) '${d.card.problems} bài có lời giải',
                'PDF',
              ].join(' · '),
              style: const TextStyle(color: C.muted, fontSize: 13.5),
            ),
            if (d.sku.isNotEmpty) Text('Mã sách: ${d.sku}', style: const TextStyle(color: C.muted, fontSize: 12.5)),
            const SizedBox(height: 14),
            const Text('Bạn là', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(children: [
              for (final pr in d.prices) ...[
                Expanded(
                  child: _AudButton(
                    label: pr.label,
                    price: pr.price,
                    selected: pr.aud == (p?.aud ?? ''),
                    onTap: () {
                      setState(() => aud = pr.aud);
                      Cart.I.aud = pr.aud;
                    },
                  ),
                ),
                if (pr != d.prices.last) const SizedBox(width: 8),
              ],
            ]),
            const SizedBox(height: 14),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              PriceText(price: p?.price, old: p?.old ?? d.card.old, size: 26),
              const SizedBox(width: 8),
              if (p != null && p.price != null) Text('giá ${p.label}', style: const TextStyle(color: C.muted)),
            ]),
            if (d.short.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(d.short, style: const TextStyle(height: 1.5)),
            ],
            const SizedBox(height: 12),
            const _Promise(),
          ]),
        ),
        // Đọc thử
        if (d.preview.isNotEmpty) ...[
          SectionTitle('Đọc thử ${d.preview.length} trang',
              onMore: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PreviewScreen(title: d.card.title, images: d.preview)))),
          SizedBox(
            height: 210,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: d.preview.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PreviewScreen(title: d.card.title, images: d.preview, start: i))),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    color: Colors.white,
                    width: 148,
                    child: CachedNetworkImage(imageUrl: d.preview[i], fit: BoxFit.cover, alignment: Alignment.topCenter),
                  ),
                ),
              ),
            ),
          ),
        ],
        // Các cuốn trong combo
        if (d.items.isNotEmpty) ...[
          SectionTitle('Gồm ${d.items.length} cuốn'),
          for (final b in d.items)
            ListTile(
              tileColor: Colors.white,
              leading: SizedBox(width: 44, child: Cover(url: b.thumb, title: b.title, radius: 4)),
              title: Text(b.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text([if (b.pages > 0) '${b.pages} trang', if (b.price != null) 'lẻ ${vnd(b.price)}'].join(' · ')),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BookScreen(id: b.id, preview: b))),
            ),
        ],
        // Mục lục
        if (d.toc.isNotEmpty) ...[
          SectionTitle('Mục lục (${d.toc.where((t) => !t.sub).length})'),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final t in d.toc.take(80))
                Padding(
                  padding: EdgeInsets.only(left: t.sub ? 18 : 0, top: t.sub ? 3 : 9, bottom: 2),
                  child: Text(t.text,
                      style: TextStyle(
                        fontSize: t.sub ? 13.5 : 14.5,
                        fontWeight: t.sub ? FontWeight.w400 : FontWeight.w700,
                        color: t.sub ? C.muted : C.ink,
                      )),
                ),
              if (d.toc.length > 80) const Padding(padding: EdgeInsets.only(top: 8), child: Text('…', style: TextStyle(color: C.muted))),
            ]),
          ),
        ],
        // Giới thiệu
        if (d.html.trim().isNotEmpty) ...[
          const SectionTitle('Giới thiệu'),
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(16),
            child: HtmlWidget(
              d.html,
              textStyle: const TextStyle(fontSize: 15, height: 1.55),
              onTapUrl: (u) => launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication),
            ),
          ),
        ],
      ],
    );
  }

  Widget _chip(String t, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 12)),
      );
}

class _AudButton extends StatelessWidget {
  final String label;
  final int? price;
  final bool selected;
  final VoidCallback onTap;
  const _AudButton({required this.label, required this.price, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE8F1FC) : Colors.white,
          border: Border.all(color: selected ? C.blue : C.line, width: selected ? 2 : 1.2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(children: [
          Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: selected ? C.navy : C.ink)),
          const SizedBox(height: 2),
          Text(vnd(price), style: TextStyle(fontSize: 12.5, color: selected ? C.blue : C.muted, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

class _Promise extends StatelessWidget {
  const _Promise();
  @override
  Widget build(BuildContext context) {
    Widget row(IconData i, String t) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(children: [
            Icon(i, size: 18, color: C.ok),
            const SizedBox(width: 8),
            Expanded(child: Text(t, style: const TextStyle(fontSize: 13.5))),
          ]),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      decoration: BoxDecoration(color: const Color(0xFFF2FBF5), borderRadius: BorderRadius.circular(12)),
      child: Column(children: [
        row(Icons.qr_code_2_rounded, 'Quét QR chuyển khoản – nhận PDF ngay qua email'),
        row(Icons.system_update_alt_rounded, 'Cập nhật bản mới miễn phí'),
        row(Icons.verified_user_outlined, 'Sách bản quyền của tác giả'),
      ]),
    );
  }
}
