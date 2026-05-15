import '../../core/utils/scan_debug_log.dart';
import '../../data/models/bank_details.dart';
import 'passbook_ocr_layout.dart';
import 'scoring_engine.dart';
import 'text_cleaner.dart';

BankDetails parsePassbook(String rawText) {
  return parsePassbookDocument(PassbookOcrDocument.fromPlainText(rawText));
}

BankDetails parsePassbookDocument(PassbookOcrDocument doc) {
  logPassbookScan('parser.parsePassbook.start', 'blocks=${doc.blocks.length} fullLen=${doc.fullText.length}');
  logPassbookScanLong('parser.parsePassbook.rawInput', doc.fullText);

  final text = doc.fullText.trim();
  if (text.isEmpty) {
    logPassbookScan('parser.parsePassbook', 'empty → BankDetails()');
    return const BankDetails();
  }

  final lines = doc.flattenedLines();
  logPassbookScan('parser.layout.flattenedLines', lines.length);

  final ifsc = _extractIfsc(text, lines);
  logPassbookScan('parser.parsePassbook.ifsc', ifsc ?? '(none)');

  final acct = _extractAccountNumber(lines, ifsc);
  logPassbookScan('parser.parsePassbook.account', _acctDebug(acct));

  final name = _extractAccountName(lines, acct, ifsc);
  logPassbookScan('parser.parsePassbook.name', name ?? '(none)');

  final result = BankDetails(
    accountHolderName: name,
    accountNumber: acct,
    ifscCode: ifsc,
  );
  logPassbookScan(
    'parser.parsePassbook.result',
    'hasData=${result.hasData} ifsc=${ifsc ?? '-'} account=${_acctDebug(acct)} nameLen=${name?.length ?? 0}',
  );
  return result;
}

String _acctDebug(String? digits) {
  if (digits == null) return '(none)';
  final tail = digits.length >= 4 ? digits.substring(digits.length - 4) : digits;
  return 'len=${digits.length} tail=$tail full=$digits';
}

// --- IFSC -----------------------------------------------------------------

final _ifscWord = RegExp(r'\b[A-Z]{4}0[A-Z0-9]{6}\b');

bool _lineHintsIfsc(String u) {
  return u.contains('IFSC') ||
      u.contains('IFS ') ||
      u.contains('IFS:') ||
      u.contains('IFS-') ||
      u.contains('IPSC') ||
      RegExp(r'\bFSC\b').hasMatch(u);
}

bool _lineHasBankIfscToken(String u) {
  final c = u.replaceAll(RegExp(r'[^A-Z0-9]'), '');
  return RegExp(r'(UTIB|SBIN|HDFC|ICIC|AXIS|IDIB|BARB|PUNB|CNRB|BKID)(?=[O0]|\d)').hasMatch(c);
}

String? _extractIfsc(String fullText, List<String> lines) {
  logPassbookScan('parser.ifsc.lines', lines.length);
  final fromLines = <String>[];
  var hintLineCount = 0;

  for (var li = 0; li < lines.length; li++) {
    final line = lines[li];
    final u = line.toUpperCase();
    if (!_lineHintsIfsc(u) && !_lineHasBankIfscToken(u)) continue;
    hintLineCount++;
    logPassbookScan(
      'parser.ifsc.hintLine[$li]',
      'hintsIfsc=${_lineHintsIfsc(u)} bankToken=${_lineHasBankIfscToken(u)} → ${line.length > 120 ? '${line.substring(0, 120)}…' : line}',
    );
    final rawCands = _ifscCandidatesFromString(line).toList();
    logPassbookScan('parser.ifsc.rawWindows[$li]', rawCands.join(', '));
    final normalized = rawCands.map(_normalizeIfscCandidate).whereType<String>().where(_looksLikeIfsc).toList();
    if (normalized.isNotEmpty) {
      logPassbookScan('parser.ifsc.normalized[$li]', normalized.join(', '));
    }
    fromLines.addAll(normalized);
  }
  logPassbookScan('parser.ifsc.hintLineCount', hintLineCount);
  logPassbookScan('parser.ifsc.poolFromLines', fromLines.length);
  for (var i = 0; i < fromLines.length && i < 24; i++) {
    logPassbookScan('parser.ifsc.poolFromLines[$i]', '${fromLines[i]} score=${ifscBankPrefixScore(fromLines[i])}');
  }

  final bestLine = _pickBestIfsc(fromLines);
  if (bestLine != null) {
    logPassbookScan('parser.ifsc.chosen', 'fromLineHints → $bestLine score=${ifscBankPrefixScore(bestLine)}');
    return bestLine;
  }

  final compact = TextCleaner.compactAlphaNumericUpper(fullText);
  logPassbookScan('parser.ifsc.blob.compactLen', compact.length);
  final blobRaw = _ifscCandidatesFromString(compact).toList();
  logPassbookScan('parser.ifsc.blob.rawWindows', blobRaw.join(', '));
  final fromBlob = blobRaw
      .map(_normalizeIfscCandidate)
      .whereType<String>()
      .where(_looksLikeIfsc)
      .where((c) => ifscBankPrefixScore(c) > 0)
      .toList();
  logPassbookScan('parser.ifsc.blob.filtered', fromBlob.join(', '));
  final blobPick = _pickBestIfsc(fromBlob);
  logPassbookScan('parser.ifsc.chosen', blobPick != null ? 'fromBlob → $blobPick' : 'fromBlob → (none)');
  return blobPick;
}

