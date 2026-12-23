import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../api/api_client.dart';
import '../format/amount_in_words.dart';

/// The shop's letterhead details (`GET /invoice-config`), printed on every bill. Blank fields fall
/// back to the shop's own details so a bill never prints without an address or phone.
class InvoiceConfig {
  const InvoiceConfig({
    this.companyName = defaultName,
    this.gstin = '',
    this.companyAddress = defaultAddress,
    this.companyPhone = defaultPhone,
    this.companyEmail = '',
  });

  static const defaultName = 'KV Silver Zone';
  static const defaultAddress =
      '14, Rajaram St, Gnanamoorthy Nagar Extn, Town Planning Colony, Ambattur, Chennai 600053';
  static const defaultPhone = '(+91) 88256 49680, (+91) 90922 24666';

  final String companyName, gstin, companyAddress, companyPhone, companyEmail;

  /// The web's `parseConfig`, which also accepts a `{status, data}` envelope.
  factory InvoiceConfig.fromJson(dynamic raw) {
    final m = raw is Map && raw['data'] is Map ? raw['data'] as Map : (raw is Map ? raw : const {});
    String v(String key, String fallback) {
      final s = m[key]?.toString().trim() ?? '';
      return s.isEmpty ? fallback : s;
    }

    return InvoiceConfig(
      companyName: v('companyName', defaultName),
      gstin: v('gstin', ''),
      companyAddress: v('companyAddress', defaultAddress),
      companyPhone: v('companyPhone', defaultPhone),
      companyEmail: v('companyEmail', ''),
    );
  }
}

/// Falls back to the default on failure, as the web query does.
final invoiceConfigProvider = FutureProvider<InvoiceConfig>((ref) async {
  try {
    return InvoiceConfig.fromJson(await ref.watch(apiClientProvider).get('/invoice-config'));
  } catch (_) {
    return const InvoiceConfig();
  }
});

const billInk = Color(0xFF111827);
const billGrey = Color(0xFF4B5563);
const billLine = Color(0xFFD1D5DB);

/// White paper with the shop letterhead and [title] bar on top, the content, and the
/// authorised-signatory / thank-you sign-off underneath. Always black on white: a document.
class BillPaper extends StatelessWidget {
  const BillPaper(
      {super.key, required this.config, required this.title, required this.children, this.padding = 24, this.computerGenerated});

  final InvoiceConfig config;
  final String title;
  final List<Widget> children;
  final double padding;

  /// Automatic bills (online orders, online scheme payments, statements): print "This is a
  /// computer generated [computerGenerated], no signature required." instead of the signatory
  /// block (owner, 2026-12-23). Null for bills made by hand at the shop.
  final String? computerGenerated;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 11.5, color: billGrey, height: 1.4);
    return DefaultTextStyle(
      style: const TextStyle(fontFamily: 'Inter', color: billInk, fontSize: 13),
      child: Container(
        color: Colors.white,
        padding: EdgeInsets.all(padding),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Image.asset('assets/brand/logo_mark.png', height: 64, semanticLabel: 'KV Silver Zone logo'),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(config.companyName.toUpperCase(),
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, letterSpacing: 1.2)),
                const SizedBox(height: 2),
                Text(config.companyAddress, style: small),
                Text(
                    [
                      'Ph: ${config.companyPhone}',
                      if (config.companyEmail.isNotEmpty) 'Email: ${config.companyEmail}',
                    ].join('  ·  '),
                    style: small),
                if (config.gstin.isNotEmpty)
                  Text('GSTIN: ${config.gstin}', style: small.copyWith(color: billInk, fontWeight: FontWeight.w600)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Container(height: 2, color: billInk),
          const SizedBox(height: 2),
          Container(
            color: billInk,
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(title.toUpperCase(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 3)),
          ),
          const SizedBox(height: 16),
          ...children,
          const SizedBox(height: 28),
          if (computerGenerated != null)
            Text('This is a computer generated $computerGenerated, no signature required.',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 11.5, color: billGrey))
          else
            Align(
              alignment: Alignment.centerRight,
              child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Text('For ${config.companyName}', style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 36),
                Container(width: 160, height: 1, color: billGrey),
                const SizedBox(height: 4),
                const Text('Authorised Signatory', style: TextStyle(fontSize: 11.5, color: billGrey)),
              ]),
            ),
          const SizedBox(height: 20),
          const Divider(color: billLine, height: 1),
          const SizedBox(height: 10),
          Text('Thank you for choosing ${config.companyName}! Please visit again.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: billGrey)),
        ]),
      ),
    );
  }
}

