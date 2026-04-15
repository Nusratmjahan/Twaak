class Budget {
  static const double lowMax = 1000.0; // < 1000
  static const double midMin = 1000.0; // >= 1000
  static const double midMax = 1500.0; // <= 1500
  static const double highMin = 1500.0; // > 1500

  static bool isLow(double? price, String? currency) {
    if (price == null) return false;
    if (!_isBDT(currency)) return false; // exclude non-BDT for now
    return price < lowMax;
  }

  static bool isMid(double? price, String? currency) {
    if (price == null) return false;
    if (!_isBDT(currency)) return false; // exclude non-BDT for now
    return price >= midMin && price <= midMax;
  }

  static bool isHigh(double? price, String? currency) {
    if (price == null) return false;
    if (!_isBDT(currency)) return false; // exclude non-BDT for now
    return price > midMax; // strictly greater than 1500
  }

  static bool _isBDT(String? currency) {
    if (currency == null) return false;
    final c = currency.toUpperCase();
    return c == 'BDT' || c == 'TK' || c == '৳';
  }
}
