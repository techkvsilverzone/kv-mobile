import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ui/kv_ui.dart';
import '../rates_update.dart';

/// "Prices updated today at 10:05 AM · Silver ₹X/g · Gold 22K ₹Y/g" at the top of Home,
/// until closed for that update. Tapping refreshes prices and opens the shop.
class RatesUpdatedBar extends ConsumerWidget {
  const RatesUpdatedBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(ratesBarProvider);
    if (update == null) return const SizedBox.shrink();
    final dismiss = ref.read(ratesBarDismissalProvider.notifier).dismiss;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Kv.pad, 12, Kv.pad, 0),
      child: Material(
        color: Kv.blueSoft,
        borderRadius: Kv.smallRadius,
        child: InkWell(
          borderRadius: Kv.smallRadius,
          onTap: () {
            dismiss(update.key);
            ref.read(refreshPricesProvider)();
            context.go('/shop');
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 0, 8),
            child: Row(children: [
              const Icon(Icons.update_rounded, size: 20, color: Kv.blue),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(update.title,
                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: Kv.ink)),
                  if (update.rates.isNotEmpty)
                    Text(update.rates, style: const TextStyle(fontSize: 12.5, color: Kv.muted)),
                ]),
              ),
              IconButton(
                tooltip: 'Dismiss',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.close_rounded, size: 18, color: Kv.muted),
                onPressed: () => dismiss(update.key),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
