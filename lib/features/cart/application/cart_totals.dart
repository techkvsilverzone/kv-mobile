import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../catalog/application/catalog_providers.dart';
import 'cart_controller.dart';

/// Pre-GST subtotal of GST-taxable lines only: gift vouchers are GST-inclusive
/// (kv-ui CartContext `taxableTotal`).
final cartTaxableSubtotalProvider = Provider<double>((ref) => ref
    .watch(cartProvider)
    .where((e) => !e.isGiftVoucher)
    .fold<double>(0, (sum, e) => sum + e.lineTotal));

/// GST percent from `/pricing-config`; the server default (3) until it loads.
final cartGstPercentProvider =
    Provider<double>((ref) => ref.watch(gstPercentProvider).valueOrNull ?? 3);

/// Display-only GST on the taxable lines (`taxAmount`). The server prices the
/// charged amount at checkout.
final cartGstProvider = Provider<double>(
    (ref) => ref.watch(cartTaxableSubtotalProvider) * ref.watch(cartGstPercentProvider) / 100);
