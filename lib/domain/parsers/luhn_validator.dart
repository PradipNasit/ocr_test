abstract final class LuhnValidator {
  /// Validates card number using the Luhn algorithm; non-digits are ignored.
  static bool isValidCard(String cardNumber) {
    final clean = cardNumber.replaceAll(RegExp(r'\D'), '');
    if (clean.length < 13 || clean.length > 19) return false;

    var sum = 0;
    var isEven = false;
    for (var i = clean.length - 1; i >= 0; i--) {
      var digit = int.parse(clean[i]);
      if (isEven) {
        digit *= 2;
        if (digit > 9) digit -= 9;
      }
      sum += digit;
      isEven = !isEven;
    }
    return sum % 10 == 0;
  }

  /// Masks PAN for UI — last four digits visible (PRD §6.1 format).
  static String maskCardNumber(String cardNumber) {
    final clean = cardNumber.replaceAll(RegExp(r'\D'), '');
    if (clean.length < 4) return cardNumber;
    final lastFour = clean.substring(clean.length - 4);
    return 'XXXX XXXX XXXX $lastFour';
  }
}
