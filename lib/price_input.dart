int? parsePriceInput(String raw) {
  final text = raw.trim().replaceAll('\u00a0', ' ').replaceAll('\u202f', ' ');
  if (text.isEmpty) return null;
  if (!RegExp(r'^(?:\d+|\d{1,3}(?: \d{3})+)$').hasMatch(text)) {
    throw const FormatException(
        'Qiyməti tam manatla yaz. Nümunə 1200 və ya 1 200.');
  }
  final value = int.tryParse(text.replaceAll(' ', ''));
  if (value == null) throw const FormatException('Qiymət çox böyükdür.');
  return value;
}

String? priceRangeError(String minimum, String maximum) {
  try {
    final low = parsePriceInput(minimum), high = parsePriceInput(maximum);
    if (low != null && high != null && low > high)
      return 'Minimum qiymət maksimumdan böyük ola bilməz.';
    return null;
  } on FormatException catch (error) {
    return error.message;
  }
}
