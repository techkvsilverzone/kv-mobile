import 'package:flutter_test/flutter_test.dart';
import 'package:kv_silver_mobile/core/pricing/pricing.dart';
import 'package:kv_silver_mobile/features/catalog/application/catalog_providers.dart';
import 'package:kv_silver_mobile/features/catalog/data/catalog_repository.dart';
import 'package:kv_silver_mobile/features/home/presentation/home_screen.dart';
import 'package:kv_silver_mobile/features/rates/rates_update.dart';
import 'fixtures.dart';
import 'screenshot.dart';

void main() {
  // Today's rates (IST), saved at 10:05 AM, so the "Prices updated" bar shows.
  final day = istDay(DateTime.now());
  final at = DateTime.parse('${day}T04:35:00Z');
  MetalRate today(MetalRate r) => MetalRate(
      id: r.id, date: day, ratePerGram: r.ratePerGram, ratePerKg: r.ratePerKg, purity: r.purity, updatedAt: at);
  final overrides = [
    featuredProductsProvider.overrideWith((ref) async => sampleProducts),
    categoriesProvider.overrideWith((ref) async => sampleCategories),
    productsInCategoryProvider.overrideWith((ref, name) async => sampleProducts),
    silverRatesProvider.overrideWith((ref) async => sampleSilver.map(today).toList()),
    goldRatesProvider.overrideWith((ref) async => sampleGold.map(today).toList()),
    rateHistoryProvider.overrideWith((ref, key) async => key.$1 == Metal.silver ? sampleSilverHistory : const []),
  ];
  testWidgets('home', (t) => screenshot(t, 'home', const HomeScreen(), overrides: overrides));
  testWidgets('home scrolled', (t) => screenshot(t, 'home_scrolled', const HomeScreen(), overrides: overrides, scroll: 700));
}
