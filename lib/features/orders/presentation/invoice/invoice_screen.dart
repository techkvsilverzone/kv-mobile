import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_exception.dart';
import '../../../../core/auth/auth_session.dart';
import '../../../../core/bill/bill.dart';
import '../../../../core/bill/print_pdf.dart';
import '../../../../core/ui/kv_ui.dart';
import '../../data/order_repository.dart';
import 'invoice_view.dart';

/// The order's tax invoice with Print (system print sheet) and Download (share/save the PDF).
class InvoiceScreen extends ConsumerStatefulWidget {
  const InvoiceScreen({super.key, required this.orderId});

  final String orderId;

  @override
  ConsumerState<InvoiceScreen> createState() => _InvoiceScreenState();
}

class _InvoiceScreenState extends ConsumerState<InvoiceScreen> {
  final _boundary = GlobalKey();
  bool _busy = false;

  Future<void> _output(String number, {required bool share}) async {
    setState(() => _busy = true);
    await printBoundary(context, _boundary, 'invoice-$number', share: share);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(orderProvider(widget.orderId));
    final config = ref.watch(invoiceConfigProvider).valueOrNull ?? const InvoiceConfig();
    final user = ref.watch(currentUserProvider);
    final o = order.valueOrNull;

    return Scaffold(
      appBar: AppBar(title: Text(o?.invoiceNumber ?? 'Invoice')),
      body: order.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(Kv.pad),
          child: KvShimmer(child: KvSkeleton(height: 520, radius: Kv.radius)),
        ),
        error: (e, _) => Center(
          child: EmptyState(
            icon: Icons.receipt_long_outlined,
            title: 'Could not load the invoice',
            message: e is ApiException ? e.message : 'Please try again.',
            actionLabel: 'Try again',
            onAction: () => ref.invalidate(orderProvider(widget.orderId)),
          ),
        ),
        // The print copy is laid out at A4 content width (as the web's printA4), painted beneath the
        // opaque page; printing the phone-width copy came out too tall for one sheet.
        data: (o) => Stack(children: [
          Positioned(
            top: 0,
            left: 0,
            width: a4ContentWidth,
            child: ExcludeSemantics(
              child: RepaintBoundary(
                key: _boundary,
                child: SizedBox(
                  width: a4ContentWidth,
                  child: InvoiceView(order: o, config: config, customerName: user?.name, customerEmail: user?.email),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: ColoredBox(
              color: Kv.bg,
              child: ListView(
                padding: const EdgeInsets.all(Kv.pad),
                children: [
                  // The printable invoice stays black-on-white paper.
                  DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: Kv.smallRadius,
                      border: Border.all(color: Kv.line),
                      boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 16, offset: Offset(0, 4))],
                    ),
                    child: ClipRRect(
                      borderRadius: Kv.smallRadius,
                      child:
                          InvoiceView(order: o, config: config, customerName: user?.name, customerEmail: user?.email),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ]),
      ),
      bottomNavigationBar: o == null
          ? null
          : BottomActionBar(
              action: BillActions(
                busy: _busy,
                onPrint: () => _output(invoiceNumberOf(o), share: false),
                onDownload: () => _output(invoiceNumberOf(o), share: true),
              ),
            ),
    );
  }
}
