import 'package:flutter_test/flutter_test.dart';
import 'package:kv_silver_mobile/core/format/amount_in_words.dart';

void main() {
  test('uses Indian grouping: thousand, lakh, crore', () {
    expect(amountInWords(31500), 'Rupees Thirty One Thousand Five Hundred Only');
    expect(amountInWords(104000), 'Rupees One Lakh Four Thousand Only');
    expect(amountInWords(156000), 'Rupees One Lakh Fifty Six Thousand Only');
    expect(amountInWords(12345678), 'Rupees One Crore Twenty Three Lakh Forty Five Thousand Six Hundred Seventy Eight Only');
    expect(amountInWords(1000000000), 'Rupees One Hundred Crore Only');
  });

  test('small amounts, zero and paise', () {
    expect(amountInWords(0), 'Rupees Zero Only');
    expect(amountInWords(7), 'Rupees Seven Only');
    expect(amountInWords(19), 'Rupees Nineteen Only');
    expect(amountInWords(100), 'Rupees One Hundred Only');
    expect(amountInWords(5079.7), 'Rupees Five Thousand Seventy Nine and Seventy Paise Only');
    expect(amountInWords(1279.05), 'Rupees One Thousand Two Hundred Seventy Nine and Five Paise Only');
  });
}