/// "Bill No … / Date …" style label-value pairs, laid out in two aligned columns.
class BillMeta extends StatelessWidget {
  const BillMeta(this.left, this.right, {super.key});
  final List<(String, String)> left, right;

  @override
  Widget build(BuildContext context) {
    Widget col(List<(String, String)> rows, CrossAxisAlignment align) => Column(
          crossAxisAlignment: align,
          children: [
            for (final (k, v) in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '$k: ', style: const TextStyle(color: billGrey)),
                  TextSpan(text: v, style: const TextStyle(fontWeight: FontWeight.w600)),
                ])),
              ),
          ],
        );
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: col(left, CrossAxisAlignment.start)),
      const SizedBox(width: 12),
      col(right, CrossAxisAlignment.end),
    ]);
  }
}

/// A titled, bordered block (BILLED TO, RECEIVED FROM, …).
class BillBox extends StatelessWidget {
  const BillBox({super.key, required this.title, required this.lines});
  final String title;
  final List<String> lines;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(border: Border.all(color: billLine)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 10.5, color: billGrey, letterSpacing: 1, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          for (final (i, l) in lines.where((l) => l.trim().isNotEmpty).indexed)
            Text(l, style: TextStyle(fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w400, height: 1.4)),
        ]),
      );
}

/// Ruled item table: header row shaded, [numeric] columns right-aligned, optional bold [footer].
class BillTable extends StatelessWidget {
  const BillTable({
    super.key,
    required this.headers,
    required this.rows,
    required this.flex,
    this.numeric = const {},
    this.footer,
  });

  final List<String> headers;
  final List<List<String>> rows;
  final List<int> flex;
  final Set<int> numeric;
  final List<String>? footer;

  @override
  Widget build(BuildContext context) {
    Widget row(List<String> cells, {bool head = false, bool bold = false}) => Container(
          decoration: BoxDecoration(
            color: head || bold ? const Color(0xFFF3F4F6) : null,
            border: const Border(bottom: BorderSide(color: billLine)),
          ),
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, c) in cells.indexed)
              Expanded(
                flex: flex[i],
                child: Text(c,
                    textAlign: numeric.contains(i) ? TextAlign.right : TextAlign.left,
                    style: TextStyle(
                        fontSize: head ? 10.5 : 12,
                        letterSpacing: head ? 0.6 : null,
                        color: head ? billGrey : billInk,
                        fontWeight: head || bold ? FontWeight.w700 : FontWeight.w400)),
              ),
          ]),
        );
    return DecoratedBox(
      decoration: BoxDecoration(border: Border.all(color: billLine)),
      child: Column(children: [
        row(headers, head: true),
        for (final r in rows) row(r),
        if (footer != null) row(footer!, bold: true),
      ]),
    );
  }
}

/// Right-aligned totals: label/value rows, the last one [strong].
class BillTotals extends StatelessWidget {
  const BillTotals(this.rows, {super.key});
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerRight,
        child: SizedBox(
          width: 250,
          child: Column(children: [
            for (final (i, (k, v)) in rows.indexed) ...[
              if (i == rows.length - 1) const Divider(color: billInk, height: 12, thickness: 1.2),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  Expanded(
                      child: Text(k,
                          style: i == rows.length - 1
                              ? const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)
                              : const TextStyle(color: billGrey))),
                  Text(v,
                      style: TextStyle(
                          fontWeight: i == rows.length - 1 ? FontWeight.w700 : FontWeight.w500,
                          fontSize: i == rows.length - 1 ? 15 : 13)),
                ]),
              ),
            ],
          ]),
        ),
      );
}

/// "Amount in words: Rupees … Only".
class BillAmountInWords extends StatelessWidget {
  const BillAmountInWords(this.amount, {super.key});
  final num amount;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(border: Border.all(color: billLine), color: const Color(0xFFF9FAFB)),
        child: Text.rich(TextSpan(children: [
          const TextSpan(text: 'Amount in words: ', style: TextStyle(color: billGrey)),
          TextSpan(text: amountInWords(amount), style: const TextStyle(fontWeight: FontWeight.w600, fontStyle: FontStyle.italic)),
        ])),
      );
}

/// Print + Download (PDF) buttons for a bill's bottom bar.
class BillActions extends StatelessWidget {
  const BillActions({super.key, required this.busy, required this.onPrint, required this.onDownload});
  final bool busy;
  final VoidCallback onPrint, onDownload;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: busy ? null : onPrint,
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            icon: const Icon(Icons.print_outlined, size: 18),
            label: const Text('Print'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            onPressed: busy ? null : onDownload,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            icon: busy
                ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.download_rounded, size: 18),
            label: const Text('Download PDF'),
          ),
        ),
      ]);
}
