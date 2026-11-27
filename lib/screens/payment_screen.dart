import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../format.dart';
import '../models.dart';
import '../theme.dart';

/// Màn hình QR: hiện mã, thông tin chuyển khoản, tự kiểm tra 5 giây/lần đến khi đơn được xác nhận.
class PaymentScreen extends StatefulWidget {
  final OrderInfo info;
  const PaymentScreen({super.key, required this.info});
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> with WidgetsBindingObserver {
  late OrderInfo o = widget.info;
  Timer? _t;
  int _ticks = 0;
  bool checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!o.paid) _t = Timer.periodic(const Duration(seconds: 5), (_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _t?.cancel();
    super.dispose();
  }

  // Quay lại app sau khi chuyển khoản bằng app ngân hàng → kiểm tra ngay.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && !o.paid) _check();
  }

  Future<void> _check({bool manual = false}) async {
    if (checking || o.paid) return;
    _ticks++;
    if (!manual && _ticks > 360) {
      _t?.cancel(); // sau 30 phút ngừng tự kiểm tra
      return;
    }
    checking = true;
    if (manual) setState(() {});
    try {
      final n = await Api.I.order(o.order, o.key);
      if (!mounted) return;
      setState(() => o = n);
      if (n.paid) _t?.cancel();
    } catch (e) {
      if (manual && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      checking = false;
      if (mounted && manual) setState(() {});
    }
  }

  void _copy(String label, String v) {
    Clipboard.setData(ClipboardData(text: v));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('Đã chép $label: $v'), duration: const Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Đơn #${o.order}')),
      body: o.paid ? _done() : _pay(),
    );
  }

  Widget _pay() {
    return ListView(padding: const EdgeInsets.all(16), children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          const Text('Quét mã bằng app ngân hàng', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.navy)),
          const SizedBox(height: 4),
          const Text('Số tiền và nội dung đã điền sẵn', style: TextStyle(color: C.muted)),
          const SizedBox(height: 12),
          if (o.qr.isNotEmpty)
            AspectRatio(
              aspectRatio: 1,
              child: CachedNetworkImage(
                imageUrl: o.qr,
                fit: BoxFit.contain,
                placeholder: (_, __) => const Center(child: CircularProgressIndicator()),
                errorWidget: (_, __, ___) => const Center(child: Text('Không tải được QR – chuyển khoản theo thông tin bên dưới')),
              ),
            ),
          const SizedBox(height: 8),
          Text(vnd(o.total), style: const TextStyle(color: C.red, fontWeight: FontWeight.w900, fontSize: 28)),
          if (o.discount > 0) Text('Đã giảm ${vnd(o.discount)}', style: const TextStyle(color: C.ok, fontWeight: FontWeight.w600)),
        ]),
      ),
      const SizedBox(height: 12),
      Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Column(children: [
          if (o.bankName.isNotEmpty) _row('Ngân hàng', o.bankName),
          if (o.bankAccount.isNotEmpty) _row('Số tài khoản', o.bankAccount, copy: true),
          if (o.bankOwner.isNotEmpty) _row('Chủ tài khoản', o.bankOwner),
          _row('Số tiền', '${o.total}', shown: vnd(o.total), copy: true),
          _row('Nội dung CK', o.payCode, copy: true, strong: true),
        ]),
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(12)),
        child: const Text('Ghi đúng NỘI DUNG chuyển khoản để hệ thống tự xác nhận. Sách được gửi qua email ngay khi nhận tiền.',
            style: TextStyle(height: 1.4)),
      ),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        const SizedBox(width: 10),
        Text(checking ? 'Đang kiểm tra…' : 'Đang chờ thanh toán…', style: const TextStyle(color: C.muted)),
      ]),
      const SizedBox(height: 12),
      OutlinedButton(onPressed: () => _check(manual: true), child: const Text('Tôi đã chuyển khoản – kiểm tra ngay')),
      if (o.payUrl.isNotEmpty)
        TextButton(
          onPressed: () => launchUrl(Uri.parse(o.payUrl), mode: LaunchMode.externalApplication),
          child: const Text('Mở trang thanh toán trên web'),
        ),
    ]);
  }

  Widget _row(String k, String v, {String? shown, bool copy = false, bool strong = false}) => ListTile(
        dense: true,
        title: Text(k, style: const TextStyle(color: C.muted, fontSize: 13)),
        subtitle: Text(shown ?? v,
            style: TextStyle(fontSize: 16, fontWeight: strong ? FontWeight.w900 : FontWeight.w700, color: strong ? C.blue : C.ink)),
        trailing: copy ? IconButton(icon: const Icon(Icons.copy_rounded), tooltip: 'Chép', onPressed: () => _copy(k.toLowerCase(), v)) : null,
      );

  Widget _done() {
    return ListView(padding: const EdgeInsets.all(24), children: [
      const SizedBox(height: 24),
      const Icon(Icons.check_circle_rounded, color: C.ok, size: 96),
      const SizedBox(height: 12),
      const Text('Thanh toán thành công!', textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: C.navy)),
      const SizedBox(height: 10),
      Text(
        o.email.isNotEmpty ? 'Link tải sách đã gửi tới\n${o.email}\n(nhớ xem cả mục Spam / Quảng cáo)' : 'Link tải sách đã được gửi qua email.',
        textAlign: TextAlign.center,
        style: const TextStyle(height: 1.5, fontSize: 15),
      ),
      const SizedBox(height: 16),
      for (final it in o.items)
        ListTile(
          leading: const Icon(Icons.picture_as_pdf_rounded, color: C.red),
          title: Text(it['title']?.toString() ?? ''),
        ),
      const SizedBox(height: 16),
      if (o.library.isNotEmpty)
        FilledButton.icon(
          onPressed: () => launchUrl(Uri.parse(o.library), mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.download_rounded),
          label: const Text('Mở tủ sách của tôi'),
        ),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: () => Navigator.popUntil(context, (r) => r.isFirst), child: const Text('Về trang chủ')),
    ]);
  }
}
