import 'package:flutter_test/flutter_test.dart';
import 'package:kv_silver_mobile/core/pricing/pricing.dart';
import 'package:kv_silver_mobile/features/rates/rates_update.dart';

MetalRate _r(String purity, double g, String date, [DateTime? updatedAt]) =>
    MetalRate(id: purity, date: date, ratePerGram: g, ratePerKg: g * 1000, purity: purity, updatedAt: updatedAt);

void main() {
  // 7 Dec 2026, 11:00 IST.
  final now = DateTime.utc(2026, 12, 7, 5, 30);

  test('IST day, including the hours after UTC midnight', () {
    expect(istDay(DateTime.utc(2026, 12, 6, 19)), '2026-12-07');
    expect(rateDay(_r('999', 1, '2026-12-06T18:30:00.000Z')), '2026-12-07');
  });

  test('uses the latest updatedAt of today and shows its IST time', () {
    final u = ratesUpdateFor([
      _r('999', 112, '2026-12-07', DateTime.utc(2026, 12, 7, 4, 35)),
      _r('916', 7350, '2026-12-07', DateTime.utc(2026, 12, 7, 3)),
    ], now)!;
    expect(u.title, 'Prices updated today at 10:05 AM');
    expect(u.rates, 'Silver ₹112/g · Gold 22K ₹7,350/g');
    expect(u.key, '2026-12-07T04:35:00.000Z');
  });

  test('without updatedAt (or a 1970 placeholder) falls back to the day, no time', () {
    final u = ratesUpdateFor([_r('999', 112, '2026-12-07', DateTime.utc(1970))], now)!;
    expect(u.title, 'Prices updated today');
    expect(u.key, '2026-12-07');
    expect(u.rates, 'Silver ₹112/g');
  });

  test("nothing for yesterday's rate or no rate", () {
    expect(ratesUpdateFor([_r('999', 112, '2026-12-06', DateTime.utc(2026, 12, 6, 4))], now), isNull);
    expect(ratesUpdateFor(const [], now), isNull);
  });
}
