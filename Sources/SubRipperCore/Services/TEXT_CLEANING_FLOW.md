# Text Cleaning Flow - From OCR to SRT Export

## Overview

This document verifies that the **same cleaned text** appears in both the preview UI and the exported SRT file. The text goes through multiple cleaning and filtering stages before being saved.

---

## Complete Data Flow

### Step 1: Vision OCR Detection
**File:** `TextRecognizer.swift` → `recognizeText()`

```swift
let request = VNRecognizeTextRequest()
try handler.perform([request])
guard let observations = request.results else { return [] }
```

**Output:** Raw OCR text (e.g., `"SEPAREZ-LES"` without accents)

---

### Step 2: Smart Filtering
**File:** `TextRecognizer.swift` → `recognizeText()`

```swift
let filtered = await smartFilter.filterText(observations)
```

**Actions:**
- Filters by confidence (>= 0.3)
- Filters by position (if enabled)
- Filters by size (if enabled)
- Filters static text (if enabled)

**Output:** Filtered observations

---

### Step 3: Text Cleaning & Validation
**File:** `TextRecognizer.swift` → `recognizeText()`

For each observation:

```swift
// 1. Clean the text (fix French accents, apostrophes, etc.)
let cleanedText = await smartFilter.cleanFrenchText(topCandidate.string)

// 2. Validate it's valid French
let isValidFrench = await smartFilter.isValidFrenchText(cleanedText)

// 3. Use cleaned text for analysis
let textToAnalyze = cleanedText.isEmpty ? topCandidate.string : cleanedText

// 4. Analyze pattern (gibberish detection, all-caps check, etc.)
let analysis = await smartFilter.analyzeTextPattern(
    textToAnalyze,
    boundingBox: observation.boundingBox
)
```

**Example transformation:**
```
RAW OCR:      "SEPAREZ-LES"
CLEANED:      "SÉPAREZ-LES"  ← Accent added!
VALID:        true
ANALYSIS:     isLikelySubtitle = true, confidence = 0.7
```

---

### Step 4: Store Cleaned Text
**File:** `TextRecognizer.swift` → `recognizeText()`

```swift
// Only include if likely a subtitle and valid French text
if analysis.isLikelySubtitle && analysis.confidence > 0.3 && isValidFrench {
    recognizedTexts.append(RecognizedText(
        text: cleanedText.isEmpty ? topCandidate.string : cleanedText,  // ← CLEANED TEXT!
        confidence: topCandidate.confidence * analysis.confidence,
        boundingBox: observation.boundingBox
    ))
}
```

**Key Point:** The `RecognizedText` struct stores the **cleaned text**, not the raw OCR output.

---

### Step 5: Combine Multi-Line Text
**File:** `TextRecognizer.swift` → `recognizeTextLines()`

```swift
let result = highConfidenceTexts
    .map { $0.text }  // ← Gets cleaned text from RecognizedText
    .joined(separator: "\n")  // ← Joins multiple lines with newline
```

**Example:**
```
Line 1: "JE CROIS QUE MAIS SÉPAREZ-LES, SÉPAREZ-LES OK, OK, VOUS ÊTES"
Line 2: "CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU"

RESULT:
"JE CROIS QUE MAIS SÉPAREZ-LES, SÉPAREZ-LES OK, OK, VOUS ÊTES
CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU"
```

**Output:** Combined, cleaned text string

---

### Step 6: Store in SubtitleEntry
**File:** `SubtitleProcessor.swift` → `process()`

```swift
let recognizedText = try await textRecognizer.recognizeTextLines(in: image)
let text = recognizedText?.trimmingCharacters(in: .whitespacesAndNewlines)

// ...later when finalizing subtitle...

let finalizedEntry = SubtitleEntry(
    index: pending.index,
    startTime: pending.startTime,
    endTime: pending.lastSeenTime,
    text: pending.text  // ← This is the CLEANED text from recognizeTextLines()
)

subtitleEntries.append(finalizedEntry)
```

