import 'package:credit_card_check/domain/parsers/card_parser.dart';
import 'package:credit_card_check/domain/parsers/luhn_validator.dart';
import 'package:credit_card_check/domain/parsers/passbook_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LuhnValidator', () {
    test('valid card passes', () {
      expect(LuhnValidator.isValidCard('4242424242424242'), isTrue);
    });

    test('invalid checksum fails', () {
      expect(LuhnValidator.isValidCard('4242424242424243'), isFalse);
    });

    test('spaces ignored', () {
      expect(LuhnValidator.isValidCard('4242 4242 4242 4242'), isTrue);
    });

    test('short number fails', () {
      expect(LuhnValidator.isValidCard('424242424242'), isFalse);
    });

    test('mask shows last four', () {
      expect(LuhnValidator.maskCardNumber('4242424242424242'), 'XXXX XXXX XXXX 4242');
    });
  });

  group('parseCard', () {
    test('extracts PAN, expiry, name', () {
      const raw = '''
BANK CARD
4242 4242 4242 4242
Valid Thru 12/29
JANE Q CARDHOLDER
''';
      final d = parseCard(raw);
      expect(d.cardNumber, '4242424242424242');
      expect(d.expiryDate, '12/29');
      expect(d.cardHolderName, isNotNull);
      expect(d.isValid, isTrue);
      expect(d.maskedCardNumber, 'XXXX XXXX XXXX 4242');
    });

    test('handles compact expiry', () {
      const raw = '4242 4242 4242 4242\nEXP 0526\nROHIT KUMAR';
      final d = parseCard(raw);
      expect(d.cardNumber, '4242424242424242');
      expect(d.expiryDate, '05/26');
    });

    test('MM/YYYY expiry collapses to MM/YY', () {
      const raw = '4242424242424242\n12/2029';
      final d = parseCard(raw);
      expect(d.expiryDate, '12/29');
    });

    test('isValid false when only invalid long number', () {
      const raw = '4242424242424243';
      final d = parseCard(raw);
      expect(d.isValid, isFalse);
    });

    test('OCR S/s misread as 5 on spaced PAN', () {
      const raw = 'S334 6700 2965 2761';
      final d = parseCard(raw);
      expect(d.cardNumber, '5334670029652761');
      expect(d.isValid, isTrue);
    });
  });

  group('parsePassbook', () {
    test('extracts IFSC, account, name', () {
      const raw = '''
STATE BANK OF INDIA
Name : Priya Sharma
A/C No : 30123456789
IFSC : SBIN0123456
''';
      final b = parsePassbook(raw);
      expect(b.ifscCode, 'SBIN0123456');
      expect(b.accountNumber, '30123456789');
      expect(b.accountHolderName, isNotNull);
      expect(b.hasData, isTrue);
    });

    test('handles missing IFSC', () {
      const raw = '''
Name : Amit Verma
Account No : 11223344556677
''';
      final b = parsePassbook(raw);
      expect(b.ifscCode, isNull);
      expect(b.hasData, isTrue);
    });

    test('hasData false on empty', () {
      expect(parsePassbook('').hasData, isFalse);
    });

    test('Axis-style IPSC line + UTIB IFSC value', () {
      const raw = '''
IPSC Code
:UTIBO003732
MICR Code
:395211033
Res Tel No
:+91()9714961893
Account Nuaber
917010000000031
Customer Name
2:NASTIT PRADIP
JAGDISHBHAI
''';
      final b = parsePassbook(raw);
      expect(b.ifscCode, 'UTIB0003732');
      expect(b.accountNumber, '917010000000031');
      expect(b.accountHolderName, isNotNull);
      expect(b.accountHolderName!.toUpperCase(), contains('PRADIP'));
    });

    test('Axis OCR: mobile +15-digit account before Account Nuaber heading', () {
      const raw = '''
IPSC Code
MICR Code
Swift Code
:UTIBO003732
:395211033
AXISINBB047
Customer Name
Joint Holder ItitoRR0
2:NASTIT PRADIP
JAGDISHBHAI
:891917784Se
:919010038493108i
Customer Id
Branch Address
Account Nuaber
Account Type:Savings Account
''';
      final b = parsePassbook(raw);
      expect(b.ifscCode, 'UTIB0003732');
      expect(b.accountNumber, '919010038493108');
      expect(b.accountHolderName, isNotNull);
      expect(b.accountHolderName!.toUpperCase(), contains('PRADIP'));
      expect(b.accountHolderName!.toUpperCase(), contains('JAGDISHBHAI'));
    });

    test('SBI-style spaced IFSC + helpline must not win account', () {
      const raw = '''
HELP LINE 1800 425 3800
IFSC:SB INOO13469
Account No
34852270533
Customer Name: Nr. ARPIT DINESHBHAI VEKARIYA
''';
      final b = parsePassbook(raw);
      expect(b.ifscCode, 'SBIN0013469');
      expect(b.accountNumber, '34852270533');
      expect(b.accountHolderName, isNotNull);
      expect(b.accountHolderName!.toUpperCase(), contains('ARPIT'));
    });
  });
}
