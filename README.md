# Card & Passbook Scanner

## Overview

Flutter app that scans payment cards and bank-style documents using **Google ML Kit** for on-device OCR, with **manually implemented** parsing (no third-party parsing libraries). State and DI use **GetX**; structure follows **Clean Architecture** (domain / data / presentation) as defined in `docs/PRD.md`.

## Libraries used

| Package | Role |
|---------|------|
| `google_mlkit_text_recognition` | OCR |
| `camera` | Live card preview + still capture |
| `image_picker` | Gallery and passbook camera capture |
| `permission_handler` | Runtime permissions |
| `get` | `GetMaterialApp`, `Get.put` / `Get.find` for `OcrService` |

## How to run

1. Clone the repository.
2. `flutter pub get`
3. Connect an Android device or start an emulator (Android is the primary target per assignment).
4. `flutter run`

## Architecture

- **`lib/domain/parsers/`** — Pure Dart parsing:
  - **Card:** `parseCard`, `fixOcrMistakes`, `LuhnValidator`.
  - **Passbook:** `parsePassbook` (plain OCR string → synthetic layout) and **`parsePassbookDocument`** (preferred: block/line layout from ML Kit).
  - **Passbook helpers:** `passbook_ocr_layout.dart` (`PassbookOcrDocument`, `PassbookOcrBlock`, `PassbookOcrLine`), `text_cleaner.dart` (layout + digit-fragment OCR fixes only), `scoring_engine.dart` (`PassbookAccountScoring`, IFSC prefix tie-break).
- **`lib/data/models/`** — `CardDetails`, `BankDetails`.
- **`lib/core/`** — `OcrService` (string OCR for cards; **`extractPassbookDocumentFromPath`** for passbooks), `passbook_mlkit_adapter.dart` (ML Kit → `PassbookOcrDocument`), theme, strings.
- **`lib/presentation/`** — MVC: `controllers/`, `views/`, and reusable `widgets/`.

## Parsing approach

- **Cards:** Regular expressions and string heuristics; Luhn is implemented by hand. Raw OCR is normalized in **`fixOcrMistakes`** in `card_parser.dart` before PAN/expiry/name extraction.
- **Passbooks:** ML Kit **`RecognizedText`** is mapped to **`PassbookOcrDocument`** (blocks → lines, cleaned with **`TextCleaner`**). **`parsePassbookDocument`** reads **`flattenedLines()`** for line-wise IFSC/account/name heuristics and **`fullText`** for IFSC blob fallback. Digit-heavy fragments use **`TextCleaner.applyDigitOcrFixes`** (no global S→5 on prose). Account candidates are scored with **`PassbookAccountScoring.digitRunOnLine`** (mobile / MICR / label-context penalties and bonuses). See `passbook_parser.dart` and `scoring_engine.dart` for details.

## Assumptions

- Card numbers may be 13–19 digits; Luhn selects a preferred candidate when multiple digit runs exist.
- IFSC follows `AAAA0XXXXXX` after stripping non-alphanumerics; known bank prefixes help when several candidates match.
- Account numbers are **9–18 digits** (`^[0-9]{9,18}$`); candidates are ranked by score, label proximity (including lines **before** an “Account Number” heading when OCR order is column-scrambled), and length tie-breaks so long retail accounts are preferred over `+91`-merged mobiles.
- Names are inferred from label lines (including OCR typos such as **Custoner** / **Account Nuaber**) or letter-heavy heuristics; lines that are clearly **Joint Holder** stubs after **Customer Name** are skipped when possible.

## What was skipped

- iOS verification beyond plist strings (assignment: Android mandatory).
- Backend / cloud OCR (not allowed).
- Third-party parsing libraries (not allowed).

## Tests

```bash
flutter test
```

Parser and Luhn coverage lives in `test/parsers_test.dart` per PRD.

## Android release APK (R8 / ML Kit)

Release minification can fail with **missing ML Kit script classes** (Chinese, Devanagari, Japanese, Korean) because `google_mlkit_text_recognition` lists them as `compileOnly` while still referencing them from Java. This project includes **`android/app/proguard-rules.pro`** with `-dontwarn` for those optional packages and wires it in **`android/app/build.gradle.kts`** (`proguardFiles` on the release build type). Latin-only OCR is unchanged.

## Debugging passbook OCR

The passbook flow runs **`OcrService.extractPassbookDocumentFromPath`** → **`parsePassbookDocument`**. Logs use the **`PassbookScan`** tag: OCR blocks, full text (chunked), layout line count, IFSC lines/windows/blob, account candidate ranking, and name label/heuristic steps.

- **Android:** `adb logcat -s flutter:I | grep PassbookScan`
- **Xcode:** filter the console for `PassbookScan`.

## Debugging card OCR

The card scanner logs verbose diagnostics under the **`CardScan`** tag (camera init, gallery/capture paths, full OCR text in chunks, parser steps, Luhn candidates, final `CardDetails`).

- **Android (logcat):** `adb logcat -s flutter:I | grep CardScan` (or use Android Studio Logcat with filter `CardScan`).
- **Xcode:** search the debug console for `CardScan`.
