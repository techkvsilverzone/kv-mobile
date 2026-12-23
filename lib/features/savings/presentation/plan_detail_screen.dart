import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/auth/auth_session.dart';
import '../../../core/format/currency.dart';
import '../../../core/ui/kv_ui.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/data/models/product.dart';
import '../../catalog/presentation/widgets/product_image.dart';
import '../application/installment_payer.dart';
import '../data/savings_models.dart';
import '../data/savings_repository.dart';
import 'savings_info_screen.dart';
import 'savings_scheme_screen.dart' show projectSavings;
import 'widgets/scheme_widgets.dart';

/// Why [text] is not an acceptable typed monthly amount (whole rupees, at least [min]); null if it is.
String? validateOpenAmount(String text, double min) {
  final t = text.trim();
  if (t.isEmpty) return 'Enter a monthly amount';
  if (!RegExp(r'^\d+$').hasMatch(t)) return 'Enter a whole rupee amount, no paise';
  if (int.parse(t) < min) return 'Minimum is ${formatInr(min)} a month';
  return null;
}

/// One plan: amount (chips, tier cards or a typed amount), live projection, hamper, key rules,
/// and Enroll (OTP-confirmed).
class PlanDetailScreen extends ConsumerStatefulWidget {
  const PlanDetailScreen({super.key, required this.plan});
  final SchemePlan plan;

  @override
  ConsumerState<PlanDetailScreen> createState() => _PlanDetailScreenState();
}

class _PlanDetailScreenState extends ConsumerState<PlanDetailScreen> {
  late double? _amount = widget.plan.hasOpenAmount ? widget.plan.openAmountMin : widget.plan.monthlyAmounts.firstOrNull;
  late final _amountCtrl = TextEditingController(text: widget.plan.openAmountMin.toStringAsFixed(0));
  bool _requestingOtp = false;
  bool _enrolling = false;

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _typedAmount(String text) => setState(
      () => _amount = validateOpenAmount(text, widget.plan.openAmountMin) == null ? double.parse(text.trim()) : null);

