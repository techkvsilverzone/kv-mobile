import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kv_silver_mobile/core/pricing/pricing.dart';
import 'package:kv_silver_mobile/features/catalog/application/catalog_providers.dart';
import 'package:kv_silver_mobile/features/rates/presentation/rates_updated_bar.dart';
import 'package:kv_silver_mobile/features/rates/rates_update.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final today = istDay(DateTime.now());
  final yesterday = istDay(DateTime.now().subtract(const Duration(days: 1)));
  var refreshed = 0;

  Future<void> pump(WidgetTester tester, String day) async {
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const Scaffold(body: RatesUpdatedBar())),
      GoRoute(path: '/shop', builder: (_, __) => const Scaffold(body: Text('SHOP'))),
    ]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        silverRatesProvider.overrideWith((ref) async => [
              MetalRate(id: 's', date: day, ratePerGram: 112, ratePerKg: 112000, purity: '999',
                  updatedAt: DateTime.parse('${day}T04:35:00Z')),
            ]),
        goldRatesProvider.overrideWith((ref) async => const []),
        refreshPricesProvider.overrideWithValue(() => refreshed++),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    refreshed = 0;
  });

  testWidgets("shows today's update and stays hidden once dismissed", (tester) async {
    await pump(tester, today);
    expect(find.text('Prices updated today at 10:05 AM'), findsOneWidget);
    expect(find.text('Silver ₹112/g'), findsOneWidget);

    await tester.tap(find.byTooltip('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Prices updated'), findsNothing);
    expect((await SharedPreferences.getInstance()).getString('kv_silver_mobile.rates_bar_dismissed'),
        '${today}T04:35:00.000Z');

    // Remembered across launches.
    await tester.pumpWidget(const SizedBox());
    await pump(tester, today);
    expect(find.textContaining('Prices updated'), findsNothing);
  });

  testWidgets("hidden for yesterday's rate", (tester) async {
    await pump(tester, yesterday);
    expect(find.textContaining('Prices updated'), findsNothing);
  });

  testWidgets('tapping refreshes prices and opens the shop', (tester) async {
    await pump(tester, today);
    await tester.tap(find.text('Prices updated today at 10:05 AM'));
    await tester.pumpAndSettle();
    expect(refreshed, 1);
    expect(find.text('SHOP'), findsOneWidget);
  });
}
