import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/format/currency.dart';
import '../../core/pricing/pricing.dart';
import '../catalog/application/catalog_providers.dart';
import 'metal_key.dart';

/// The IST calendar day (YYYY-MM-DD) of [t]; rate days are IST days on the server.
String istDay(DateTime t) =>
    t.toUtc().add(const Duration(hours: 5, minutes: 30)).toIso8601String().substring(0, 10);

/// A rate row's day. The API sends `YYYY-MM-DD`; older builds sent the UTC instant of IST midnight.
String rateDay(MetalRate r) {
  if (r.date.length == 10) return r.date;
  final t = DateTime.tryParse(r.date);
  return t == null ? r.date : istDay(t);
}

/// Today's rate update, as the "Prices updated" bar shows it.
class RatesUpdate {
  const RatesUpdate({required this.key, this.at, this.silver, this.gold});

  /// What a dismissal remembers: the update time, or the day when the API sends none.
  final String key;

  /// Latest `updatedAt` of today's rows; null from an API without the field.
  final DateTime? at;
  final MetalRate? silver, gold;

  String get title =>
      at == null ? 'Prices updated today' : 'Prices updated today at ${DateFormat('h:mm a').format(at!.toUtc().add(const Duration(hours: 5, minutes: 30)))}';

  String get rates => [
        if (silver != null) 'Silver ${formatRatePerGram(silver!.ratePerGram)}',
        if (gold != null) 'Gold 22K ${formatRatePerGram(gold!.ratePerGram)}',
      ].join(' · ');
}

/// Null unless silver or gold has a rate for today (IST).
RatesUpdate? ratesUpdateFor(List<MetalRate> today, DateTime now) {
  final day = istDay(now);
  MetalRate? todays(MetalKey m) {
    final r = m.top(today);
    return r != null && rateDay(r) == day ? r : null;
  }

  final silver = todays(MetalKey.silver), gold = todays(MetalKey.gold22k);
  if (silver == null && gold == null) return null;
  DateTime? at;
  for (final u in [silver?.updatedAt, gold?.updatedAt]) {
    // Skip a placeholder (the server can default a missing time to 1970) or a pre-set row.
    if (u != null && istDay(u) == day && (at == null || u.isAfter(at))) at = u;
  }
  return RatesUpdate(key: at?.toUtc().toIso8601String() ?? day, at: at, silver: silver, gold: gold);
}

final ratesUpdateProvider = Provider<RatesUpdate?>((ref) => ratesUpdateFor([
      ...?ref.watch(silverRatesProvider).valueOrNull,
      ...?ref.watch(goldRatesProvider).valueOrNull,
    ], DateTime.now()));

const _dismissedKey = 'kv_silver_mobile.rates_bar_dismissed';

/// The [RatesUpdate.key] the customer last closed the bar for. Null until read from
/// storage (so a dismissed bar doesn't flash on launch), '' when none.
class RatesBarDismissal extends StateNotifier<String?> {
  RatesBarDismissal() : super(null) {
    _load();
  }

  Future<void> _load() async {
    try {
      state = (await SharedPreferences.getInstance()).getString(_dismissedKey) ?? '';
    } catch (_) {
      state = '';
    }
  }

  Future<void> dismiss(String key) async {
    state = key;
    try {
      await (await SharedPreferences.getInstance()).setString(_dismissedKey, key);
    } catch (_) {/* shows again next launch */}
  }
}

final ratesBarDismissalProvider =
    StateNotifierProvider<RatesBarDismissal, String?>((ref) => RatesBarDismissal());

/// Today's update while the customer hasn't closed the bar for it.
final ratesBarProvider = Provider<RatesUpdate?>((ref) {
  final update = ref.watch(ratesUpdateProvider), dismissed = ref.watch(ratesBarDismissalProvider);
  return update == null || dismissed == null || dismissed == update.key ? null : update;
});

/// Re-reads every product price (they carry the server's rate per gram). main.dart calls it
/// when a rate refresh (resume, pull-to-refresh) brings a newer update than the screen showed.
final refreshProductPricesProvider = Provider<void Function()>((ref) => () {
      ref.invalidate(featuredProductsProvider);
      if (ref.read(productListProvider).items.isNotEmpty) ref.read(productListProvider.notifier).refresh(silent: true);
    });

/// Re-reads today's rates and the prices built on them: app resume, the rates bar and a
/// RATES_UPDATED notification. Call as `ref.read(refreshPricesProvider)()`.
final refreshPricesProvider = Provider<void Function()>((ref) => () {
      ref
        ..invalidate(silverRatesProvider)
        ..invalidate(goldRatesProvider);
      ref.read(refreshProductPricesProvider)();
    });