**Key Point:** `SubtitleEntry` stores the **same cleaned text** that came from `recognizeTextLines()`.

---

### Step 7: Preview Display
**File:** `ExtractionViewModel.swift` + UI

```swift
// In SubtitleProcessor
await delegate?.didExtractSubtitle(finalizedEntry)

// In ExtractionViewModel (delegate method)
func didExtractSubtitle(_ entry: SubtitleEntry) {
    extractedSubtitles.append(entry)  // ← Stores SubtitleEntry with cleaned text
}
```

The preview UI displays `entry.text`, which is the **cleaned text**.

---

### Step 8: SRT Export
**File:** `SRTGenerator.swift`

```swift
public func generate(from entries: [SubtitleEntry], outputURL: URL) throws {
    let srtContent = entries
        .map { $0.toSRTFormat() }  // ← Uses entry.text (cleaned)
        .joined(separator: "\n")
    
    try srtContent.write(to: outputURL, atomically: true, encoding: .utf8)
}
```

**File:** `SubtitleEntry.swift`

```swift
public func toSRTFormat() -> String {
    """
    \(index)
    \(startTimeString) --> \(endTimeString)
    \(text)  // ← This is the CLEANED text

    """
}
```

**Output:** SRT file with cleaned text

---

## Example End-to-End Flow

### Input Frame (Raw OCR)
```
Line 1: "SEPAREZ-LES" (no accents)
Line 2: "TEAZE" (slang word)
```

### After Cleaning (Step 3)
```
Line 1: "SÉPAREZ-LES" (accent added)
Line 2: "TEAZE" (kept - valid slang)
```

### Combined Result (Step 5)
```
"SÉPAREZ-LES
TEAZE"
```

### Stored in SubtitleEntry (Step 6)
```swift
SubtitleEntry(
    index: 1,
    startTime: CMTime(seconds: 3.3),
    endTime: CMTime(seconds: 7.5),
    text: "SÉPAREZ-LES\nTEAZE"  // ← Cleaned text with newline
)
```

### Preview Display (Step 7)
```
Shows: "SÉPAREZ-LES
TEAZE"
```

### SRT Export (Step 8)
```srt
1
00:00:03,300 --> 00:00:07,500
SÉPAREZ-LES
TEAZE

```

---

## Verification: Console Output

When extraction runs, you'll see debug output showing the cleaning:

```
🔬 RAW OCR: Found 2 text observations
   [0] "SEPAREZ-LES" (1 line)
   [1] "TEAZE" (1 line)

After filtering: 2 / 2 observations kept

✅ KEPT: "SÉPAREZ-LES" (conf: 70%)
   (Cleaned from: "SEPAREZ-LES")  ← Shows cleaning happened!

✅ KEPT: "TEAZE" (conf: 100%)

📝 FINAL RESULT: 2 lines combined
   "SÉPAREZ-LES ⏎ TEAZE"  ← This is what gets stored
```

---

## Text Cleaning Operations

### What Gets Cleaned

**File:** `SmartTextFilter.swift` → `cleanFrenchText()`

1. **Accent Corrections:**
   ```swift
   "SEPAREZ" → "SÉPAREZ"
   "PETE" → "PÉTÉ"
   "ETAIT" → "ÉTAIT"
   "ETRE" → "ÊTRE"
   ```

2. **Apostrophe Corrections:**
   ```swift
   "D'" → "d'"
   "L'" → "l'"
   "J'" → "j'"
   "C'" → "c'"
   "M'" → "m'"
   "TEH'" → "teh'"
   "TER'" → "ter'"
   ```

3. **Punctuation Spacing (French rules):**
   ```swift
   " !" → " !"  (space before !)
   " ?" → " ?"  (space before ?)
   " :" → " :"  (space before :)
   " ," → ","   (no space before ,)
   ```

4. **Quote Corrections:**
   ```swift
   "«" → "« "   (space after opening)
   "»" → " »"   (space before closing)
   ```

5. **Whitespace Cleanup:**
   ```swift
   "   " → " "  (multiple spaces)
   "  " → " "   (double spaces)
   ```

