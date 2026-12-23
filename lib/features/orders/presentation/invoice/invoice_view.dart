import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/bill/bill.dart';
import '../../data/models/order.dart';

/// Totals exactly as kv-ui InvoiceView.tsx derives them.
class InvoiceTotals {
  InvoiceTotals(Order order)
      : subtotal = order.items.fold(0.0, (s, i) => s + i.unitPrice * i.quantity),
        discount = order.couponDiscount,
        tax = order.taxAmount,
        total = order.grandTotal;

  final double subtotal, discount, tax, total;

  double get gstPercent {
    final taxable = subtotal - discount;
    return taxable > 0 ? (tax / taxable * 1000).round() / 10 : 3;
  }
}

/// Server invoice number, else the order id's last 10 characters.
String invoiceNumberOf(Order o) => o.invoiceNumber ??
    (o.id.length <= 10 ? o.id : o.id.substring(o.id.length - 10)).toUpperCase();

String invoicePaymentLabel(String method) => switch (method.toLowerCase()) {
      'cash' => 'Cash',
      'upi' => 'UPI',
      'card' => 'Card',
      'razorpay' => 'Online (Razorpay)',
      'cod' => 'Cash on delivery',
      _ => method,
    };

/// Exact rupees and paise, as a tax invoice must show (and as its amount in words reads).
final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
String _inr(num v) => _money.format(v);

String _pct(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();

/// The printable tax invoice, laid out like a jewellery-shop bill (letterhead, bill no/date,
/// billed-to, itemised table, totals, amount in words, signatory). Always black on white.
class InvoiceView extends StatelessWidget {
  const InvoiceView(
      {super.key, required this.order, required this.config, this.customerName, this.customerEmail});

  final Order order;
  final InvoiceConfig config;
  final String? customerName;
  final String? customerEmail;

  @override
  Widget build(BuildContext context) {
    final t = InvoiceTotals(order);
    final a = order.address;
    final date = order.createdAt == null ? '' : DateFormat('dd MMM y').format(order.createdAt!.toLocal());
    String weight(double? g) => g == null || g <= 0 ? '' : ' (${g == g.roundToDouble() ? g.toStringAsFixed(0) : g} g)';

    final b = order.buyer;
    return BillPaper(
        config: config,
        title: order.isEstimate ? 'Estimate' : 'Tax Invoice',
        computerGenerated: order.isInStore ? null : 'invoice',
        children: [
      BillMeta(
        [(order.isEstimate ? 'Estimate No' : 'Invoice No', invoiceNumberOf(order)), ('Payment', invoicePaymentLabel(order.paymentMethod))],
        [('Date', date)],
      ),
      const SizedBox(height: 12),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            child: BillBox(title: 'BILLED TO', lines: [
              customerName ?? a?.name ?? '',
              if (a != null && a.phone.isNotEmpty) 'Ph: ${a.phone}',
              if (customerEmail != null) customerEmail!,
              if (order.isInStore && a != null) a.line1,
              if (b != null && b.isCompany) ...[
                if ((b.company ?? '').isNotEmpty) b.company!,
                'GSTIN: ${b.gstin}',
              ],
              if (b != null && !b.isCompany && (b.pan ?? '').isNotEmpty) 'PAN: ${b.pan}',
            ]),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: order.isInStore
                ? BillBox(title: 'SOLD AT', lines: [
                    (order.saleLocation ?? '').isEmpty ? 'In-store' : order.saleLocation!,
                    if (order.soldByName != null) 'Billed by ${order.soldByName}',
                  ])
                : BillBox(title: 'SHIP TO', lines: [
                    if (a != null) ...[a.name, a.line1, '${a.city}, ${a.state} – ${a.pincode}'],
                  ]),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      BillTable(
        headers: const ['#', 'ITEM', 'QTY', 'RATE', 'AMOUNT'],
        flex: const [2, 9, 3, 5, 5],
        numeric: const {2, 3, 4},
        rows: [
          for (final (i, item) in order.items.indexed)
            [
              '${i + 1}',
              '${item.productName}${weight(item.weight)}',
              '${item.quantity}',
              _inr(item.unitPrice),
              _inr(item.unitPrice * item.quantity),
            ],
        ],
      ),
      const SizedBox(height: 12),
      BillTotals([
        ('Subtotal', _inr(t.subtotal)),
        if (t.discount > 0)
          ('Discount${order.couponCode == null ? '' : ' (${order.couponCode})'}', '−${_inr(t.discount)}'),
        if (!order.isEstimate) ('GST (${_pct(t.gstPercent)}%)', _inr(t.tax)),
        // So the rows add up to the total.
        if (order.deliveryFee > 0) ('Delivery', _inr(order.deliveryFee)),
        // Gift wrap is withdrawn; only older orders carry a fee.
        if (order.giftWrapFee > 0) ('Gift wrapping', _inr(order.giftWrapFee)),
        ('Total', _inr(t.total)),
        if (order.walletAmount > 0) ...[
          ('Paid from wallet', '−${_inr(order.walletAmount)}'),
          ('Paid online', _inr(t.total - order.walletAmount)),
        ],
      ]),
      BillAmountInWords(t.total),
      if (order.isEstimate)
        const Padding(
          padding: EdgeInsets.only(top: 10),
          child: Text('This is an estimate, not a tax invoice: no GST has been charged.',
              style: TextStyle(fontSize: 11.5, color: billGrey)),
        ),
    ]);
  }
}
