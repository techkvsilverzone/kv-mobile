import 'package:flutter_test/flutter_test.dart';
import 'package:kv_silver_mobile/core/bill/print_pdf.dart';

void main() {
  const pageW = 547.0, pageH = 794.0; // A4 points less 24 pt margins

  test('a bill that already fits prints full width on one page', () {
    expect(onePageScale(1600, 2000, pageW, pageH), 1);
  });

  test('a slightly tall bill shrinks onto one page', () {
    final s = onePageScale(1600, 3000, pageW, pageH)!;
    expect(s, closeTo((pageH / pageW) / (3000 / 1600), 1e-9));
    expect(s, greaterThanOrEqualTo(minFitScale));
  });

  test('a very long bill is split over pages instead of shrinking unreadably', () {
    expect(onePageScale(1600, 6000, pageW, pageH), isNull);
  });
}
