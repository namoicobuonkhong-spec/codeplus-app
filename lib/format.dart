/// 99000 → "99.000đ"
String vnd(num? v) {
  if (v == null) return 'Sắp phát hành';
  final s = v.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '${b}đ';
}
