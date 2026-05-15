import 'dart:developer' as developer;

const _tagCard = 'CardScan';
const _tagPassbook = 'PassbookScan';
const _chunkSize = 1800;

void _emit(String tag, String message, [Object? detail]) {
  final buf = StringBuffer(message);
  if (detail != null) {
    buf.write(' | ');
    buf.write(detail);
  }
  developer.log(buf.toString(), name: tag);
}

/// Verbose logs for the card pipeline (filter logcat / Xcode console by `CardScan`).
void logCardScan(String message, [Object? detail]) {
  _emit(_tagCard, message, detail);
}

/// Logs long strings in chunks so nothing is truncated by the console.
void logCardScanLong(String title, String body) {
  logCardScan('$title (length=${body.length})');
  if (body.isEmpty) {
    logCardScan('  (empty)');
    return;
  }
  for (var i = 0; i < body.length; i += _chunkSize) {
    final end = (i + _chunkSize > body.length) ? body.length : i + _chunkSize;
    logCardScan('  [$i–${end - 1}]', body.substring(i, end));
  }
}

/// Verbose logs for the passbook pipeline (filter by `PassbookScan`).
void logPassbookScan(String message, [Object? detail]) {
  _emit(_tagPassbook, message, detail);
}

void logPassbookScanLong(String title, String body) {
  logPassbookScan('$title (length=${body.length})');
  if (body.isEmpty) {
    logPassbookScan('  (empty)');
    return;
  }
  for (var i = 0; i < body.length; i += _chunkSize) {
    final end = (i + _chunkSize > body.length) ? body.length : i + _chunkSize;
    logPassbookScan('  [$i–${end - 1}]', body.substring(i, end));
  }
}
