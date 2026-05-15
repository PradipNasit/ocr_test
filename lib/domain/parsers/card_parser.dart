import '../../core/utils/scan_debug_log.dart';
import '../../data/models/card_details.dart';
import 'luhn_validator.dart';

/// Normalizes obvious OCR noise before heuristics (PRD §10).
String fixOcrMistakes(String raw) {
  logCardScan('parser.fixOcrMistakes.in', 'len=${raw.length}');
  var t = raw.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  t = t.replaceAll(RegExp(r'[ \t]+'), ' ');
  final out = t.trim();
  logCardScan('parser.fixOcrMistakes.out', 'len=${out.length}');
  return out;
}

CardDetails parseCard(String rawText) {
  logCardScan('parser.parseCard.start', 'rawLen=${rawText.length}');
  logCardScanLong('parser.parseCard.rawInput', rawText);

  final text = fixOcrMistakes(rawText);
  if (text.isEmpty) {
    logCardScan('parser.parseCard', 'empty after normalize → empty CardDetails');
    return const CardDetails();
  }

  final expiry = _parseExpiry(text);
  logCardScan('parser.parseCard.expiry', expiry ?? '(none)');

  final pan = _pickPanCandidate(text);
  logCardScan('parser.parseCard.pan', pan ?? '(none)');

  final luhnOk = pan != null && LuhnValidator.isValidCard(pan);
  logCardScan('parser.parseCard.luhn', 'pan=${pan != null} valid=$luhnOk');

  final name = _parseHolderName(text, pan);
  logCardScan('parser.parseCard.name', name ?? '(none)');

  final valid = pan != null && LuhnValidator.isValidCard(pan);

  final result = CardDetails(
    cardNumber: pan,
    maskedCardNumber: pan != null ? LuhnValidator.maskCardNumber(pan) : null,
    expiryDate: expiry,
    cardHolderName: name,
    isValid: valid,
  );
  logCardScan(
    'parser.parseCard.result',
    'hasData=${result.hasData} isValid=${result.isValid} masked=${result.maskedCardNumber}',
  );
  return result;
}

final _expirySlash4y = RegExp(
  r'(?:^|[^\d])(0[1-9]|1[0-2])\s*[/\-]\s*(\d{4})(?:[^\d]|$)',
  multiLine: true,
);
final _expirySlash = RegExp(
  r'(?:^|[^\d])(0[1-9]|1[0-2])\s*[/\-]\s*(\d{2})(?:[^\d]|$)',
  multiLine: true,
);
final _expiryCompact = RegExp(
  r'(?:^|[^\d])(0[1-9]|1[0-2])(\d{2})(?:[^\d]|$)',
  multiLine: true,
);

String? _parseExpiry(String text) {
  final m4 = _expirySlash4y.firstMatch(text);
  if (m4 != null) {
    final mm = m4.group(1)!;
    final yyyy = m4.group(2)!;
    if (yyyy.length == 4) {
      final out = '$mm/${yyyy.substring(2)}';
      logCardScan('parser._parseExpiry', 'matched MM/YYYY → $out');
      return out;
    }
  }
  for (final re in [_expirySlash, _expiryCompact]) {
    final m = re.firstMatch(text);
    if (m != null) {
      final mm = m.group(1)!;
      var yy = m.group(2)!;
      if (yy.length == 4) yy = yy.substring(yy.length - 2);
      if (yy.length != 2) continue;
      final out = '$mm/$yy';
      logCardScan('parser._parseExpiry', 'matched ${re.pattern} → $out');
      return out;
    }
  }
  logCardScan('parser._parseExpiry', 'no match');
  return null;
}

bool _digitHeavyLine(String line) {
  var digits = 0;
  var letters = 0;
  for (final unit in line.runes) {
    final c = String.fromCharCode(unit);
    if (RegExp(r'\d').hasMatch(c)) {
      digits++;
    } else if (RegExp(r'[A-Za-z]', unicode: true).hasMatch(c)) {
      letters++;
    }
  }
  return digits >= 8 && digits >= letters;
}

/// Maps common ML Kit / OCR confusions to digits (PAN context only — used on digit-heavy lines and in gap runs).
String? _ocrCharToPanDigit(String c) {
  if (RegExp(r'\d').hasMatch(c)) return c;
  switch (c) {
    case 'O':
    case 'o':
      return '0';
    case 'l':
    case 'I':
    case '|':
    case '!':
    case 'i':
      return '1';
    case 'S':
    case 's':
      return '5';
    case 'Z':
    case 'z':
      return '2';
    case 'B':
      return '8';
    case 'G':
      return '6';
    default:
      return null;
  }
}

String _mapConfusedToDigits(String line) {
  final buf = StringBuffer();
  for (final unit in line.runes) {
    final c = String.fromCharCode(unit);
    final d = _ocrCharToPanDigit(c);
    if (d != null) buf.write(d);
  }
  return buf.toString();
}

List<String> _digitRunsWithSmallGaps(String input) {
  final results = <String>[];
  final cur = StringBuffer();
  var gap = 0;

  void flush() {
    final s = cur.toString();
    if (s.length >= 13 && s.length <= 19) results.add(s);
    cur.clear();
    gap = 0;
  }

  for (final unit in input.runes) {
    final c = String.fromCharCode(unit);
    final mapped = _ocrCharToPanDigit(c);
    if (mapped != null) {
      if (gap > 1) flush();
      cur.write(mapped);
      gap = 0;
    } else if (c == ' ' || c == '-' || c == '/' || c == '\n') {
      if (cur.isNotEmpty) gap++;
    } else {
      flush();
    }
  }
  flush();
  return results;
}