  Future<void> _enroll() async {
    final plan = widget.plan;
    if (ref.read(currentUserProvider) == null) {
      showKvToast(context, 'Sign in to enroll', message: 'Your schemes are linked to your account.');
      context.push('/login?from=/savings-scheme');
      return;
    }
    if (!plan.isFlexible && _amount == null) {
      showKvToast(context, 'Choose an amount',
          message: plan.hasOpenAmount
              ? validateOpenAmount(_amountCtrl.text, plan.openAmountMin)
              : 'Pick a monthly amount first.',
          error: true);
      return;
    }
    setState(() => _requestingOtp = true);
    String channel;
    try {
      channel = await ref.read(savingsRepositoryProvider).requestEnrollOtp();
    } catch (e) {
      if (mounted) {
        showKvToast(context, 'Could not send confirmation code',
            message: e is ApiException ? e.message : 'Please try again.', error: true);
      }
      return;
    } finally {
      if (mounted) setState(() => _requestingOtp = false);
    }
    if (!mounted) return;
    final confirmed = await showEnrollOtpSheet(context, channel: channel);
    if (confirmed == null || !mounted) return;

    setState(() => _enrolling = true);
    try {
      final today = DateTime.now();
      await ref.read(savingsRepositoryProvider).enroll(
            schemeType: plan.type,
            // FLEXIBLE plans have no chosen amount; the server stores the plan minimum.
            monthlyAmount: plan.isFlexible ? (plan.minPaymentAmount ?? 0) : _amount!,
            startDate: DateFormat('yyyy-MM-dd').format(DateTime(today.year, today.month, today.day)),
            otp: confirmed.otp,
            holderName: confirmed.holderName,
          );
      if (!mounted) return;
      showKvToast(context, 'You’re enrolled',
          message: 'Your ${plan.name} is active. Your passbook is issued after your first payment.');
      ref.invalidate(mySchemesProvider);
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        showKvToast(context, 'Enrollment failed',
            message: e is ApiException ? e.message : 'Unable to enroll right now.', error: true);
      }
    } finally {
      if (mounted) setState(() => _enrolling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final gold = plan.metal == 'GOLD';
    final metalName = gold ? 'Gold' : 'Silver';
    final authed = ref.watch(currentUserProvider) != null;
    final rates = plan.metal == null ? null : ref.watch(gold ? goldRatesProvider : silverRatesProvider).valueOrNull;
    final todayRate = rates?.firstOrNull?.ratePerGram;
    final basis = plan.isFlexible ? plan.minPaymentAmount : _amount;
    final grams = basis != null && todayRate != null && todayRate != 0 ? basis / todayRate : null;
    final proj = projectSavings(plan, _amount);
    final busy = _enrolling || _requestingOtp;
    // Deepavali tiers fix the gold value and silver grams instead of a bonus month.
    final tier = plan.tierFor(_amount);
    final fixedGold = tier?.goldValue;
    final amountError = plan.hasOpenAmount && _amountCtrl.text.isNotEmpty
        ? validateOpenAmount(_amountCtrl.text, plan.openAmountMin)
        : null;

    Widget row(String label, String value, {Color? color, bool strong = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(
                child: Text(label,
                    style: TextStyle(color: strong ? Kv.ink : Kv.muted, fontWeight: strong ? FontWeight.w600 : null))),
            Text(value,
                style: TextStyle(
                    fontWeight: strong ? FontWeight.w700 : FontWeight.w600,
                    fontSize: strong ? 18 : 15,
                    color: color ?? Kv.ink)),
          ]),
        );

    final rules = [
      if (plan.metal != null)
        (Icons.lock_clock_outlined, 'Each payment becomes $metalName grams at that day’s rate.')
      else
        (
          Icons.lock_clock_outlined,
          'The gold in your hamper is a fixed ₹ value, converted to grams on redemption day.'
        ),
      if (plan.isFlexible)
        (Icons.event_available_outlined, 'Pay as often as you like within ${plan.durationMonths} months.')
      else ...[
        (Icons.event_available_outlined, 'One payment per calendar month, on or before the 10th.'),
        (Icons.update_rounded, 'A missed month moves your maturity date out by a month.'),
      ],
      (Icons.logout_rounded, 'Exit early and 10% of what you paid is forfeited; the rest is redeemable as goods.'),
      (Icons.shopping_bag_outlined, 'Redeem for jewellery, coins or articles, never cash.'),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(plan.name)),
      body: ListView(padding: const EdgeInsets.fromLTRB(Kv.pad, 16, Kv.pad, 24), children: [
        // Header
        KvCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              MetalBadge(gold: gold, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(plan.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(plan.metal == null ? 'Festival hamper plan' : '$metalName savings plan',
                      style: const TextStyle(color: Kv.muted, fontSize: 13)),
                ]),
              ),
            ]),
            if ((plan.description ?? '').isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(plan.description!, style: const TextStyle(color: Kv.muted, height: 1.45)),
            ],
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              StatusPill('${plan.durationMonths} months', icon: Icons.calendar_month_outlined),
              if (plan.bonusMonths > 0)
                StatusPill('+${plan.bonusMonths} month free', tone: PillTone.gold, icon: Icons.card_giftcard_rounded),
              if (plan.hamper != null)
                const StatusPill('Deepavali hamper', tone: PillTone.gold, icon: Icons.redeem_rounded),
              if (plan.isFlexible) const StatusPill('Flexible amount', tone: PillTone.info, icon: Icons.bolt_rounded),
            ]),
          ]),
        ),
        const SizedBox(height: Kv.gap),

        // Amount
        if (plan.isFlexible) ...[
          const _Title('How you pay'),
          KvCard(
            color: Kv.blueSoft,
            child: Row(children: [
              const Icon(Icons.bolt_rounded, color: Kv.blue),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                    'Any amount from ${formatInr(plan.minPaymentAmount ?? 0)}, as often as you like. '
                    'No fixed monthly amount.',
                    style: const TextStyle(color: Kv.blueDark, fontWeight: FontWeight.w500)),
              ),
            ]),
          ),
          if (plan.monthlyInterestPercent.isNotEmpty) ...[
            const SizedBox(height: Kv.gap),
            const _Title('Bonus by month'),
            KvCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (var i = 0; i < plan.monthlyInterestPercent.length; i++)
                    Container(
                      width: 52,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      decoration: BoxDecoration(color: Kv.bg, borderRadius: Kv.smallRadius),
                      child: Column(children: [
                        Text('M${i + 1}', style: const TextStyle(fontSize: 11, color: Kv.muted)),
                        Text('${_num(plan.monthlyInterestPercent[i])}%',
                            style: const TextStyle(fontWeight: FontWeight.w700, color: Kv.success)),
                      ]),
                    ),
                ]),
                const SizedBox(height: 10),
                const Text(
                  'Each payment earns the % of the month you pay in, as a bonus on the amount you pay, '
                  'credited when the plan completes. It is forfeited if you close early.',
                  style: TextStyle(fontSize: 13, color: Kv.muted, height: 1.4),
                ),
              ]),
            ),
          ],
        ] else if (plan.hasOpenAmount) ...[
          const _Title('Monthly amount'),
          TextField(
            controller: _amountCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              labelText: 'Amount you pay each month',
              prefixText: '₹ ',
              helperText: amountError == null ? 'Any whole amount from ${formatInr(plan.openAmountMin)}' : null,
              errorText: amountError,
            ),
            onChanged: _typedAmount,
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [
            for (final q in {plan.openAmountMin, 2000.0, 5000.0, 10000.0}.where((q) => q >= plan.openAmountMin))
              ActionChip(
                label: Text(formatInr(q)),
                onPressed: () {
                  _amountCtrl.text = q.toStringAsFixed(0);
                  _typedAmount(_amountCtrl.text);
                },
              ),
          ]),
        ] else if (plan.hasTierBenefits) ...[
          const _Title('Choose your plan'),
          LayoutBuilder(
            builder: (context, c) => Wrap(spacing: 12, runSpacing: 12, children: [
              for (final t in plan.tiers)
                SizedBox(
                  width: (c.maxWidth - 12) / 2,
                  child: _TierCard(
                      tier: t, selected: _amount == t.amount, onTap: () => setState(() => _amount = t.amount)),
                ),
            ]),
          ),
        ] else ...[
          const _Title('Monthly amount'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final a in plan.monthlyAmounts)
              ChoiceChip(
                label: Text(formatInr(a)),
                selected: _amount == a,
                showCheckmark: false,
                labelStyle:
                    TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: _amount == a ? Kv.blueDark : Kv.ink),
                side: BorderSide(color: _amount == a ? Kv.blue : Kv.line, width: _amount == a ? 1.5 : 1),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                onSelected: (_) => setState(() => _amount = a),
              ),
          ]),
        ],
        const SizedBox(height: Kv.gap),

        // Live summary
        const _Title('Your savings'),
        KvCard(
          child: Column(children: [
            if (plan.isFlexible) ...[
              row('Minimum payment', formatInr(plan.minPaymentAmount ?? 0)),
              row('Duration', '${plan.durationMonths} months'),
            ] else ...[
              row('You pay', _amount == null ? '—' : '${formatInr(_amount!)} × ${plan.durationMonths}'),
              if (proj != null) row('Total paid', formatInr(proj.totalPaid)),
              if (fixedGold != null) ...[
                row('Gold worth', formatInr(fixedGold), color: Kv.success),
                if ((tier?.silverGrams ?? 0) > 0) row('Silver', '${_num(tier!.silverGrams!)} g', color: Kv.success),
                if (plan.hamper?.gifts.isNotEmpty ?? false) row('Gifts', '${plan.hamper!.gifts.length} included'),
              ] else if (proj != null && proj.bonusAmount > 0)
                row(plan.hamper != null ? 'Hamper value' : 'Bonus month', '+ ${formatInr(proj.bonusAmount)}',
                    color: Kv.success),
              if (fixedGold == null) ...[
                const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Divider()),
                row('Total value', proj == null ? '—' : formatInr(proj.totalValue), strong: true),
              ],
            ],
            if (plan.metal != null && basis != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: gold ? Kv.goldSoft : Kv.bg, borderRadius: Kv.smallRadius),
                child: Text(
                  grams == null
                      ? 'Today’s $metalName rate is not available yet'
                      : '${formatInr(basis)} buys ≈ ${formatGrams(grams)} $metalName at today’s ${formatInr(todayRate!)}/g',
                  style: TextStyle(
                      fontSize: 13, color: gold ? const Color(0xFF6B5221) : Kv.muted, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ]),
        ),

        // Hamper
        if (plan.hamper != null) ...[
          const SizedBox(height: Kv.gap),
          const _Title('Your redemption hamper'),
          KvCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (fixedGold != null) ...[
                _Bullet(Icons.toll_rounded,
                    'Gold worth ${formatInr(fixedGold)}, converted to grams at the gold rate on redemption day'),
                if ((tier?.silverGrams ?? 0) > 0) _Bullet(Icons.toll_outlined, '${_num(tier!.silverGrams!)} g silver'),
              ] else
                _Bullet(Icons.toll_rounded,
                    'Gold${plan.hamper!.goldCoinPurity != null ? ' (${plan.hamper!.goldCoinPurity})' : ''} worth the remaining value'),
              if (fixedGold == null && (plan.hamper!.silverCoinGrams ?? 0) != 0)
                _Bullet(Icons.toll_outlined, '${_num(plan.hamper!.silverCoinGrams!)}g silver coin'),
              for (final g in plan.hamper!.gifts) _Bullet(Icons.redeem_rounded, g),
            ]),
          ),
        ],

        // Owner's must-read before enrolling: when the savings can be turned into products.
        const SizedBox(height: Kv.gap),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Kv.warningSoft,
            border: Border.all(color: Kv.warning, width: 1.5),
            borderRadius: Kv.smallRadius,
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.info_outline_rounded, color: Kv.warning),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                plan.metal != null
                    ? 'Your ${metalName.toLowerCase()} can be taken as jewellery or articles only after you complete '
                        'all ${plan.durationMonths} months, plus a 1-month waiting period.'
                    : 'Products from the Deepavali scheme can be bought only at Deepavali. '
                        'Pay each month on or before the 10th.',
                style: const TextStyle(fontWeight: FontWeight.w600, height: 1.4),
              ),
            ),
          ]),
        ),

        // Rules
        const SizedBox(height: Kv.gap),
        const _Title('Good to know'),
        KvCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (icon, text) in rules) _Bullet(icon, text),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
                onPressed: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SavingsInfoScreen())),
                child: const Text('How savings schemes work'),
              ),
            ),
          ]),
        ),
      ]),
      bottomNavigationBar: BottomActionBar(
        leading: plan.isFlexible
            ? BarTotal(label: 'Pay from', amount: plan.minPaymentAmount ?? 0, note: 'any time, any amount')
            : plan.hasOpenAmount && _amount == null
                ? const Text('Enter a monthly amount', style: TextStyle(color: Kv.muted, fontWeight: FontWeight.w500))
                : BarTotal(
                    label: 'Monthly',
                    amount: _amount ?? 0,
                    note: fixedGold != null
                        ? 'Gold worth ${formatInr(fixedGold)}'
                        : proj == null
                            ? null
                            : 'Total value ${formatInr(proj.totalValue)}'),
        action: FilledButton(
          onPressed: busy || (!plan.isFlexible && _amount == null) ? null : _enroll,
          style: FilledButton.styleFrom(minimumSize: const Size(150, 52)),
          child: busy
              ? const SizedBox(
                  width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(authed ? 'Enroll' : 'Sign in to enroll'),
        ),
      ),
    );
  }
}

