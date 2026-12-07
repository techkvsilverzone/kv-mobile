import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kv_silver_mobile/core/auth/auth_session.dart';
import 'package:kv_silver_mobile/core/bill/bill.dart';
import 'package:kv_silver_mobile/features/auth/application/address_controller.dart';
import 'package:kv_silver_mobile/features/catalog/application/catalog_providers.dart';
import 'package:kv_silver_mobile/features/catalog/data/catalog_repository.dart';
import 'package:kv_silver_mobile/features/dashboard/dashboard_screen.dart';
import 'package:kv_silver_mobile/features/orders/data/order_repository.dart';
import 'package:kv_silver_mobile/features/rates/presentation/rates_screen.dart';
import 'package:kv_silver_mobile/features/savings/data/savings_models.dart';
import 'package:kv_silver_mobile/features/savings/data/savings_repository.dart';
import 'package:kv_silver_mobile/features/savings/presentation/passbook/passbook_screen.dart';
import 'package:kv_silver_mobile/features/savings/presentation/passbook/passbook_view.dart';
import 'package:kv_silver_mobile/features/savings/presentation/passbook/scheme_details_view.dart';
import 'package:kv_silver_mobile/features/savings/presentation/plan_detail_screen.dart';
import 'package:kv_silver_mobile/features/savings/presentation/savings_info_screen.dart';
import 'package:kv_silver_mobile/features/savings/presentation/savings_scheme_screen.dart';
import 'package:kv_silver_mobile/features/savings/presentation/widgets/scheme_widgets.dart';
import 'fixtures.dart';
import 'savings_fixtures.dart';
import 'screenshot.dart';

