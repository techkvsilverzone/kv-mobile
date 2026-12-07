import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kv_silver_mobile/features/auth/application/address_controller.dart';
import 'package:kv_silver_mobile/features/cart/application/cart_controller.dart';
import 'package:kv_silver_mobile/features/cart/presentation/cart_screen.dart';
import 'package:kv_silver_mobile/features/catalog/application/catalog_providers.dart';
import 'package:kv_silver_mobile/features/checkout/data/checkout_repository.dart';
import 'package:kv_silver_mobile/features/checkout/data/models/checkout_breakdown.dart';
import 'package:kv_silver_mobile/features/checkout/presentation/checkout_screen.dart';
import 'package:kv_silver_mobile/features/orders/data/order_repository.dart';
import 'package:kv_silver_mobile/features/orders/presentation/order_confirmation_screen.dart';
import 'package:kv_silver_mobile/features/orders/presentation/order_detail_screen.dart';
import 'package:kv_silver_mobile/features/orders/presentation/invoice/invoice_screen.dart';
import 'package:kv_silver_mobile/core/bill/bill.dart';
import 'package:kv_silver_mobile/core/auth/auth_session.dart';
import 'savings_fixtures.dart' show sampleUser;
import 'package:kv_silver_mobile/features/orders/presentation/orders_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fixtures.dart';
import 'orders_fixtures.dart';
import 'screenshot.dart';

void main() {
  setUp(() {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('razorpay_flutter'), (_) async => null);
  });

  final base = [gstPercentProvider.overrideWith((ref) async => 3)];
  List cart({bool oos = false}) => [
        ...base,
        cartProvider.overrideWith((ref) => sampleCart(outOfStock: oos)),
        cartRefreshProvider.overrideWith((ref) async {}),
      ];
  List checkout({bool saved = true}) => [
        ...cart(),
        addressListProvider.overrideWith((ref) => AddressListController(FakeAddressRepo(saved ? sampleAddresses : []))),
        deliveryConfigProvider.overrideWith((ref) async => DeliveryConfig.fallback),
        checkoutRepositoryProvider.overrideWithValue(FakeCheckoutRepo()),
      ];
  final orders = [
    myOrdersProvider.overrideWith((ref) async => [deliveredOrder(), sampleOrder(4), sampleOrder(3, status: 'Pending'), sampleOrder(1, status: 'Cancelled')]),
    orderProvider.overrideWith((ref, id) async => id == 'shipped' ? sampleOrder(4) : deliveredOrder()),
  ];

  testWidgets('cart', (t) => screenshot(t, 'cart', const CartScreen(), overrides: cart().cast()));
  testWidgets('cart scrolled', (t) => screenshot(t, 'cart_scrolled', const CartScreen(), overrides: cart().cast(), scroll: 500));
  testWidgets('cart out of stock', (t) => screenshot(t, 'cart_oos', const CartScreen(), overrides: cart(oos: true).cast()));
  testWidgets('cart empty', (t) => screenshot(t, 'cart_empty', const CartScreen(), overrides: base.cast()));

  testWidgets('checkout', (t) => screenshot(t, 'checkout', const CheckoutScreen(), overrides: checkout().cast()));
  testWidgets('checkout scrolled', (t) => screenshot(t, 'checkout_scrolled', const CheckoutScreen(), overrides: checkout().cast(), scroll: 600));
  testWidgets('checkout new address', (t) => screenshot(t, 'checkout_form', const CheckoutScreen(), overrides: checkout(saved: false).cast()));
  testWidgets('checkout address sheet', (t) => screenshot(t, 'checkout_address_sheet', const CheckoutScreen(),
      overrides: checkout().cast(), before: (t) async {
        await t.tap(find.text('Change'));
        await t.pump(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 600));
      }));
  testWidgets('checkout coupon sheet', (t) => screenshot(t, 'checkout_coupon_sheet', const CheckoutScreen(),
      overrides: checkout().cast(), before: (t) async {
        await t.tap(find.text('Apply coupon'));
        await t.pump(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 600));
        await t.enterText(find.byType(TextField).last, 'DIWALI');
        await t.tap(find.text('Apply').last);
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('checkout confirm sheet', (t) => screenshot(t, 'checkout_confirm', const CheckoutScreen(),
      overrides: checkout().cast(), before: (t) async {
        await t.tap(find.textContaining('Pay ₹'));
        await t.pump(const Duration(milliseconds: 100));
        await t.pump(const Duration(milliseconds: 600));
      }));

  testWidgets('orders', (t) => screenshot(t, 'orders', const OrdersScreen(), overrides: orders.cast()));
  testWidgets('order detail', (t) => screenshot(t, 'order_detail', const OrderDetailScreen(orderId: 'd'), overrides: orders.cast()));
  testWidgets('order detail scrolled',
      (t) => screenshot(t, 'order_detail_scrolled', const OrderDetailScreen(orderId: 'd'), overrides: orders.cast(), scroll: 700));
  testWidgets('order detail shipped',
      (t) => screenshot(t, 'order_detail_shipped', const OrderDetailScreen(orderId: 'shipped'), overrides: orders.cast()));
  final invoice = [
    ...orders,
    currentUserProvider.overrideWithValue(sampleUser),
    invoiceConfigProvider.overrideWith((ref) async =>
        const InvoiceConfig(gstin: '33AAKFK1234M1Z5', companyEmail: 'kvsilverzone@gmail.com')),
  ];
  testWidgets('invoice', (t) => screenshot(t, 'invoice', const InvoiceScreen(orderId: 'd'), overrides: invoice.cast()));
  testWidgets('invoice scrolled', (t) => screenshot(t, 'invoice_scrolled', const InvoiceScreen(orderId: 'd'), overrides: invoice.cast(), scroll: 500));
  testWidgets('confirmation', (t) => screenshot(t, 'order_confirmation', const OrderConfirmationScreen(orderId: 'd'), overrides: orders.cast()));
  testWidgets('confirmation scrolled', (t) => screenshot(t, 'order_confirmation_scrolled',
      const OrderConfirmationScreen(orderId: 'd'), overrides: orders.cast(), scroll: 500));
}
