import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../cart.dart';
import '../config.dart';
import '../format.dart';
import '../main.dart' show appConfig;
import '../theme.dart';
import 'payment_screen.dart';

/// "Của tôi": đơn đã đặt trên máy này, tủ sách, liên hệ hỗ trợ.
class MeScreen extends StatelessWidget {
  const MeScreen({super.key});

  void _open(String url) {
    if (url.isEmpty) return;
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Future<void> _openOrder(BuildContext context, Map<String, dynamic> o) async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      final info = await Api.I.order((o['id'] as num).toInt(), o['key'].toString());
      nav.push(MaterialPageRoute(builder: (_) => PaymentScreen(info: info)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    final cfg = appConfig;
    final lib = cfg.library.isNotEmpty ? cfg.library : '$kSite/tu-sach/';
    return Scaffold(
      appBar: AppBar(title: const Text('Của tôi')),
      body: AnimatedBuilder(
        animation: Cart.I,
        builder: (context, _) => ListView(padding: const EdgeInsets.all(12), children: [
          _card([
            ListTile(
              leading: const CircleAvatar(backgroundColor: C.navy, child: Icon(Icons.person_rounded, color: Colors.white)),
              title: Text(Cart.I.name.isEmpty ? 'Khách' : Cart.I.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(Cart.I.email.isEmpty ? 'Thông tin lưu khi bạn đặt sách' : Cart.I.email),
            ),
            ListTile(
              leading: const Icon(Icons.local_library_rounded, color: C.blue),
              title: const Text('Tủ sách – tải lại PDF đã mua'),
              trailing: const Icon(Icons.open_in_new_rounded, size: 18),
              onTap: () => _open(lib),
            ),
          ]),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Text('Đơn đã đặt', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.navy)),
          ),
          if (Cart.I.orders.isEmpty)
            _card([const ListTile(title: Text('Chưa có đơn nào trên máy này.', style: TextStyle(color: C.muted)))])
          else
            _card([
              for (final o in Cart.I.orders)
                ListTile(
                  leading: const Icon(Icons.receipt_long_rounded, color: C.blue),
                  title: Text('#${o['id']} · ${vnd((o['total'] as num?)?.toInt())}', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(o['title']?.toString() ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _openOrder(context, o),
                ),
            ]),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 16, 4, 8),
            child: Text('Hỗ trợ', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.navy)),
          ),
          _card([
            if (cfg.hotline.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.phone_rounded, color: C.ok),
                title: Text('Gọi ${cfg.hotline}'),
                onTap: () => _open('tel:${cfg.hotline.replaceAll(RegExp(r'[^0-9+]'), '')}'),
              ),
            if (cfg.zalo.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.chat_rounded, color: C.blue),
                title: Text('Zalo ${cfg.zalo}'),
                onTap: () => _open('https://zalo.me/${cfg.zalo.replaceAll(RegExp(r'[^0-9]'), '')}'),
              ),
            if (cfg.email.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.mail_rounded, color: C.red),
                title: Text(cfg.email),
                onTap: () => _open('mailto:${cfg.email}'),
              ),
            ListTile(
              leading: const Icon(Icons.language_rounded, color: C.navy),
              title: const Text('Mở website sach.codeplus.vn'),
              onTap: () => _open(kSite),
            ),
          ]),
          const SizedBox(height: 16),
          const Center(child: Text('CodePlus Sách · phiên bản $kAppVersion', style: TextStyle(color: C.muted, fontSize: 12))),
        ]),
      ),
    );
  }

  Widget _card(List<Widget> c) => Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
        child: Column(children: c),
      );
}