String? _pickBestIfsc(List<String> codes) {
  if (codes.isEmpty) return null;
  codes.sort((a, b) => ifscBankPrefixScore(b).compareTo(ifscBankPrefixScore(a)));
  for (var i = 0; i < codes.length && i < 6; i++) {
    logPassbookScan('parser.ifsc.pickRank[$i]', '${codes[i]} score=${ifscBankPrefixScore(codes[i])}');
  }
  return codes.first;
}

Iterable<String> _ifscCandidatesFromString(String input) sync* {
  var u = input.toUpperCase();
  u = u.replaceAll(RegExp(r'\s+'), '');
  u = u.replaceFirst(RegExp(r'^(IPSC|IFSC|FSC|IFS)'), '');
  u = u.replaceAll(RegExp(r'[^A-Z0-9]'), '');

  final re = RegExp(r'([A-Z]{4})([O0])([A-Z0-9]{6})');
  for (final m in re.allMatches(u)) {
    yield '${m.group(1)}${m.group(2)}${m.group(3)}';
  }
}

String? _normalizeIfscCandidate(String raw11) {
  if (raw11.length != 11) {
    logPassbookScan('parser.ifsc.normalize.skip', 'len=${raw11.length} raw=$raw11');
    return null;
  }
  var s = raw11;
  final oo = RegExp(r'^([A-Z]{4})OO([0-9]{5})$');
  final moo = oo.firstMatch(s);
  if (moo != null) {
    s = '${moo.group(1)}00${moo.group(2)}';
  }
  final buf = StringBuffer();
  for (var i = 0; i < 11; i++) {
    final ch = s[i];
    if (i == 4 && (ch == 'O' || ch == 'o')) {
      buf.write('0');
    } else {
      buf.write(ch);
    }
  }
  final out = buf.toString();
  if (out.length != 11) {
    logPassbookScan('parser.ifsc.normalize.badOut', 'out=$out');
    return null;
  }
  if (out != raw11) {
    logPassbookScan('parser.ifsc.normalize', '$raw11 → $out');
  }
  return out;
}

bool _looksLikeIfsc(String code) {
  if (code.length != 11) return false;
  if (code[4] != '0') return false;
  return RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch(code);
}

// --- Account number -------------------------------------------------------

final _accountNumberDigitsPattern = RegExp(r'^[0-9]{9,18}$');

bool _isStrictAccountNumber(String digits) => _accountNumberDigitsPattern.hasMatch(digits);

