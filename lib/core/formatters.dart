import 'package:intl/intl.dart';

abstract final class AppFormatters {
  static final _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );
  static final _compactCurrency = NumberFormat.compactCurrency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 1,
  );
  static final _date = DateFormat('d MMM yyyy');
  static final _shortDate = DateFormat('d MMM');
  static final _monthYear = DateFormat('MMM yyyy');

  static String currencyFromPaise(int paise) => _currency.format(paise / 100);

  static String compactCurrencyFromPaise(int paise) =>
      _compactCurrency.format(paise / 100);

  static String date(DateTime value) => _date.format(value);

  static String shortDate(DateTime value) => _shortDate.format(value);

  static String monthYear(DateTime value) => _monthYear.format(value);
}
