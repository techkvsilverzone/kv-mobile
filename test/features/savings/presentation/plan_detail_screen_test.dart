import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kv_silver_mobile/core/auth/auth_session.dart';
import 'package:kv_silver_mobile/features/catalog/application/catalog_providers.dart';
import 'package:kv_silver_mobile/features/savings/data/savings_models.dart';
import 'package:kv_silver_mobile/features/savings/presentation/plan_detail_screen.dart';

Future<void> _pump(WidgetTester tester, SchemePlan plan) async {
  tester.view.physicalSize = const Size(420, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      currentUserProvider.overrideWithValue(null),
      silverRatesProvider.overrideWith((ref) async => const []),
      goldRatesProvider.overrideWith((ref) async => const []),
    ],
    child: MaterialApp(home: PlanDetailScreen(plan: plan)),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Deepavali: picking a tier card selects its amount and fixed gold value', (tester) async {
    await _pump(
      tester,
      SchemePlan.fromJson({
        '_id': 'd', 'type': 'DIWALI', 'name': 'Deepavali Grand Savings Scheme 2027', 'durationMonths': 11,
        'paymentMode': 'FIXED', 'monthlyAmounts': [3000, 5000],
        'tiers': [
          {'amount': 3000, 'goldValue': 31500, 'silverGrams': 10},
          {'amount': 5000, 'goldValue': 52000, 'silverGrams': 20},
        ],
        'hamper': {'gifts': ['Sweets & Snacks', 'Crackers', 'Gift (any one)']},
      }),
    );
    expect(find.text('Choose your plan'), findsOneWidget);
    expect(find.text('Gold worth ₹31,500'), findsWidgets); // first tier selected by default

    await tester.tap(find.text('Gold worth ₹52,000').first);
    await tester.pumpAndSettle();
    expect(find.text('₹5,000 × 11'), findsOneWidget);
    expect(find.text('Gold worth ₹52,000, converted to grams at the gold rate on redemption day'), findsOneWidget);
    expect(find.text('20 g silver'), findsOneWidget);
    expect(find.text('Crackers'), findsOneWidget);
  });

  testWidgets('purchase plan with no amount list takes a typed whole amount from the minimum', (tester) async {
    await _pump(
      tester,
      SchemePlan.fromJson({
        '_id': 'g', 'type': 'GOLD_11_1', 'name': 'Gold Purchase Plan', 'metal': 'GOLD', 'durationMonths': 11,
        'bonusMonths': 1, 'paymentMode': 'FIXED', 'monthlyAmounts': [], 'minPaymentAmount': null,
      }),
    );
    expect(find.text('₹1,000 × 11'), findsOneWidget); // starts at the minimum

    await tester.enterText(find.byType(TextField), '2500');
    await tester.pump();
    expect(find.text('₹2,500 × 11'), findsOneWidget);
    expect(find.text('₹27,500'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '500');
    await tester.pump();
    expect(find.text('Minimum is ₹1,000 a month'), findsOneWidget);
    expect(find.text('—'), findsWidgets); // no projection for an invalid amount
  });
}