final _accountLabelHead = RegExp(
  r'^\s*(ACCOUNT|ACCT\.?|AC\.?\s*#|AC\.?\s*NO\.?|A/?C\.?\s*NO\.?|A/?C\.?\s*NUMBER|ACCOUNT\s*NO\.?|ACCOUNT\s*NUMBER|ACCOUNT\s*NU[MSN]?BER|ACCOUNT\s*NUA?BER|ACCOUNT\s*NUABER|ACCOUNT\s*NUMABER|ACCOUNT\s*#|'
  r'SB\s*A/?C\.?|OPERATIVE\s*A/?C\.?|CBS\s*A/?C\.?|C\.?A\.?\s*NO\.?|'
  r'CUST\.?\s*ACCT|PRIMARY\s*A/?C\.?|BANK\s*A/?C\.?|LEDGER\s*NO\.?|'
  r'KHATA\s*(NO\.?|NUMBER|SANKHYA|SAN\.?)|'
  r'JAMA\s*KHATA|'
  r'खाता\s*संख्या|'
  r'AC\s*NUMBER|'
  r'ACCOUNT\s*ID|'
  r'SAVINGS\s*A/?C\.?|CURRENT\s*A/?C\.?|'
  r'ACCOUNT\s*NO\b)',
  caseSensitive: false,
  unicode: true,
);

final _skipAccountContext = RegExp(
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

final _helplineLine = RegExp(
  r'(HELP\s*LINE|HELPLINE|TOLL|1800[\s\-]*\d|1860[\s\-]*\d|^\s*NOB\s*NO|RES\s*TEL)',
  caseSensitive: false,
);

bool _isLikelyHelplineOrServiceNumber(String digits, String lineUpper) {
  if (digits.length == 11 && digits.startsWith('1800')) return true;
  if (digits.length == 11 && digits.startsWith('1860')) return true;
  if (digits.length == 10 && digits.startsWith('1800')) return true;
  if (_helplineLine.hasMatch(lineUpper)) return true;
  if (digits.length >= 12 && digits.startsWith('91') && RegExp(r'TEL|MOB|NOB|PHONE', caseSensitive: false).hasMatch(lineUpper)) {
    return true;
  }
  return false;
}

String? _extractAccountNumber(List<String> lines, String? ifsc) {
  logPassbookScan('parser.account.lines', lines.length);
  final candidates = <_AcctCandidate>[];

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final u = line.toUpperCase();

    if (_skipAccountContext.hasMatch(u) && !_accountLabelHead.hasMatch(line)) {
      continue;
    }

    if (_accountLabelHead.hasMatch(line)) {
      logPassbookScan('parser.account.labelLine[$i]', line.length > 100 ? '${line.substring(0, 100)}…' : line);
      final tail = _valueAfterLabel(line);
      for (final d in _digitsFromFragment(tail)) {
        candidates.add(_AcctCandidate(d, 9, 'label_inline'));
      }
      for (final d in _digitsFromLine(line)) {
        candidates.add(_AcctCandidate(d, 8, 'label_line'));
      }
      if (i + 1 < lines.length) {
        final next = lines[i + 1];
        if (!_skipAccountContext.hasMatch(next.toUpperCase())) {
          for (final d in _digitsFromLine(next)) {
            candidates.add(_AcctCandidate(d, 10, 'after_label'));
          }
        }
      }
      if (i + 2 < lines.length) {
        final n2 = lines[i + 2];
        if (_isStrictAccountNumber(n2.replaceAll(RegExp(r'\s'), ''))) {
          for (final d in _digitsFromLine(n2)) {
            candidates.add(_AcctCandidate(d, 9, 'after_label_skip'));
          }
        }
      }
      // OCR often puts the account on a later line/column than the "Account Number" heading.
      for (var j = 3; j <= 10 && i + j < lines.length; j++) {
        final far = lines[i + j];
        final fu = far.toUpperCase();
        if (_skipAccountContext.hasMatch(fu) && !_accountLabelHead.hasMatch(far)) continue;
        for (final d in _digitsFromLine(far)) {
          candidates.add(_AcctCandidate(d, 11, 'after_label_far'));
        }
      }
      // Heading sometimes appears *after* the digit line (multi-column layout).
      for (var k = 1; k <= 15 && i - k >= 0; k++) {
        final prev = lines[i - k];
        final pu = prev.toUpperCase();
        if (_skipAccountContext.hasMatch(pu) && !_accountLabelHead.hasMatch(prev)) continue;
        for (final d in _digitsFromLine(prev)) {
          candidates.add(_AcctCandidate(d, 10, 'before_account_label'));
        }
      }
    }

    if (RegExp(r'\b(IFSC|IFS|IPSC)\b', caseSensitive: false).hasMatch(line)) {
      for (final d in _digitsFromLine(line)) {
        candidates.add(_AcctCandidate(d, 2, 'ifsc_line'));
      }
    }

    if (!_skipAccountContext.hasMatch(u)) {
      for (final d in _digitsFromLine(line)) {
        var sc = PassbookAccountScoring.digitRunOnLine(d, line, ifsc);
        if (_isLikelyHelplineOrServiceNumber(d, u)) sc -= 25;
        final cs = CandidateScore(d, sc, 'PassbookAccountScoring+helpline');
        logPassbookScan('[PassbookParser] candidate', '$cs source=global');
        candidates.add(_AcctCandidate(d, sc, 'global'));
      }
    }
  }

  if (candidates.isEmpty) {
    logPassbookScan('parser.account.chosen', '(none) pool=0');
    return null;
  }
  candidates.sort((a, b) {
    final c = b.score.compareTo(a.score);
    if (c != 0) return c;
    final s = _AcctCandidate.sourceRank(a.source).compareTo(_AcctCandidate.sourceRank(b.source));
    if (s != 0) return s;
    return b.digits.length.compareTo(a.digits.length);
  });
  logPassbookScan('parser.account.pool', candidates.length);
  for (var i = 0; i < candidates.length && i < 16; i++) {
    final x = candidates[i];
    logPassbookScan(
      'parser.account.rank[$i]',
      'digits=${x.digits} score=${x.score} source=${x.source}',
    );
  }
  for (final c in candidates) {
    if (_isStrictAccountNumber(c.digits)) {
      logPassbookScan('[PassbookParser] final selection', '${c.digits} score=${c.score} ${c.source}');
      logPassbookScan(
        'parser.account.chosen',
        'digits=${c.digits} score=${c.score} source=${c.source}',
      );
      return c.digits;
    }
  }
  logPassbookScan('[PassbookParser] candidate rejected', 'no ^[0-9]{9,18}\$ in pool');
  logPassbookScan('parser.account.chosen', '(none) no ^[0-9]{9,18}\$ match in pool');
  return null;
}

