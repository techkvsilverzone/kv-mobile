/// Savings-scheme models, hand-ported from kv-ui/src/services/{savings,schemePlan}.ts.
library;

double _d(dynamic v) => v is num ? v.toDouble() : (v is String ? double.tryParse(v) ?? 0 : 0);
double? _dn(dynamic v) => v == null ? null : _d(v);
int _i(dynamic v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) ?? 0 : 0);
String? _s(dynamic v) => v?.toString();
Map<String, dynamic> _m(dynamic v) => v is Map ? v.cast<String, dynamic>() : const {};
List<String> _strings(dynamic v) => v is List ? v.map((e) => e.toString()).toList() : const [];

/// Unwraps `{status, data}` when present (the scheme-plan endpoints use it).
dynamic unwrapData(dynamic raw) => raw is Map && raw.containsKey('data') ? raw['data'] : raw;

/// Display names for scheme types without a plan name (CustomerDashboard).
const schemeTypeLabels = {
  'GOLD_11_1': 'Gold Purchase Plan',
  'SILVER_11_1': 'Silver Purchase Plan',
  'DIWALI': 'Deepavali Grand Savings Scheme',
  'GOLD_INCOME': 'Gold Income Scheme',
  'SILVER_DEPOSIT': 'Silver Deposit Scheme',
  'SILVER_SMART': 'KV Silver Smart Plan',
  'GOLD_SMART': 'KV Gold Smart Plan',
};

/// FIXED plans with no amount list take any whole-rupee amount from this floor (kv-api default).
const defaultOpenAmountMin = 1000.0;

/// One monthly-amount option. Deepavali tiers also fix the gold VALUE (₹, converted to grams on
/// redemption day) and silver grams, and carry a poster (`imageUrl`, often server-relative).
class SchemeTier {
  const SchemeTier({required this.amount, this.goldValue, this.silverGrams, this.imageUrl});
  final double amount;
  final double? goldValue, silverGrams;
  final String? imageUrl;

  factory SchemeTier.fromJson(Map<String, dynamic> j) => SchemeTier(
        amount: _d(j['amount']),
        goldValue: _dn(j['goldValue']),
        silverGrams: _dn(j['silverGrams']),
        imageUrl: (_s(j['imageUrl']) ?? '').isEmpty ? null : _s(j['imageUrl']),
      );
}

class SchemeHamper {
  const SchemeHamper({this.goldCoinPurity, this.silverCoinGrams, this.giftsValue, this.gifts = const []});
  final String? goldCoinPurity;
  final double? silverCoinGrams;
  final double? giftsValue;
  final List<String> gifts;

  factory SchemeHamper.fromJson(Map<String, dynamic> j) => SchemeHamper(
        goldCoinPurity: _s(j['goldCoinPurity']),
        silverCoinGrams: _dn(j['silverCoinGrams']),
        giftsValue: _dn(j['giftsValue']),
        gifts: _strings(j['gifts']),
      );
}

class SchemePlan {
  const SchemePlan({
    required this.id,
    required this.type,
    required this.name,
    this.description,
    this.metal,
    required this.durationMonths,
    required this.bonusMonths,
    required this.isFlexible,
    required this.monthlyAmounts,
    this.tiers = const [],
    this.minPaymentAmount,
    this.hamper,
    this.monthlyInterestPercent = const [],
  });

  final String id;
  final String type;
  final String name;
  final String? description;

  /// 'GOLD' | 'SILVER'; null for DIWALI.
  final String? metal;
  final int durationMonths;
  final int bonusMonths;

  /// paymentMode == 'FLEXIBLE' (KV Silver / Gold Smart Plan).
  final bool isFlexible;
  final List<double> monthlyAmounts;

  /// Same amounts as [monthlyAmounts], with any per-tier benefits (Deepavali).
  final List<SchemeTier> tiers;
  final double? minPaymentAmount;
  final SchemeHamper? hamper;

  /// FLEXIBLE plans: bonus % of the amount paid (credited in ₹) for a payment made in scheme month 1, 2, …
  final List<double> monthlyInterestPercent;

