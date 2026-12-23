import 'package:flutter_test/flutter_test.dart';
import 'package:kv_silver_mobile/core/validation/buyer_tax_id.dart';

void main() {
  test('PAN or GSTIN is optional below ₹50,000 and required above', () {
    expect(buyerTaxIdErrors(company: false, pan: '', gstin: '', companyName: '', required: false), isEmpty);
    expect(buyerTaxIdErrors(company: false, pan: '', gstin: '', companyName: '', required: true), contains('pan'));
    expect(buyerTaxIdErrors(company: true, pan: '', gstin: '', companyName: '', required: true).keys, containsAll(['gstin', 'company']));
  });

  test('accepts lower case and spaces, rejects a bad shape', () {
    expect(buyerTaxIdErrors(company: false, pan: 'abcde 1234f', gstin: '', companyName: '', required: true), isEmpty);
    expect(buyerTaxIdErrors(company: true, pan: '', gstin: '33ABCDE1234F1Z5', companyName: 'KV Traders', required: true), isEmpty);
    expect(buyerTaxIdErrors(company: true, pan: '', gstin: '33ABCDE1234F1Z', companyName: 'KV Traders', required: true), contains('gstin'));
    expect(cleanTaxId('abcde 1234f'), 'ABCDE1234F');
  });
}
