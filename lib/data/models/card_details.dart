class CardDetails {
  const CardDetails({
    this.cardNumber,
    this.maskedCardNumber,
    this.expiryDate,
    this.cardHolderName,
    this.isValid = false,
  });

  /// PAN digits only (no spaces), when detected.
  final String? cardNumber;

  /// Display form per product rules (see [LuhnValidator.maskCardNumber]).
  final String? maskedCardNumber;

  /// Normalized expiry, typically `MM/YY`.
  final String? expiryDate;

  final String? cardHolderName;

  /// `true` when [cardNumber] passes Luhn; `false` when missing or failing.
  final bool isValid;

  bool get hasData =>
      cardNumber != null ||
      expiryDate != null ||
      (cardHolderName != null && cardHolderName!.trim().isNotEmpty);
}
