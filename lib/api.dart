import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'config.dart';
import 'models.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  @override
  String toString() => message;
}

/// Gọi API của web. Dùng ?rest_route= để chạy được với mọi kiểu đường dẫn của WordPress.
class Api {
  Api._();
  static final Api I = Api._();
  final http.Client _c = http.Client();

  Uri _u(String route, [Map<String, String>? q]) {
    final params = <String, String>{'rest_route': '/codeplus/v1/app/$route'};
    if (q != null) params.addAll(q);
    return Uri.parse('$kSite/').replace(queryParameters: params);
  }

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'User-Agent': 'CodePlusSachApp/$kAppVersion (${Platform.operatingSystem})',
      };

  dynamic _decode(http.Response r) {
    dynamic body;
    try {
      body = jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      throw ApiException('Máy chủ trả dữ liệu lạ (mã ${r.statusCode}). Thử lại sau.');
    }
    if (r.statusCode >= 400) {
      final msg = body is Map && body['message'] != null ? body['message'].toString() : 'Lỗi máy chủ (${r.statusCode}).';
      throw ApiException(msg);
    }
    return body;
  }

  Future<dynamic> _get(String route, [Map<String, String>? q]) async {
    try {
      final r = await _c.get(_u(route, q), headers: _headers).timeout(const Duration(seconds: 25));
      return _decode(r);
    } on SocketException {
      throw ApiException('Không có kết nối mạng.');
    } on TimeoutException {
      throw ApiException('Mạng chậm, thử lại nhé.');
    } on http.ClientException {
      throw ApiException('Không kết nối được tới máy chủ.');
    }
  }

  Future<dynamic> _post(String route, Map<String, dynamic> body) async {
    try {
      final r = await _c
          .post(_u(route), headers: {..._headers, 'Content-Type': 'application/json; charset=utf-8'}, body: jsonEncode(body))
          .timeout(const Duration(seconds: 40));
      return _decode(r);
    } on SocketException {
      throw ApiException('Không có kết nối mạng.');
    } on TimeoutException {
      throw ApiException('Mạng chậm, thử lại nhé.');
    } on http.ClientException {
      throw ApiException('Không kết nối được tới máy chủ.');
    }
  }

  Future<AppConfig> config() async => AppConfig.fromJson(Map<String, dynamic>.from(await _get('config') as Map));

  Future<HomeData> home() async => HomeData.fromJson(Map<String, dynamic>.from(await _get('home') as Map));

  Future<List<Cat>> cats() async =>
      ((await _get('cats')) as List).map((e) => Cat.fromJson(Map<String, dynamic>.from(e as Map))).toList();

  Future<({List<BookCard> items, int pages, int total})> books({
    String q = '',
    int cat = 0,
    String type = '',
    String sort = 'new',
    int page = 1,
  }) async {
    final m = Map<String, dynamic>.from(await _get('books', {
      if (q.isNotEmpty) 'q': q,
      if (cat > 0) 'cat': '$cat',
      if (type.isNotEmpty) 'type': type,
      'sort': sort,
      'page': '$page',
      'per_page': '20',
    }) as Map);
    return (
      items: ((m['items'] as List?) ?? []).map((e) => BookCard.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      pages: (m['pages'] as num?)?.toInt() ?? 1,
      total: (m['total'] as num?)?.toInt() ?? 0,
    );
  }

  Future<BookDetail> book(int id) async => BookDetail.fromJson(Map<String, dynamic>.from(await _get('book/$id') as Map));

  Future<OrderInfo> createOrder({
    required List<Map<String, dynamic>> items,
    required String name,
    required String email,
    required String phone,
    String coupon = '',
  }) async =>
      OrderInfo.fromJson(Map<String, dynamic>.from(await _post('order', {
        'items': items,
        'name': name,
        'email': email,
        'phone': phone,
        'coupon': coupon,
      }) as Map));

  Future<OrderInfo> order(int id, String key) async =>
      OrderInfo.fromJson(Map<String, dynamic>.from(await _get('order', {'order': '$id', 'key': key}) as Map));
}