void _collectPanCandidates(String text, Set<String> candidates) {
  for (final line in text.split(RegExp(r'[\r\n]+'))) {
    candidates.addAll(_digitRunsWithSmallGaps(line));
    if (_digitHeavyLine(line)) {
      final confused = _mapConfusedToDigits(line);
      if (confused.length >= 13 && confused.length <= 19) {
        candidates.add(confused);
      }
    }
  }
  candidates.addAll(_digitRunsWithSmallGaps(text.replaceAll('\n', ' ')));
}

int _panScore(String digits) {
  var s = 0;
  if (digits.length == 16) s += 3;
  if (digits.length == 15) s += 2;
  if (digits.length == 13 || digits.length == 19) s += 1;
  return s;
}

/// Prefer Luhn-valid PAN; else longest 13–19 digit candidate for error UI (PRD §10).
String? _pickPanCandidate(String text) {
  final candidates = <String>{};
  _collectPanCandidates(text, candidates);
  logCardScan('parser._pickPanCandidate.rawCandidates', candidates.length);
  for (final c in candidates) {
    logCardScan('  candidate', c);
  }

  final normalized = <String>{};
  for (final c in candidates) {
    normalized.add(c.replaceAll(RegExp(r'\D'), ''));
  }
  logCardScan('parser._pickPanCandidate.normalized', normalized.join(', '));

  final valids = normalized.where((d) => d.length >= 13 && d.length <= 19 && LuhnValidator.isValidCard(d)).toList();
  logCardScan('parser._pickPanCandidate.luhnValids', valids.join(', '));

  if (valids.isNotEmpty) {
    valids.sort((a, b) {
      final sa = _panScore(a);
      final sb = _panScore(b);
      if (sa != sb) return sb.compareTo(sa);
      return b.length.compareTo(a.length);
    });
    logCardScan('parser._pickPanCandidate.chosen', 'Luhn-valid → ${valids.first}');
    return valids.first;
  }

  final fallback = normalized.where((d) => d.length >= 13 && d.length <= 19).toList();
  logCardScan('parser._pickPanCandidate.fallbackPool', fallback.join(', '));
  if (fallback.isEmpty) {
    logCardScan('parser._pickPanCandidate.chosen', '(none)');
    return null;
  }
  fallback.sort((a, b) => b.length.compareTo(a.length));
  logCardScan('parser._pickPanCandidate.chosen', 'fallback (invalid Luhn?) → ${fallback.first}');
  return fallback.first;
}

final _junkNamePrefixes = RegExp(
  r'^(valid|thru|expires|exp|from|card|member|since|gold|platinum|debit|credit|bank)\b',
  caseSensitive: false,
);

bool _looksLikeExpiryLine(String line) =>
    _expirySlash4y.hasMatch(line) || _expirySlash.hasMatch(line) || _expiryCompact.hasMatch(line);

String? _parseHolderName(String text, String? panDigits) {
  final lines = text.split(RegExp(r'[\r\n]+')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
  logCardScan('parser._parseHolderName.lines', lines.length);

  for (var i = 0; i < lines.length; i++) {
    final lower = lines[i].toLowerCase();
    if (RegExp(r'^(name|cardholder|card holder|embossed name)\b').hasMatch(lower)) {
      logCardScan('parser._parseHolderName.labelHit', lines[i]);
      final colon = lines[i].indexOf(':');
      if (colon != -1) {
        final n = lines[i].substring(colon + 1).trim();
        if (_isPlausibleName(n)) {
          logCardScan('parser._parseHolderName.fromColon', n);
          return _titleCaseName(n);
        }
      }
      if (i + 1 < lines.length) {
        final n = lines[i + 1];
        if (_isPlausibleName(n)) {
          logCardScan('parser._parseHolderName.afterLabel', n);
          return _titleCaseName(n);
        }
      }
    }
  }

  String? best;
  var bestScore = 0;
  for (final line in lines) {
    if (_junkNamePrefixes.hasMatch(line)) continue;
    if (_looksLikeExpiryLine(line)) continue;
    if (panDigits != null && line.replaceAll(RegExp(r'\D'), '').contains(panDigits)) continue;
    final compact = line.replaceAll(RegExp(r'\s'), '');
    if (RegExp(r'^\d{13,19}$').hasMatch(compact)) continue;

    final score = _nameLineScore(line);
    if (score > bestScore) {
      bestScore = score;
      best = line;
    }
  }

  if (best != null && bestScore >= 3) {
    logCardScan('parser._parseHolderName.heuristic', 'score=$bestScore line=$best');
    return _titleCaseName(best);
  }
  logCardScan('parser._parseHolderName', '(none)');
  return null;
}

bool _isPlausibleName(String s) {
  if (s.length < 3 || s.length > 40) return false;
  if (RegExp(r'\d{4,}').hasMatch(s)) return false;
  final words = s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  return words.length >= 2;
}

int _nameLineScore(String line) {
  if (line.length < 3 || line.length > 40) return 0;
  var letters = 0;
  var digits = 0;
  for (final unit in line.runes) {
    final c = String.fromCharCode(unit);
    if (RegExp(r'[A-Za-z]', unicode: true).hasMatch(c)) letters++;
    if (RegExp(r'\d').hasMatch(c)) digits++;
  }
  if (letters < 3) return 0;
  if (digits > letters) return 0;
  final words = line.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
  var score = 1;
  if (words >= 2) score += 2;
  if (letters / (letters + digits + 1) > 0.65) score += 1;
  return score;
}

String _titleCaseName(String raw) {
  return raw.split(RegExp(r'\s+')).map((w) {
    if (w.isEmpty) return w;
    final lower = w.toLowerCase();
    return lower[0].toUpperCase() + lower.substring(1);
  }).join(' ');
}
