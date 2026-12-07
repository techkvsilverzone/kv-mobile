import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kv_silver_mobile/core/api/api_client.dart';
import 'package:kv_silver_mobile/features/catalog/data/catalog_repository.dart';

class _Api extends ApiClient {
  _Api(this.body) : super(Dio());
  final Object body;
  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async => body;
}

void main() {
  test("today's rates carry updatedAt when the API sends it, null when it doesn't", () async {
    final rates = await CatalogRepository(_Api([
      {'id': '1', 'rateDate': '2026-12-07', 'purity': '999', 'ratePerGram': 112, 'ratePerKg': 112000, 'updatedAt': '2026-12-07T04:35:00.000Z'},
      {'id': '2', 'rateDate': '2026-12-07', 'purity': '999', 'ratePerGram': 112, 'ratePerKg': 112000},
    ])).fetchSilverRates();
    expect(rates[0].updatedAt, DateTime.utc(2026, 12, 7, 4, 35));
    expect(rates[0].date, '2026-12-07');
    expect(rates[1].updatedAt, isNull);
  });
}
