import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/auth/auth_session.dart';

/// One wallet movement (kv-ui services/wallet.ts). [amount] is + for a credit, − for spending.
class WalletTransaction {
  const WalletTransaction({required this.id, required this.amount, required this.kind, required this.note, this.createdAt});

  final String id;
  final double amount;

  /// 'JOINING_BONUS' | 'REFERRAL' | 'ORDER' | 'ADJUSTMENT'.
  final String kind;
  final String note;
  final DateTime? createdAt;

  String get kindLabel => switch (kind) {
        'JOINING_BONUS' => 'Welcome bonus',
        'REFERRAL' => 'Referral reward',
        'ORDER' => 'Spent on an order',
        'ADJUSTMENT' => 'Adjustment by KV Silver Zone',
        _ => kind,
      };

  factory WalletTransaction.fromJson(Map<String, dynamic> j) => WalletTransaction(
        id: (j['_id'] ?? '').toString(),
        amount: j['amount'] is num ? (j['amount'] as num).toDouble() : 0,
        kind: (j['kind'] ?? '').toString(),
        note: (j['note'] ?? '').toString(),
        createdAt: j['createdAt'] is String ? DateTime.tryParse(j['createdAt'] as String) : null,
      );
}

class Wallet {
  const Wallet({required this.balance, this.transactions = const []});
  final double balance;
  final List<WalletTransaction> transactions;

  factory Wallet.fromJson(Map<String, dynamic> j) => Wallet(
        balance: j['balance'] is num ? (j['balance'] as num).toDouble() : 0,
        transactions: j['transactions'] is List
            ? (j['transactions'] as List).whereType<Map>().map((e) => WalletTransaction.fromJson(e.cast<String, dynamic>())).toList()
            : const [],
      );
}

/// Which rewards the admin switched on (`GET /public/rewards-config`).
class RewardConfig {
  const RewardConfig({this.referralEnabled = false, this.referralAmount = 0, this.joiningBonusEnabled = false, this.joiningBonusAmount = 0});
  final bool referralEnabled, joiningBonusEnabled;
  final double referralAmount, joiningBonusAmount;

  factory RewardConfig.fromJson(Map<String, dynamic> j) {
    double d(dynamic v) => v is num ? v.toDouble() : 0;
    return RewardConfig(
      referralEnabled: j['referralEnabled'] == true,
      referralAmount: d(j['referralAmount']),
      joiningBonusEnabled: j['joiningBonusEnabled'] == true,
      joiningBonusAmount: d(j['joiningBonusAmount']),
    );
  }
}

/// The signed-in customer's wallet; spent on online orders only, never paid out.
final myWalletProvider = FutureProvider.autoDispose<Wallet?>((ref) async {
  if (ref.watch(currentUserProvider) == null) return null;
  final data = await ref.watch(apiClientProvider).get('/users/me/wallet');
  return data is Map ? Wallet.fromJson(data.cast<String, dynamic>()) : null;
});

final rewardConfigProvider = FutureProvider<RewardConfig>((ref) async {
  try {
    final data = await ref.watch(apiClientProvider).get('/public/rewards-config');
    return data is Map ? RewardConfig.fromJson(data.cast<String, dynamic>()) : const RewardConfig();
  } catch (_) {
    return const RewardConfig(); // rewards copy is optional; never block a screen on it
  }
});
