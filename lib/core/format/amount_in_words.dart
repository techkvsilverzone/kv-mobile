/// A bill's amount in words with Indian grouping (thousand, lakh, crore), e.g.
/// 31500 → "Rupees Thirty One Thousand Five Hundred Only"; paise are added when present.
String amountInWords(num amount) {
  final total = (amount.abs() * 100).round();
  final rupees = total ~/ 100, paise = total % 100;
  final words = rupees == 0 ? 'Zero' : _indian(rupees);
  return 'Rupees $words${paise > 0 ? ' and ${_below100(paise)} Paise' : ''} Only';
}

const _ones = [
  '', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten', 'Eleven', 'Twelve',
  'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen',
];
const _tens = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety'];

String _below100(int n) => n < 20 ? _ones[n] : [_tens[n ~/ 10], if (n % 10 > 0) _ones[n % 10]].join(' ');

String _indian(int n) => [
      if (n >= 10000000) '${_indian(n ~/ 10000000)} Crore',
      if (n % 10000000 >= 100000) '${_below100(n % 10000000 ~/ 100000)} Lakh',
      if (n % 100000 >= 1000) '${_below100(n % 100000 ~/ 1000)} Thousand',
      if (n % 1000 >= 100) '${_ones[n % 1000 ~/ 100]} Hundred',
      if (n % 100 > 0) _below100(n % 100),
    ].join(' ');