  /// FIXED plan without an amount list: the customer types any whole amount >= [openAmountMin].
  bool get hasOpenAmount => !isFlexible && monthlyAmounts.isEmpty;
  double get openAmountMin => minPaymentAmount ?? defaultOpenAmountMin;

  /// Tiers that show a poster or fixed benefits, so they are picked as cards rather than chips.
  bool get hasTierBenefits => tiers.any((t) => t.imageUrl != null || t.goldValue != null);
  SchemeTier? tierFor(double? amount) => tiers.where((t) => t.amount == amount).firstOrNull;

  factory SchemePlan.fromJson(Map<String, dynamic> j) => SchemePlan(
        id: (j['_id'] ?? j['id'] ?? '').toString(),
        type: (j['type'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        description: _s(j['description']),
        metal: _s(j['metal']),
        durationMonths: _i(j['durationMonths']),
        bonusMonths: _i(j['bonusMonths']),
        isFlexible: j['paymentMode'] == 'FLEXIBLE',
        monthlyAmounts: j['monthlyAmounts'] is List
            ? (j['monthlyAmounts'] as List).map(_d).toList()
            : const [],
        tiers: j['tiers'] is List
            ? (j['tiers'] as List).whereType<Map>().map((t) => SchemeTier.fromJson(_m(t))).toList()
            : [
                if (j['monthlyAmounts'] is List)
                  for (final a in j['monthlyAmounts'] as List) SchemeTier(amount: _d(a)),
              ],
        minPaymentAmount: _dn(j['minPaymentAmount']),
        hamper: j['hamper'] is Map ? SchemeHamper.fromJson(_m(j['hamper'])) : null,
        monthlyInterestPercent: j['monthlyInterestPercent'] is List
            ? (j['monthlyInterestPercent'] as List).map(_d).toList()
            : const [],
      );
}

class SavingsPayment {
  const SavingsPayment({
    this.id,
    required this.month,
    required this.amount,
    required this.paidAt,
    required this.materialRate,
    required this.materialWeight,
    required this.devidentAmount,
    required this.devidentMaterialRate,
    required this.devidentMaterialWeight,
    this.method,
    this.razorpayPaymentId,
    this.dueMonthKey,
    this.reference,
  });

  /// Receipt number shown to the customer.
  final String? id;
  final int month;

  /// Cash collected; 0 on the auto-credited bonus row.
  final double amount;
  final String paidAt;
  final double materialRate;
  final double materialWeight;
  final double devidentAmount;
  final double devidentMaterialRate;
  final double devidentMaterialWeight;

  /// 'ONLINE' | 'CASH' | 'UPI' | 'CARD' | 'BANK' (the last four recorded at the shop).
  final String? method;

  /// UPI / transaction id or receipt-book number the shop noted.
  final String? reference;

  bool get paidAtShop => method != null && method != 'ONLINE';
  final String? razorpayPaymentId;
  final String? dueMonthKey;

  factory SavingsPayment.fromJson(Map<String, dynamic> j) => SavingsPayment(
        id: _s(j['id'] ?? j['_id']),
        month: _i(j['month']),
        amount: _d(j['amount']),
        paidAt: (j['paidAt'] ?? '').toString(),
        materialRate: _d(j['materialRate']),
        materialWeight: _d(j['materialWeight']),
        devidentAmount: _d(j['devidentAmount']),
        devidentMaterialRate: _d(j['devidentMaterialRate']),
        devidentMaterialWeight: _d(j['devidentMaterialWeight']),
        method: _s(j['method']),
        razorpayPaymentId: _s(j['razorpayPaymentId']),
        dueMonthKey: _s(j['dueMonthKey']),
        reference: _s(j['reference']),
      );
}

/// kv-ui services/savings.ts PAYMENT_MODE_LABELS.
String paymentModeLabel(String? method) => switch (method) {
      'CASH' => 'Cash',
      'UPI' => 'UPI',
      'CARD' => 'Card',
      'BANK' => 'Bank transfer',
      _ => 'Online',
    };

class MaturityBenefits {
  const MaturityBenefits({
    this.fixedGoldValue,
    this.goldCoinValue,
    this.goldGrams,
    this.goldRatePerGram,
    this.silverGrams,
    this.silverValue,
    this.silverRatePerGram,
    this.giftsValue,
    this.gifts = const [],
    this.computedAt,
  });

  /// Deepavali (2026-12 enrolments): gold worth this many ₹, converted to grams on redemption day.
  final double? fixedGoldValue;
  final double? goldCoinValue, goldGrams, goldRatePerGram;
  final double? silverGrams, silverValue, silverRatePerGram;
  final double? giftsValue;
  final List<String> gifts;

  /// When the DIWALI redemption payout was computed; unset until then.
  final String? computedAt;

  factory MaturityBenefits.fromJson(Map<String, dynamic> j) => MaturityBenefits(
        fixedGoldValue: _dn(j['fixedGoldValue']),
        goldCoinValue: _dn(j['goldCoinValue']),
        goldGrams: _dn(j['goldGrams']),
        goldRatePerGram: _dn(j['goldRatePerGram']),
        silverGrams: _dn(j['silverGrams']),
        silverValue: _dn(j['silverValue']),
        silverRatePerGram: _dn(j['silverRatePerGram']),
        giftsValue: _dn(j['giftsValue']),
        gifts: _strings(j['gifts']),
        computedAt: _s(j['computedAt']),
      );
}

/// Early-exit forfeit / redeemable split, set once a scheme is cancelled.
class SavingsCancellation {
  const SavingsCancellation({
    required this.cancelledAt,
    required this.amountPaidAtCancellation,
    required this.penaltyPercent,
    required this.penaltyAmount,
    required this.giftsValueDeducted,
    required this.netRedeemable,
    this.note,
  });

  final String cancelledAt;
  final double amountPaidAtCancellation, penaltyPercent, penaltyAmount;
  final double giftsValueDeducted, netRedeemable;
  final String? note;

  factory SavingsCancellation.fromJson(Map<String, dynamic> j) => SavingsCancellation(
        cancelledAt: (j['cancelledAt'] ?? '').toString(),
        amountPaidAtCancellation: _d(j['amountPaidAtCancellation']),
        penaltyPercent: _d(j['penaltyPercent']),
        penaltyAmount: _d(j['penaltyAmount']),
        giftsValueDeducted: _d(j['giftsValueDeducted']),
        netRedeemable: _d(j['netRedeemable']),
        note: _s(j['note']),
      );
}

/// The scheme's owner when the server populates it (passbook lookup); else just an id.
class SchemeOwner {
  const SchemeOwner({required this.id, this.name, this.email, this.phone});
  final String id;
  final String? name, email, phone;
}

class SavingsEnrollment {
  const SavingsEnrollment({
    required this.id,
    required this.owner,
    this.passbookNumber,
    required this.schemeType,
    this.metal,
    this.planName,
    required this.monthlyAmount,
    required this.duration,
    required this.startDate,
    required this.status,
    required this.totalPaid,
    required this.bonusAmount,
    this.payments = const [],
    this.maturityBenefits,
    this.cancellation,
    this.maturityDate,
    this.holderName,
  });

  final String id;
  final SchemeOwner owner;

  /// Whose scheme this is (one account can enrol family members); null on older schemes.
  final String? holderName;

  /// Unset until the first payment is recorded.
  final String? passbookNumber;
  final String schemeType;
  final String? metal;
  final String? planName;
  final double monthlyAmount;
  final int duration;
  final String startDate;

  /// 'Active' | 'Completed' | 'Cancelled' | 'Dropped'.
  final String status;
  final double totalPaid;
  final double bonusAmount;
  final List<SavingsPayment> payments;
  final MaturityBenefits? maturityBenefits;
  final SavingsCancellation? cancellation;

  /// Computed server-side at read time; a late payment pushes it out.
  final String? maturityDate;

  bool get isActive => status == 'Active';
  bool get isGold => metal == 'GOLD';
  String get displayName => planName ?? schemeTypeLabels[schemeType] ?? schemeType;

  factory SavingsEnrollment.fromJson(Map<String, dynamic> j) {
    final u = j['userId'];
    final owner = u is Map
        ? SchemeOwner(
            id: (u['_id'] ?? u['id'] ?? '').toString(),
            name: _s(u['name']),
            email: _s(u['email']),
            phone: _s(u['phone']))
        : SchemeOwner(id: (u ?? '').toString());
    return SavingsEnrollment(
      id: (j['_id'] ?? j['id'] ?? '').toString(),
      owner: owner,
      passbookNumber: _s(j['passbookNumber']),
      schemeType: (j['schemeType'] ?? '').toString(),
      metal: _s(j['metal']),
      planName: _s(j['planName']),
      monthlyAmount: _d(j['monthlyAmount']),
      duration: _i(j['duration']),
      startDate: (j['startDate'] ?? '').toString(),
      status: (j['status'] ?? '').toString(),
      totalPaid: _d(j['totalPaid']),
      bonusAmount: _d(j['bonusAmount']),
      payments: j['payments'] is List
          ? (j['payments'] as List).whereType<Map>().map((e) => SavingsPayment.fromJson(_m(e))).toList()
          : const [],
      maturityBenefits:
          j['maturityBenefits'] is Map ? MaturityBenefits.fromJson(_m(j['maturityBenefits'])) : null,
      cancellation: j['cancellation'] is Map ? SavingsCancellation.fromJson(_m(j['cancellation'])) : null,
      maturityDate: _s(j['maturityDate']),
      holderName: _s(j['holderName']),
    );
  }
}

/// One row of the month-by-month picture (kv-ui lib/savingsSummary.ts).
class Installment {
  const Installment({required this.monthNumber, required this.payment, required this.grams});

  /// 1-based month for a collected installment; null for the auto-credited bonus row.
  final int? monthNumber;
  final SavingsPayment payment;

  /// Grams credited, including any bonus (devident) weight.
  final double grams;
}

class SchemeSummary {
  const SchemeSummary({
    required this.totalMonths,
    required this.paidMonths,
    required this.pendingMonths,
    required this.nextMonth,
    required this.progressPercent,
    required this.totalPaid,
    required this.totalGrams,
    required this.hasGrams,
    required this.installments,
    this.bonusEarned = 0,
  });

  final int totalMonths, paidMonths, pendingMonths;
  final int? nextMonth;
  final int progressPercent;
  final double totalPaid, totalGrams;
  final bool hasGrams;

  /// Oldest first.
  final List<Installment> installments;

  /// Smart plans: ₹ bonus accrued on real payments (paid when the plan completes).
  final double bonusEarned;
}

/// `summarizeScheme`. For FLEXIBLE plans `paidMonths` is the number of payments, not months.
SchemeSummary summarizeScheme(SavingsEnrollment s) {
  int ms(String iso) => DateTime.tryParse(iso)?.millisecondsSinceEpoch ?? 0;
  // Stable, like JS Array.sort: equal paidAt keeps server order (Dart's sort isn't stable).
  final indexed = s.payments.indexed.toList()
    ..sort((a, b) {
      final c = ms(a.$2.paidAt).compareTo(ms(b.$2.paidAt));
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
  final sorted = [for (final (_, p) in indexed) p];
  var counter = 0;
  final installments = [
    for (final p in sorted)
      Installment(
        monthNumber: p.amount > 0 ? ++counter : null,
        payment: p,
        grams: p.materialWeight + p.devidentMaterialWeight,
      ),
  ];
  final pending = s.isActive ? (s.duration - counter).clamp(0, 1 << 30) : 0;
  return SchemeSummary(
    totalMonths: s.duration,
    paidMonths: counter,
    pendingMonths: pending,
    nextMonth: s.isActive && counter < s.duration ? counter + 1 : null,
    progressPercent: s.duration > 0 ? ((counter / s.duration) * 100).round().clamp(0, 100) : 0,
    totalPaid: s.totalPaid,
    totalGrams: (installments.fold(0.0, (sum, i) => sum + i.grams) * 1000).round() / 1000,
    hasGrams: s.metal != null && s.metal!.isNotEmpty,
    installments: installments,
    bonusEarned: ((s.payments.where((p) => p.amount > 0).fold(0.0, (sum, p) => sum + p.devidentAmount)) * 100).round() / 100,
  );
}