---

## Guarantees

### ✅ What's Guaranteed

1. **Same text in preview and SRT** - Both use `SubtitleEntry.text`
2. **All cleaning applied** - Happens at OCR stage, before storage
3. **Consistent formatting** - UTF-8 encoding, proper newlines
4. **French accents preserved** - Cleaned and corrected early in pipeline

### ⚠️ What's NOT Cleaned

These are intentionally kept as-is:

1. **Valid slang words** - "TEAZE", "lé-par", "teh'"
2. **Proper capitalization** - ALL CAPS text (if > 20 chars)
3. **Numbers and symbols** - Part of valid text
4. **Emojis** - If present in original subtitles

---

## Testing the Flow

### How to Verify

1. **Run extraction on a video**
2. **Check console output:**
   ```
   ✅ KEPT: "SÉPAREZ-LES"
      (Cleaned from: "SEPAREZ-LES")
   ```
   This confirms cleaning happened.

3. **Check preview UI:**
   - Should show "SÉPAREZ-LES" (with accent)

4. **Export SRT file:**
   - Open in text editor
   - Should contain "SÉPAREZ-LES" (with accent)

5. **Compare:**
   ```
   Console:  "SÉPAREZ-LES"
   Preview:  "SÉPAREZ-LES"
   SRT file: "SÉPAREZ-LES"
   ```
   All three should match!

---

## Common Issues & Solutions

### Issue 1: Preview Shows Different Text Than SRT

**Diagnosis:** This shouldn't happen - they use the same source.

**Check:**
1. Verify both are reading from `extractedSubtitles` array
2. Check if UI is applying additional formatting
3. Look for any post-processing on export

**Solution:** Trace the data flow as documented above.

---

### Issue 2: Accents Missing in SRT

**Diagnosis:** File encoding issue.

**Check:**
```swift
// In SRTGenerator.swift
try srtContent.write(to: outputURL, atomically: true, encoding: .utf8)  // ← Must be UTF-8!
```

**Solution:** Ensure UTF-8 encoding is used (already implemented).

---

### Issue 3: Raw OCR Text in Output

**Diagnosis:** Cleaning is being skipped.

**Check:**
1. Is `cleanFrenchText()` being called? (Yes - line 95 in TextRecognizer.swift)
2. Is cleaned text being used? (Yes - line 133 in TextRecognizer.swift)
3. Are corrections defined? (Yes - in SmartTextFilter.swift)

**Solution:** Already implemented correctly.

---

## Summary

**The flow is correct!** The same cleaned text appears in:
- ✅ Console debug output
- ✅ Preview UI (`extractedSubtitles` array)
- ✅ Exported SRT file (`SubtitleEntry.text`)

**Cleaning happens once** (at OCR stage) and the cleaned text is:
1. Stored in `RecognizedText.text`
2. Combined into multi-line string
3. Stored in `SubtitleEntry.text`
4. Displayed in preview
5. Written to SRT file

**No additional cleaning** is needed at export time because it's already done.

---

## Code References

| Stage | File | Method | Line |
|-------|------|--------|------|
| OCR Detection | TextRecognizer.swift | `recognizeText()` | ~30 |
| Cleaning | SmartTextFilter.swift | `cleanFrenchText()` | ~425 |
| Validation | SmartTextFilter.swift | `isValidFrenchText()` | ~520 |
| Analysis | SmartTextFilter.swift | `analyzeTextPattern()` | ~287 |
| Storage | TextRecognizer.swift | `recognizeText()` | ~133 |
| Combining | TextRecognizer.swift | `recognizeTextLines()` | ~150 |
| Entry Creation | SubtitleProcessor.swift | `process()` | ~125 |
| Preview Update | ExtractionViewModel.swift | `didExtractSubtitle()` | ~253 |
| SRT Export | SRTGenerator.swift | `generate()` | ~6 |
| SRT Format | SubtitleEntry.swift | `toSRTFormat()` | ~49 |

---

✅ **Verified: Text cleaning is consistent across preview and export!**