String _valueAfterLabel(String line) {
  final m = _accountLabelHead.firstMatch(line);
  if (m == null) return line;
  var rest = line.substring(m.end).trim();
  rest = rest.replaceFirst(RegExp(r'^[:\-–=]\s*'), '');
  return rest;
}

class _AcctCandidate {
  _AcctCandidate(this.digits, this.score, this.source);
  final String digits;
  final int score;
  final String source;

  /// Lower sorts first when scores tie (label wins over global).
  static int sourceRank(String source) {
    const order = [
      'label_inline',
      'after_label',
      'before_account_label',
      'after_label_far',
      'label_line',
      'after_label_skip',
      'ifsc_line',
      'global',
    ];
    final i = order.indexOf(source);
    return i >= 0 ? i : order.length;
  }
}

List<String> _digitsFromFragment(String fragment) {
  if (fragment.isEmpty) return const [];
  final normalized = TextCleaner.applyDigitOcrFixes(fragment);
  return _digitsFromLine(normalized);
}

List<String> _digitsFromLine(String line) {
  final out = <String>{};
  final re = RegExp(r'\d[\d\s\-_.]{5,40}\d');
  for (final m in re.allMatches(line)) {
    final d = m.group(0)!.replaceAll(RegExp(r'\D'), '');
    if (_isStrictAccountNumber(d)) out.add(d);
  }
  final compact = line.replaceAll(RegExp(r'\s'), '');
  for (final m in RegExp(r'[0-9]{9,18}').allMatches(compact)) {
    out.add(m.group(0)!);
  }
  final whole = line.replaceAll(RegExp(r'\D'), '');
  if (_isStrictAccountNumber(whole)) out.add(whole);
  return out.toList();
}


