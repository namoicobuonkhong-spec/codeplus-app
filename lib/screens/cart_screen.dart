import 'package:flutter/material.dart';

import '../cart.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'book_screen.dart';
import 'checkout_screen.dart';

class CartScreen extends StatelessWidget {
  final VoidCallback onShop;
  const CartScreen({super.key, required this.onShop});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Giỏ hàng')),
      body: AnimatedBuilder(
        animation: Cart.I,
        builder: (context, _) {
          final items = Cart.I.items;
          if (items.isEmpty) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.shopping_cart_outlined, size: 64, color: C.muted),
                const SizedBox(height: 10),
                const Text('Giỏ hàng đang trống', style: TextStyle(color: C.muted, fontSize: 16)),
                const SizedBox(height: 14),
                FilledButton(onPressed: onShop, child: const Text('Xem thư viện sách')),
              ]),
            );
          }
          return Column(children: [
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final it = items[i];
                  return Container(
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                    padding: const EdgeInsets.all(10),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      GestureDetector(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BookScreen(id: it.id))),
                        child: SizedBox(width: 64, child: Cover(url: it.thumb, title: it.title, radius: 6)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(it.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Text('Gói ${it.audLabel} · PDF', style: const TextStyle(color: C.muted, fontSize: 13)),
                          const SizedBox(height: 6),
                          Text(vnd(it.price), style: const TextStyle(color: C.red, fontWeight: FontWeight.w800, fontSize: 16)),
                        ]),
                      ),
                      IconButton(
                        tooltip: 'Bỏ khỏi giỏ',
                        icon: const Icon(Icons.delete_outline_rounded, color: C.muted),
                        onPressed: () => Cart.I.remove(it.id),
                      ),
                    ]),
                  );
                },
              ),
            ),
            SafeArea(
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Row(children: [
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${items.length} sách', style: const TextStyle(color: C.muted)),
                      Text(vnd(Cart.I.total), style: const TextStyle(color: C.red, fontWeight: FontWeight.w900, fontSize: 22)),
                    ]),
                  ),
                  FilledButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CheckoutScreen(items: List.of(items), fromCart: true))),
                    icon: const Icon(Icons.qr_code_2_rounded),
                    label: const Text('Thanh toán'),
                  ),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
