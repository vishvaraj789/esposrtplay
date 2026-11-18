import 'package:eposrtplay/core/utils/money.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Money.fromRupees', () {
    test('whole and fractional rupees become exact paise', () {
      expect(Money.fromRupees(0).paise, 0);
      expect(Money.fromRupees(100).paise, 10000);
      expect(Money.fromRupees(19.99).paise, 1999); // 19.99 * 100 = 1998.9999999999998
      expect(Money.fromRupees(1.1).paise, 110); // 1.1 * 100 = 110.00000000000001
      expect(Money.fromRupees(0.1 + 0.2).paise, 30); // 0.30000000000000004
    });
    test('non-finite input is treated as zero', () {
      expect(Money.fromRupees(double.nan).paise, 0);
      expect(Money.fromRupees(double.infinity).paise, 0);
    });
  });

  group('Money.formatted (Indian grouping, two decimals)', () {
    test('small amounts', () {
      expect(const Money(0).formatted, '₹0.00');
      expect(const Money(5).formatted, '₹0.05');
      expect(const Money(99).formatted, '₹0.99');
      expect(const Money(99999).formatted, '₹999.99');
    });
    test('thousands, lakhs and crores', () {
      expect(const Money(100000).formatted, '₹1,000.00');
      expect(const Money(12345600).formatted, '₹1,23,456.00');
      expect(const Money(123456789).formatted, '₹12,34,567.89');
      expect(const Money(1000000000).formatted, '₹1,00,00,000.00');
    });
    test('negative amounts', () {
      expect(const Money(-50).formatted, '-₹0.50');
      expect(const Money(-12345600).formatted, '-₹1,23,456.00');
    });
  });

  group('signed and compact', () {
    test('signed', () {
      expect(const Money(50000).formattedSigned, '+₹500.00');
      expect(const Money(-50000).formattedSigned, '-₹500.00');
      expect(const Money(0).formattedSigned, '₹0.00');
    });
    test('compact drops .00 only for whole rupees', () {
      expect(const Money(50000).formattedCompact, '₹500');
      expect(const Money(50050).formattedCompact, '₹500.50');
    });
  });

  test('arithmetic and comparison stay in whole paise', () {
    expect(const Money(10) + const Money(20), const Money(30));
    expect(const Money(30) - const Money(10), const Money(20));
    expect(const Money(10) < const Money(20), isTrue);
    expect(Money.fromRupees(0.1) + Money.fromRupees(0.2), Money.fromRupees(0.3));
  });
}