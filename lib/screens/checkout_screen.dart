import 'package:flutter/material.dart';

import '../api.dart';
import '../cart.dart';
import '../format.dart';
import '../theme.dart';
import 'payment_screen.dart';

class CheckoutScreen extends StatefulWidget {
  final List<CartItem> items;
  final bool fromCart;
  const CheckoutScreen({super.key, required this.items, this.fromCart = false});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: Cart.I.name);
  late final _email = TextEditingController(text: Cart.I.email);
  late final _phone = TextEditingController(text: Cart.I.phone);
  final _coupon = TextEditingController();
  bool busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _coupon.dispose();
    super.dispose();
  }

  int get total => widget.items.fold(0, (s, e) => s + e.price);

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => busy = true);
    Cart.I.setBuyer(_name.text.trim(), _email.text.trim(), _phone.text.trim());
    try {
      final o = await Api.I.createOrder(
        items: widget.items.map((e) => {'id': e.id, 'aud': e.aud}).toList(),
        name: _name.text.trim(),
        email: _email.text.trim(),
        phone: _phone.text.trim(),
        coupon: _coupon.text.trim(),
      );
      if (!mounted) return;
      Cart.I.addOrder(o.order, o.key, o.total, widget.items.map((e) => e.title).join(', '));
      if (widget.fromCart) Cart.I.clear();
      if (o.couponError.isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Mã giảm giá: ${o.couponError}')));
      }
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => PaymentScreen(info: o)));
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Có lỗi: $e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Thông tin nhận sách')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: Column(children: [
              for (final it in widget.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Text('${it.title}\n${it.audLabel} · PDF', style: const TextStyle(height: 1.35))),
                    const SizedBox(width: 8),
                    Text(vnd(it.price), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                ),
              const Divider(height: 18),
              Row(children: [
                const Expanded(child: Text('Tổng cộng', style: TextStyle(fontWeight: FontWeight.w700))),
                Text(vnd(total), style: const TextStyle(color: C.red, fontWeight: FontWeight.w900, fontSize: 20)),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Họ và tên', prefixIcon: Icon(Icons.person_outline_rounded)),
            validator: (v) => (v ?? '').trim().length < 2 ? 'Nhập họ tên' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Email nhận sách', prefixIcon: Icon(Icons.mail_outline_rounded), helperText: 'Link tải PDF gửi về email này'),
            validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch((v ?? '').trim()) ? null : 'Email chưa đúng',
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Số điện thoại / Zalo (không bắt buộc)', prefixIcon: Icon(Icons.phone_outlined)),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _coupon,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Mã giảm giá (nếu có)', prefixIcon: Icon(Icons.local_offer_outlined)),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: busy ? null : _submit,
            icon: busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                : const Icon(Icons.qr_code_2_rounded),
            label: Text(busy ? 'Đang tạo đơn…' : 'Tạo mã QR thanh toán'),
          ),
          const SizedBox(height: 10),
          const Text('Sau khi chuyển khoản, hệ thống tự xác nhận trong vài giây và gửi link tải PDF qua email.',
              textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 13)),
        ]),
      ),
    );
  }
}
