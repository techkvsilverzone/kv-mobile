/// Owner rule (2026-12-23), same as kv-api utils/buyerTaxId.ts and kv-ui lib/buyerTaxId.ts: a bill
/// above this needs the buyer's PAN (individual) or GSTIN (company).
const buyerIdThreshold = 50000.0;

final _pan = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$');
final _gstin = RegExp(r'^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$');

String cleanTaxId(String v) => v.replaceAll(RegExp(r'\s+'), '').toUpperCase();

/// Field errors by name ('pan', 'gstin', 'company'); empty when fine or not needed and blank.
Map<String, String> buyerTaxIdErrors({required bool company, required String pan, required String gstin, required String companyName, required bool required}) {
  if (company) {
    final g = cleanTaxId(gstin);
    if (g.isEmpty && !required) return const {};
    return {
      if (!_gstin.hasMatch(g)) 'gstin': 'Enter the 15-character GSTIN, e.g. 33ABCDE1234F1Z5',
      if (required && companyName.trim().isEmpty) 'company': 'Enter the company name',
    };
  }
  final p = cleanTaxId(pan);
  if (p.isEmpty && !required) return const {};
  return _pan.hasMatch(p) ? const {} : {'pan': 'Enter the 10-character PAN, e.g. ABCDE1234F'};
}
