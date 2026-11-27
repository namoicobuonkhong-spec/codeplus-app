import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CartItem {
  final int id;
  final String title;
  final String thumb;
  final String aud;
  final String audLabel;
  final int price;
  CartItem({
    required this.id,
    required this.title,
    required this.thumb,
    required this.aud,
    required this.audLabel,
    required this.price,
  });

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'thumb': thumb, 'aud': aud, 'audLabel': audLabel, 'price': price};

  factory CartItem.fromJson(Map<String, dynamic> j) => CartItem(
        id: (j['id'] as num).toInt(),
        title: j['title']?.toString() ?? '',
        thumb: j['thumb']?.toString() ?? '',
        aud: j['aud']?.toString() ?? 'hs',
        audLabel: j['audLabel']?.toString() ?? '',
        price: (j['price'] as num?)?.toInt() ?? 0,
      );
}

/// Giỏ hàng (mỗi sách 1 bản – sách PDF) + thông tin người mua, lưu trên máy.
class Cart extends ChangeNotifier {
  Cart._();
  static final Cart I = Cart._();

  final List<CartItem> items = [];
  String name = '', email = '', phone = '';
  String aud = 'hs'; // đối tượng chọn gần nhất
  final List<Map<String, dynamic>> orders = []; // đơn đã tạo (để xem lại / kiểm tra thanh toán)

  int get count => items.length;
  int get total => items.fold(0, (s, e) => s + e.price);
  bool has(int id) => items.any((e) => e.id == id);

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    try {
      final raw = p.getString('cart');
      if (raw != null) {
        items
          ..clear()
          ..addAll((jsonDecode(raw) as List).map((e) => CartItem.fromJson(Map<String, dynamic>.from(e as Map))));
      }
      final o = p.getString('orders');
      if (o != null) {
        orders
          ..clear()
          ..addAll((jsonDecode(o) as List).map((e) => Map<String, dynamic>.from(e as Map)));
      }
    } catch (_) {}
    name = p.getString('name') ?? '';
    email = p.getString('email') ?? '';
    phone = p.getString('phone') ?? '';
    aud = p.getString('aud') ?? 'hs';
    notifyListeners();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('cart', jsonEncode(items.map((e) => e.toJson()).toList()));
    await p.setString('orders', jsonEncode(orders));
    await p.setString('name', name);
    await p.setString('email', email);
    await p.setString('phone', phone);
    await p.setString('aud', aud);
  }

  void add(CartItem it) {
    items.removeWhere((e) => e.id == it.id);
    items.add(it);
    aud = it.aud;
    notifyListeners();
    _save();
  }

  void remove(int id) {
    items.removeWhere((e) => e.id == id);
    notifyListeners();
    _save();
  }

  void clear() {
    items.clear();
    notifyListeners();
    _save();
  }

  void setBuyer(String n, String e, String ph) {
    name = n;
    email = e;
    phone = ph;
    _save();
  }

  void addOrder(int id, String key, int total, String title) {
    orders.removeWhere((o) => o['id'] == id);
    orders.insert(0, {'id': id, 'key': key, 'total': total, 'title': title, 'time': DateTime.now().toIso8601String()});
    if (orders.length > 30) orders.removeRange(30, orders.length);
    notifyListeners();
    _save();
  }
}