void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('razorpay_flutter'), (_) async => null);
  });

  final rates = [
    silverRatesProvider.overrideWith((ref) async => silverToday),
    goldRatesProvider.overrideWith((ref) async => goldToday),
    rateHistoryProvider.overrideWith((ref, key) async => key.$1 == Metal.silver ? silverHistory30 : goldHistory30),
  ];
  final plans = [...rates, schemePlansProvider.overrideWith((ref) async => [samplePlan(0), samplePlan(1), samplePlan(2), samplePlan(3), deepavaliPlan()])];
  final guest = [...plans, currentUserProvider.overrideWithValue(null)];
  final member = [
    ...plans,
    currentUserProvider.overrideWithValue(sampleUser),
    mySchemesProvider.overrideWith((ref) async => [silverScheme(), goldScheme(), smartScheme(), goldSmartScheme()]),
    addressListProvider.overrideWith((ref) => AddressListController(NoAddressRepo())),
    myOrdersProvider.overrideWith((ref) async => [sampleOrder(4), sampleOrder(3, status: 'Pending'), sampleOrder(1, status: 'Delivered')]),
  ];
  List passbook(dynamic scheme) => [
        ...member,
        invoiceConfigProvider.overrideWith((ref) async => const InvoiceConfig()),
        passbookProvider.overrideWith((ref, n) async => scheme),
      ];

  testWidgets('savings guest', (t) => screenshot(t, 'savings_guest', const SavingsSchemeScreen(), overrides: guest));
  testWidgets('savings guest scrolled', (t) => screenshot(t, 'savings_guest_scrolled', const SavingsSchemeScreen(), overrides: guest, scroll: 500));
  testWidgets('savings member', (t) => screenshot(t, 'savings_member', const SavingsSchemeScreen(), overrides: member));
  testWidgets('savings member scrolled', (t) => screenshot(t, 'savings_member_scrolled', const SavingsSchemeScreen(), overrides: member, scroll: 900));
  testWidgets('savings loading', (t) => screenshot(t, 'savings_loading', const SavingsSchemeScreen(), overrides: [
        ...rates,
        currentUserProvider.overrideWithValue(sampleUser),
        schemePlansProvider.overrideWith((ref) => Completer<List<SchemePlan>>().future),
        mySchemesProvider.overrideWith((ref) => Completer<List<SavingsEnrollment>>().future),
      ]));
  testWidgets('plan detail', (t) => screenshot(t, 'plan_detail', PlanDetailScreen(plan: samplePlan(0)), overrides: guest));
  testWidgets('plan detail scrolled', (t) => screenshot(t, 'plan_detail_scrolled', PlanDetailScreen(plan: samplePlan(1)), overrides: member, scroll: 500));
  testWidgets('plan detail flexible', (t) => screenshot(t, 'plan_detail_flexible', PlanDetailScreen(plan: samplePlan(2)), overrides: member));
  testWidgets('plan detail gold smart', (t) => screenshot(t, 'plan_detail_gold_smart', PlanDetailScreen(plan: samplePlan(3)), overrides: member, scroll: 300));
  testWidgets('plan detail amount error', (t) => screenshot(t, 'plan_detail_amount_error', PlanDetailScreen(plan: samplePlan(1)), overrides: member,
      before: (t) async {
        await t.enterText(find.byType(TextField), '750');
        await t.pump(const Duration(milliseconds: 300));
        FocusManager.instance.primaryFocus?.unfocus();
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('plan detail deepavali', (t) => screenshot(t, 'plan_detail_deepavali', PlanDetailScreen(plan: deepavaliPlan(poster: deepavaliPoster)),
      overrides: member, scroll: 200));
  testWidgets('plan detail deepavali tier', (t) => screenshot(t, 'plan_detail_deepavali_tier', PlanDetailScreen(plan: deepavaliPlan(poster: deepavaliPoster)),
      overrides: member, scroll: 500, before: (t) async {
        await t.drag(find.byType(Scrollable).first, const Offset(0, -500));
        await t.pump(const Duration(milliseconds: 300));
        await t.tap(find.text('Gold worth ₹1,04,000').first);
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('enrol otp sheet', (t) => screenshot(t, 'enrol_otp', Builder(builder: (context) {
        WidgetsBinding.instance.addPostFrameCallback((_) => showEnrollOtpSheet(context, channel: 'whatsapp'));
        return PlanDetailScreen(plan: samplePlan(0));
      }), overrides: member));
  testWidgets('savings info', (t) => screenshot(t, 'savings_info', const SavingsInfoScreen(), before: (t) async {
        await t.tap(find.text('What happens if I miss a payment?'));
        await t.pump(const Duration(milliseconds: 400));
      }));
  testWidgets('passbook fixed', (t) => screenshot(t, 'passbook_fixed', const PassbookScreen(passbookNumber: 'x'), overrides: passbook(silverScheme()).cast()));
  testWidgets('passbook fixed scrolled', (t) => screenshot(t, 'passbook_fixed_scrolled', const PassbookScreen(passbookNumber: 'x'), overrides: passbook(silverScheme()).cast(), scroll: 400));
  testWidgets('passbook flexible', (t) => screenshot(t, 'passbook_flexible', const PassbookScreen(passbookNumber: 'x'), overrides: passbook(smartScheme()).cast()));
  testWidgets('passbook gold smart', (t) => screenshot(t, 'passbook_gold_smart', const PassbookScreen(passbookNumber: 'x'), overrides: passbook(goldSmartScheme()).cast()));
  // The printable documents, at the width they are rasterised for print / PDF.
  const config = InvoiceConfig(gstin: '33AAKFK1234M1Z5', companyEmail: 'kvsilverzone@gmail.com');
  testWidgets('passbook print', (t) => screenshot(t, 'passbook_print',
      SingleChildScrollView(child: PassbookView(scheme: silverScheme(), userName: 'Vinoth Kumar', userPhone: '9876543210',
          userAddress: '12, Anna Salai, T. Nagar, Chennai, Tamil Nadu - 600017', config: config)),
      size: const Size(760, 1100)));
  testWidgets('passbook print smart', (t) => screenshot(t, 'passbook_print_smart',
      SingleChildScrollView(child: PassbookView(scheme: goldSmartScheme(), userName: 'Vinoth Kumar', userPhone: '9876543210',
          config: config, flexible: true)),
      size: const Size(760, 1100)));
  testWidgets('receipt', (t) {
    final s = silverScheme(), sum = summarizeScheme(s);
    return screenshot(t, 'receipt', SingleChildScrollView(child: PaymentReceipt(inst: sum.installments[2], scheme: s, summary: sum,
        config: config, userName: 'Vinoth Kumar', userPhone: '9876543210')), size: const Size(520, 900));
  });
  testWidgets('receipt smart', (t) {
    final s = goldSmartScheme(), sum = summarizeScheme(s);
    return screenshot(t, 'receipt_smart', SingleChildScrollView(child: PaymentReceipt(inst: sum.installments[1], scheme: s, summary: sum,
        flexible: true, config: config, userName: 'Vinoth Kumar', userPhone: '9876543210')), size: const Size(520, 900));
  });
  testWidgets('passbook missing', (t) => screenshot(t, 'passbook_missing', const PassbookScreen(passbookNumber: 'x'), overrides: [
        ...member,
        invoiceConfigProvider.overrideWith((ref) async => const InvoiceConfig()),
        passbookProvider.overrideWith((ref, n) async => throw Exception('404')),
      ]));
  testWidgets('rates', (t) => screenshot(t, 'rates', const RatesScreen(), overrides: rates));
  testWidgets('rates scrolled', (t) => screenshot(t, 'rates_scrolled', const RatesScreen(), overrides: rates, scroll: 500));
  testWidgets('dashboard', (t) => screenshot(t, 'dashboard', const DashboardScreen(), overrides: member));
}