/// A Deepavali tier: its poster, the monthly amount and what it pays out.
class _TierCard extends StatelessWidget {
  const _TierCard({required this.tier, required this.selected, required this.onTap});
  final SchemeTier tier;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? Kv.blueSoft : Kv.surface,
        shape: RoundedRectangleBorder(
            borderRadius: Kv.cardRadius,
            side: BorderSide(color: selected ? Kv.blue : Kv.line, width: selected ? 2 : 1)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (tier.imageUrl != null)
              Stack(children: [
                // Posters come in different shapes; show each whole rather than crop its text.
                AspectRatio(
                  aspectRatio: 3 / 4,
                  child: ColoredBox(
                    color: Kv.ink,
                    child: ProductImageView(
                        image: ProductImage(data: tier.imageUrl!, sortOrder: 0), fit: BoxFit.contain, decodeWidth: 220),
                  ),
                ),
                if (selected)
                  const Positioned(
                    top: 8,
                    right: 8,
                    child: CircleAvatar(
                        radius: 13,
                        backgroundColor: Kv.blue,
                        child: Icon(Icons.check_rounded, size: 17, color: Colors.white)),
                  ),
              ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(TextSpan(children: [
                  TextSpan(
                      text: formatInr(tier.amount), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const TextSpan(text: ' /month', style: TextStyle(fontSize: 12.5, color: Kv.muted)),
                ])),
                if (tier.goldValue != null) ...[
                  const SizedBox(height: 4),
                  Text('Gold worth ${formatInr(tier.goldValue!)}',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF6B5221))),
                ],
                if ((tier.silverGrams ?? 0) > 0)
                  Text('+ ${_num(tier.silverGrams!)} g silver',
                      style: const TextStyle(fontSize: 12.5, color: Kv.muted)),
              ]),
            ),
          ]),
        ),
      );
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 10),
        child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      );
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: Kv.muted),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 14, height: 1.4))),
        ]),
      );
}

/// JS number-to-string: no trailing ".0".
String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
