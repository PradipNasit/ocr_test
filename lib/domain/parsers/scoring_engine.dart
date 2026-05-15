/// Confidence scoring for passbook field candidates (manual heuristics, no ML).
class CandidateScore {
  const CandidateScore(this.value, this.score, [this.reason]);
  final String value;
  final int score;
  final String? reason;

  @override
  String toString() => 'CandidateScore($value, $score${reason != null ? ', $reason' : ''})';
}

/// IFSC: prefer known large-bank prefixes when multiple candidates exist.
int ifscBankPrefixScore(String code11) {
  if (code11.length < 4) return 0;
  const preferred = {'SBIN', 'UTIB', 'HDFC', 'ICIC', 'AXIS', 'IDIB', 'BARB', 'PUNB', 'CNRB', 'BKID', 'YESB', 'KKBK'};
  return preferred.contains(code11.substring(0, 4)) ? 10 : 0;
}

/// Digit-run score on a **single OCR line** (global / noisy context), matching legacy parser behaviour.
abstract final class PassbookAccountScoring {
  static final _skipAccountContext = RegExp(
    r'(CIF\b|C\.?I\.?F\.?|CUSTOMER\s*ID|CUST\.?\s*ID|CUST\.?\s*NO\.?|'
    r'MICR\b|NOMINEE|PAN\b|GST\b|MOBILE|PHONE|EMAIL|'
    r'ATM\b|DEBIT\s*CARD|CREDIT\s*CARD|UPI\b|'
    r'PRAN\b|CKYC\b|KYC\b|'
    r'BRANCH\s*PHONE|STD\s*CODE|'
    r'FOLIO\b|DP\s*ID|CLIENT\s*ID|'
    r'LOAN\b|EMI\b|'
    r'TRANSACTION|WITHDRAW|DEPOSIT|BALANCE|DATE\b|CHQ\.?|CHEQUE|'
    r'SWIFT\b|IPSC\b|HELP\s*LINE|HELPLINE|TOLL|CAMSCANNER|SCRIB)',
    caseSensitive: false,
  );

  static int digitRunOnLine(String digits, String line, String? ifsc) {
    var s = 0;
    final len = digits.length;
    final u = line.toUpperCase();

    if (len >= 12 && len <= 18) s += 3;
    if (len >= 9 && len <= 11) s += 2;

    if (ifsc != null && ifsc.contains(digits)) s -= 8;

    if (len == 10 && RegExp(r'(MOBILE|PHONE|CONTACT|M\s*NO)', caseSensitive: false).hasMatch(u)) {
      s -= 6;
    }
    if (len == 10) s -= 1;

    if (len == 11 && RegExp(r'CIF|CUSTOMER\s*ID|CUST\.?\s*ID', caseSensitive: false).hasMatch(u)) {
      s -= 8;
    }

    if (_skipAccountContext.hasMatch(u)) s -= 5;

    if (RegExp(r'MICR', caseSensitive: false).hasMatch(u) && len <= 9) s -= 2;

    if (RegExp(r'^[0-9]{9,18}$').hasMatch(line.replaceAll(RegExp(r'\s'), ''))) s += 4;

    // Indian mobile merged with country code (+91…) — common OCR on passbooks.
    if (len == 12 && RegExp(r'^91[6-9]\d{9}$').hasMatch(digits)) s -= 18;
    if (len == 10 && RegExp(r'^[6-9]\d{9}$').hasMatch(digits)) s -= 12;
    if (len >= 10 && len <= 12 && RegExp(r'\+91|\(\)\s*\d|NOB\s*NO|MOB\s*NO', caseSensitive: false).hasMatch(line)) {
      s -= 14;
    }

    // Longer retail account runs (e.g. Axis 15-digit) are less often confused with MICR/mobile.
    if (len >= 14 && len <= 18) s += 2;

    return s;
  }
}