final _primaryNameLabelHead = RegExp(
  r'^\s*(NAME\s+OF\s*(THE\s+)?(ACCOUNT\s+)?HOLDER|ACCOUNT\s+HOLDER|'
  r'A/?C\.?\s*HOLDER|(CUSTOMER|CUSTONER|CUST[O0]MER)\s*NAME|DEPOSITOR|'
  r'FIRST\s*HOLDER|PRIMARY\s*HOLDER|'
  r'श्री|श्रीमती|SMT\.?|MR\.?|MRS\.?|MS\.?|M/S\.?|'
  r'NAM\s*E|NAME)\b',
  caseSensitive: false,
  unicode: true,
);

final _jointHolderNameLabel = RegExp(r'^\s*JOINT\s*HOLDER\b', caseSensitive: false);

bool _isJointHolderSlotOnly(String line) {
  return RegExp(r'^\s*JOINT\s*HOLDER\s*\d*\s*$', caseSensitive: false).hasMatch(line.trim());
}

final _skipNameLine = RegExp(
  r'^(IFSC|IPSC|MICR|BRANCH|ADDRESS|DATE|BALANCE|DEBIT|CREDIT|TRANSACTION|'
  r'CIF\b|CUSTOMER\s*ID|MOBILE|PHONE|EMAIL|NOMINEE|PAN\b|GST\b|JOINT\s*HOLDER\s*\d)',
  caseSensitive: false,
);

bool _isNameLabelStub(String s) {
  final t = s.trim().toLowerCase();
  return t == 'customer name' || t == 'custoner name' || t == 'name' || t == 'account holder' || t.isEmpty;
}

bool _isLikelyJointHolderLabelLine(String line) {
  final t = line.trim();
  return RegExp(r'^\s*JOINT\s*HOLDER\b', caseSensitive: false).hasMatch(t);
}

String? _extractAccountName(List<String> lines, String? accountDigits, String? ifsc) {
  logPassbookScan(
    'parser.name.start',
    'lines=${lines.length} acct=${accountDigits ?? '-'} ifsc=${ifsc ?? '-'}',
  );

  String? tryFromLabel(RegExp labelHead, String phase, {bool jointSlotSkip = false}) {
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (!labelHead.hasMatch(line)) continue;
      if (jointSlotSkip && _isJointHolderSlotOnly(line)) {
        logPassbookScan('[PassbookParser] label detected', 'skip joint slot $phase: $line');
        continue;
      }

      logPassbookScan('[PassbookParser] label detected', '$phase[$i] $line');
      final afterColon = _splitLabelValueFor(line, labelHead);
      logPassbookScan('parser.name.labelValue[$phase][$i]', afterColon ?? '(null)');
      if (afterColon != null && !_isNameLabelStub(afterColon) && _isPlausiblePersonName(afterColon)) {
        final out = _cleanName(_stripHonorifics(afterColon));
        logPassbookScan('[PassbookParser] final selection', '$phase fromLabelColon → $out');
        return out;
      }

      for (var j = 1; j <= 5 && i + j < lines.length; j++) {
        final rawNext = lines[i + j];
        if (phase == 'primary' && _isLikelyJointHolderLabelLine(rawNext)) {
          logPassbookScan('[PassbookParser] candidate rejected', 'jointHolderLabelNoise line=$rawNext');
          continue;
        }
        final n = _sanitizeNameCandidate(rawNext);
        logPassbookScan('parser.name.afterLabel[$phase][$i+$j]', 'sanitized=${n ?? '(null)'}');
        if (n == null) continue;
        if (_skipNameLine.hasMatch(n.toUpperCase())) {
          logPassbookScan('[PassbookParser] candidate rejected', 'skipNameLine');
          continue;
        }
        if (_isNameLabelStub(n)) {
          logPassbookScan('[PassbookParser] candidate rejected', 'stub');
          continue;
        }
        if (_isPlausiblePersonName(n)) {
          var merged = n;
          if (j + 1 <= 5 && i + j + 1 < lines.length) {
            final raw2 = lines[i + j + 1];
            if (!_isLikelyJointHolderLabelLine(raw2)) {
              final n2 = _sanitizeNameCandidate(raw2);
              if (n2 != null &&
                  !_skipNameLine.hasMatch(n2.toUpperCase()) &&
                  !_isNameLabelStub(n2) &&
                  n.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).isNotEmpty &&
                  n2.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length == 1 &&
                  n2.length >= 4 &&
                  RegExp(r'^[A-Za-z]+$', unicode: true).hasMatch(n2)) {
                final trial = '$n $n2';
                if (_isPlausiblePersonName(trial)) merged = trial;
              }
            }
          }
          final out = _cleanName(_stripHonorifics(merged));
          logPassbookScan('[PassbookParser] final selection', '$phase afterLabel j=$j → $out');
          return out;
        }
      }
    }
    return null;
  }

  final primary = tryFromLabel(_primaryNameLabelHead, 'primary');
  if (primary != null) return primary;

  final joint = tryFromLabel(_jointHolderNameLabel, 'joint', jointSlotSkip: true);
  if (joint != null) return joint;

  String? best;
  var bestScore = 0;
  for (var li = 0; li < lines.length; li++) {
    final line = lines[li];
    final u = line.toUpperCase();
    if (_ifscWord.hasMatch(u)) continue;
    if (_skipNameLine.hasMatch(u)) continue;
    if (accountDigits != null && line.replaceAll(RegExp(r'\D'), '') == accountDigits) continue;
    if (RegExp(r'^\d[\d\s\-_.]{6,}$').hasMatch(line)) continue;
    if (_accountLabelHead.hasMatch(line)) continue;
    if (_helplineLine.hasMatch(u)) continue;

    final sc = _personNameScore(line);
    if (sc > 0) {
      logPassbookScan('parser.name.heuristicLine[$li]', 'score=$sc line=${line.length > 100 ? '${line.substring(0, 100)}…' : line}');
    }
    if (sc > bestScore) {
      bestScore = sc;
      best = line;
    }
  }
  if (best != null && bestScore >= 4) {
    final out = _cleanName(_stripHonorifics(best));
    logPassbookScan('[PassbookParser] final selection', 'heuristic score=$bestScore → $out');
    return out;
  }
  logPassbookScan('[PassbookParser] candidate rejected', 'name heuristic bestScore=$bestScore');
  return null;
}

