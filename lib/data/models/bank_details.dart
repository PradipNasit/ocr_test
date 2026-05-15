class BankDetails {
  const BankDetails({
    this.accountHolderName,
    this.accountNumber,
    this.ifscCode,
  });

  final String? accountHolderName;
  final String? accountNumber;
  final String? ifscCode;

  bool get hasData =>
      (accountHolderName != null && accountHolderName!.trim().isNotEmpty) ||
      (accountNumber != null && accountNumber!.isNotEmpty) ||
      (ifscCode != null && ifscCode!.isNotEmpty);
}
