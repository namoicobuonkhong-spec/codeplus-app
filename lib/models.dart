int? _int(dynamic v) => v == null ? null : (v is num ? v.toInt() : int.tryParse(v.toString()));
String _str(dynamic v) => v == null ? '' : v.toString();

class BookCard {
  final int id;
  final String title;
  final String cover;
  final String thumb;
  final int? price;
  final int? old;
  final String badge;
  final int pages;
  final int problems;
  final int combo;
  final String cat;

  BookCard({
    required this.id,
    required this.title,
    required this.cover,
    required this.thumb,
    this.price,
    this.old,
    this.badge = '',
    this.pages = 0,
    this.problems = 0,
    this.combo = 0,
    this.cat = '',
  });

  factory BookCard.fromJson(Map<String, dynamic> j) => BookCard(
        id: _int(j['id']) ?? 0,
        title: _str(j['title']),
        cover: _str(j['cover']),
        thumb: _str(j['thumb']).isNotEmpty ? _str(j['thumb']) : _str(j['cover']),
        price: _int(j['price']),
        old: _int(j['old']),
        badge: _str(j['badge']),
        pages: _int(j['pages']) ?? 0,
        problems: _int(j['problems']) ?? 0,
        combo: _int(j['combo']) ?? 0,
        cat: _str(j['cat']),
      );
}

class AudPrice {
  final String aud;
  final String label;
  final int? price;
  final int? old;
  AudPrice(this.aud, this.label, this.price, this.old);
  factory AudPrice.fromJson(Map<String, dynamic> j) =>
      AudPrice(_str(j['aud']), _str(j['label']), _int(j['price']), _int(j['old']));
}

class TocLine {
  final bool sub;
  final String text;
  TocLine(this.sub, this.text);
}

class BookDetail {
  final BookCard card;
  final List<AudPrice> prices;
  final String short;
  final String html;
  final List<String> gallery;
  final List<String> preview;
  final List<TocLine> toc;
  final List<BookCard> items;
  final String author;
  final String level;
  final String sku;
  final String version;
  final String url;

  BookDetail({
    required this.card,
    required this.prices,
    required this.short,
    required this.html,
    required this.gallery,
    required this.preview,
    required this.toc,
    required this.items,
    required this.author,
    required this.level,
    required this.sku,
    required this.version,
    required this.url,
  });

  factory BookDetail.fromJson(Map<String, dynamic> j) => BookDetail(
        card: BookCard.fromJson(j),
        prices: ((j['prices'] as List?) ?? []).map((e) => AudPrice.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        short: _str(j['short']),
        html: _str(j['html']),
        gallery: ((j['gallery'] as List?) ?? []).map((e) => e.toString()).toList(),
        preview: ((j['preview'] as List?) ?? []).map((e) => e.toString()).toList(),
        toc: ((j['toc'] as List?) ?? [])
            .map((e) => TocLine((e as Map)['sub'] == true, _str(e['text'])))
            .toList(),
        items: ((j['items'] as List?) ?? []).map((e) => BookCard.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        author: _str(j['author']),
        level: _str(j['level']),
        sku: _str(j['sku']),
        version: _str(j['version']),
        url: _str(j['url']),
      );
}

class Cat {
  final int id;
  final String name;
  final int parent;
  final int count;
  Cat(this.id, this.name, this.parent, this.count);
  factory Cat.fromJson(Map<String, dynamic> j) =>
      Cat(_int(j['id']) ?? 0, _str(j['name']), _int(j['parent']) ?? 0, _int(j['count']) ?? 0);
}

class Slide {
  final String badge, title, desc, image, link;
  Slide(this.badge, this.title, this.desc, this.image, this.link);
  factory Slide.fromJson(Map<String, dynamic> j) =>
      Slide(_str(j['badge']), _str(j['title']), _str(j['desc']), _str(j['image']), _str(j['link']));
}

class HomeSection {
  final String key;
  final String title;
  final List<BookCard> items;
  HomeSection(this.key, this.title, this.items);
}

class HomeData {
  final List<Slide> slides;
  final BookCard? featured;
  final List<Cat> cats;
  final List<HomeSection> sections;
  HomeData(this.slides, this.featured, this.cats, this.sections);

  factory HomeData.fromJson(Map<String, dynamic> j) => HomeData(
        ((j['slides'] as List?) ?? []).map((e) => Slide.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        j['featured'] is Map ? BookCard.fromJson(Map<String, dynamic>.from(j['featured'] as Map)) : null,
        ((j['cats'] as List?) ?? []).map((e) => Cat.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
        ((j['sections'] as List?) ?? [])
            .map((e) {
              final m = Map<String, dynamic>.from(e as Map);
              return HomeSection(
                _str(m['key']),
                _str(m['title']),
                ((m['items'] as List?) ?? []).map((x) => BookCard.fromJson(Map<String, dynamic>.from(x as Map))).toList(),
              );
            })
            .toList(),
      );
}

class AppConfig {
  final String name, site, hotline, zalo, email, library, contact;
  final List<MapEntry<String, String>> audiences;
  AppConfig({
    required this.name,
    required this.site,
    required this.hotline,
    required this.zalo,
    required this.email,
    required this.library,
    required this.contact,
    required this.audiences,
  });

  factory AppConfig.fromJson(Map<String, dynamic> j) => AppConfig(
        name: _str(j['name']),
        site: _str(j['site']),
        hotline: _str(j['hotline']),
        zalo: _str(j['zalo']),
        email: _str(j['email']),
        library: _str(j['library']),
        contact: _str(j['contact']),
        audiences: ((j['audiences'] as List?) ?? [])
            .map((e) => MapEntry(_str((e as Map)['key']), _str(e['label'])))
            .toList(),
      );

  static AppConfig fallback() => AppConfig(
        name: 'CODEPLUS Sách',
        site: '',
        hotline: '',
        zalo: '',
        email: '',
        library: '',
        contact: '',
        audiences: const [MapEntry('hs', 'Học sinh'), MapEntry('sv', 'Sinh viên'), MapEntry('gv', 'Giáo viên')],
      );
}

class OrderInfo {
  final int order;
  final String key;
  final int total;
  final int discount;
  final List<Map<String, dynamic>> items;
  final bool paid;
  final String status;
  final String payCode;
  final String qr;
  final String bankName, bankAccount, bankOwner;
  final String payUrl;
  final String email;
  final String library;
  final String couponError;

  OrderInfo({
    required this.order,
    required this.key,
    required this.total,
    required this.discount,
    required this.items,
    required this.paid,
    required this.status,
    required this.payCode,
    required this.qr,
    required this.bankName,
    required this.bankAccount,
    required this.bankOwner,
    required this.payUrl,
    required this.email,
    required this.library,
    required this.couponError,
  });

  factory OrderInfo.fromJson(Map<String, dynamic> j) {
    final bank = j['bank'] is Map ? Map<String, dynamic>.from(j['bank'] as Map) : <String, dynamic>{};
    return OrderInfo(
      order: _int(j['order']) ?? 0,
      key: _str(j['key']),
      total: _int(j['total']) ?? 0,
      discount: _int(j['discount']) ?? 0,
      items: ((j['items'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      paid: j['paid'] == true,
      status: _str(j['status']),
      payCode: _str(j['pay_code']),
      qr: _str(j['qr']),
      bankName: _str(bank['name']),
      bankAccount: _str(bank['account']),
      bankOwner: _str(bank['owner']),
      payUrl: _str(j['pay_url']),
      email: _str(j['email']),
      library: _str(j['library']),
      couponError: _str(j['coupon_error']),
    );
  }
}