String? _sanitizeNameCandidate(String line) {
  var s = line.trim();
  s = s.replaceFirst(RegExp(r'^\d+[:.)\-]\s*'), '');
  s = s.replaceAll(RegExp(r'[^A-Za-z .\-]', unicode: true), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (s.length < 3) return null;
  return s;
}

String? _splitLabelValueFor(String line, RegExp labelHead) {
  final idx = line.indexOf(':');
  if (idx != -1) {
    return line.substring(idx + 1).trim();
  }
  final m = labelHead.firstMatch(line);
  if (m != null) {
    return line.substring(m.end).trim().replaceFirst(RegExp(r'^[:\-–=]\s*'), '');
  }
  return null;
}

String _stripHonorifics(String s) {
  return s.replaceFirst(RegExp(r'^\s*(MR\.?|MRS\.?|MS\.?|M/S\.?|NR\.?|SHRI\.?|SMT\.?|DR\.?)\s+', caseSensitive: false), '');
}

bool _isPlausiblePersonName(String s) {
  if (s.length < 2 || s.length > 80) return false;
  if (RegExp(r'\d{5,}').hasMatch(s)) return false;
  final words = s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.length >= 2) return true;
  return words.length == 1 && words[0].length >= 3 && RegExp(r'^[A-Za-z]+$', unicode: true).hasMatch(words[0]);
}

int _personNameScore(String line) {
  if (line.length < 3 || line.length > 80) return 0;
  var letters = 0;
  var digits = 0;
  for (final unit in line.runes) {
    final c = String.fromCharCode(unit);
    if (RegExp(r'[A-Za-z]', unicode: true).hasMatch(c)) letters++;
    if (RegExp(r'\d').hasMatch(c)) digits++;
  }
  if (letters < 3) return 0;
  if (digits > letters) return 0;
  var s = 1;
  final words = line.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  if (words >= 2) s += 2;
  if (words >= 3) s += 1;
  if (letters / (letters + digits + 1) > 0.55) s += 1;
  return s;
}

String _cleanName(String raw) {
  return raw.split(RegExp(r'\s+')).map((w) {
    if (w.isEmpty) return w;
    final lower = w.toLowerCase();
    return lower[0].toUpperCase() + lower.substring(1);
  }).join(' ');
}
