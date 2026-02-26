# French Subtitle Extraction - Verification Checklist

## ✅ Pre-Flight Checklist

Before running your extraction, verify:

### 1. Language Configuration
```swift
// ✅ CORRECT:
languages: ["fr-FR", "en-US"]  // French first

// ❌ WRONG:
languages: ["en-US"]           // No French support
languages: ["fr"]              // Use ISO codes: fr-FR
```

### 2. Recognition Level
```swift
// ✅ CORRECT:
recognitionLevel: .accurate    // Required for accents

// ❌ WRONG:
recognitionLevel: .fast        // Misses accents
```

### 3. Preprocessing Mode
```swift
// ✅ RECOMMENDED:
preprocessingMode: .binarize   // Clean text

// ✅ ALSO GOOD:
preprocessingMode: .aggressive // Very noisy videos

// ⚠️ USE WITH CAUTION:
preprocessingMode: .none       // Only for perfect videos
```

### 4. Files Updated
- [ ] `SmartTextFilter.swift` - Has French cleaning methods
- [ ] `TextRecognizer.swift` - Uses French validation
- [ ] `SubtitleEntry.swift` - Has duration validation
- [ ] `ImagePreprocessor.swift` - Added to project
- [ ] `Shaders.metal` - Added to project

---

## 🧪 Testing Your Setup

### Test 1: Console Output Verification

Run your extraction and check console for:

```
✅ Expected Output:
🔬 RAW OCR: Found 2 text observations (Languages: fr-FR, en-US)
   [0] "J'ai pété" at Y=0.60 (conf: 85%)
   After filtering: 2 / 2 observations kept
   ✅ KEPT: "J'ai pété" (conf: 85%)
      (Cleaned from: "J'AI PETE")
   📊 Final: 2 subtitle candidates
```

```
❌ Problem Indicators:
🔬 RAW OCR: Found 2 text observations
   [0] "J'AI PETE" at Y=0.60 (conf: 85%)  // No accent
   ❌ REJECTED: "J'AI PETE" (validFrench: false)
```

**If you see no language in parentheses**, languages aren't being set!

### Test 2: Accent Detection Test

Create a simple test:

```swift
func testFrenchAccents() async {
    // Use a frame with known French text: "café"
    let testFrame = extractSingleFrame(at: 10.0)  // Your method
    
    let recognizer = TextRecognizer(
        languages: ["fr-FR"],
        recognitionLevel: .accurate,
        preprocessingMode: .binarize
    )
    
    let text = try? await recognizer.recognizeTextLines(in: testFrame)
    print("Detected: \(text ?? "nil")")
    
    // ✅ Should output: "café" (with accent)
    // ❌ If outputs: "cafe" (no accent) → Check language setting
}
```

### Test 3: Duration Validation Test

Check your SRT output for zero-duration entries:

```bash
# In Terminal:
grep -E "\d\d:\d\d:\d\d,\d\d\d --> \d\d:\d\d:\d\d,\d\d\d" subtitles.srt | \
awk '{if ($1 == $3) print "Zero-duration at " $1}'
```

**Expected**: No output (no zero-duration entries)
**If you get output**: `SubtitleEntry.swift` not updated

### Test 4: French Character Validation

Check if your SRT has proper French characters:

```bash
# Check for accents in SRT:
grep -o "[àâäéèêëïîôùûüÿœæçÀÂÄÉÈÊËÏÎÔÙÛÜŸŒÆÇ]" subtitles.srt | sort | uniq -c

# Expected output (example):
#   15 é
#    8 à
#    3 ç
#    2 è
```

**If no accents found**: Language not set to `fr-FR`

---

## 🐛 Common Issues & Quick Fixes

### Issue 1: No Accents in Output

**Symptoms**:
```
cafe (should be café)
ete (should be été)
```

**Diagnosis**:
```swift
// Check your initialization:
print("Languages: \(languages)")  // Should print: ["fr-FR", "en-US"]
print("Recognition level: \(recognitionLevel)")  // Should print: accurate
```

**Fix**:
```swift
let textRecognizer = TextRecognizer(
    languages: ["fr-FR", "en-US"],  // ← Add this
    recognitionLevel: .accurate,     // ← And this
    ...
)
```

### Issue 2: Too Much Text Rejected

**Symptoms**:
```
❌ REJECTED: "J'ai pété la dame" (validFrench: false)
```

**Cause**: French character set too strict

**Fix**: In `SmartTextFilter.swift`, adjust validation threshold:
```swift
// Current:
return validRatio >= 0.9  // 90% must be valid

// More lenient:
return validRatio >= 0.8  // 80% must be valid
```

### Issue 3: Gibberish Still Appears

**Symptoms**: Still seeing `Ef&8`, `tEU` in output

**Diagnosis**: Check if preprocessing is active:
```swift
// Add to ImagePreprocessor init:
print("🎮 Preprocessing mode: \(mode)")
```

**Expected**: `🎮 Preprocessing mode: binarize`

**If you see**: `🎮 Preprocessing mode: none` → Wrong initialization

**Fix**:
```swift
let textRecognizer = TextRecognizer(
    languages: ["fr-FR"],
    recognitionLevel: .accurate,
    filterConfig: .default,
    preprocessingMode: .binarize  // ← Make sure this is set
)
```

### Issue 4: Text Gets Over-Cleaned

**Symptoms**:
```
Original: "c'est"
Cleaned:  "" (empty)
```

**Cause**: Too aggressive cleaning

**Fix**: Comment out aggressive rules in `cleanFrenchText()`:
```swift
// ("c'est", ""),  // ← Comment out if removing valid words
```

### Issue 5: Zero-Duration Entries Persist

**Symptoms**:
```srt
10
00:00:49,498 --> 00:00:49,498
Text here
```

**Cause**: `SubtitleEntry.init()` not using custom initializer

**Diagnosis**: Check if you're creating entries directly:
```swift
// ❌ WRONG:
let entry = SubtitleEntry(index: 1, startTime: start, endTime: end, text: "test")

// If this creates zero-duration entries, the init isn't being used
```

**Fix**: Ensure `SubtitleEntry` has the validation in `init()` (already updated in your files)

### Issue 6: Slang Words Rejected

**Symptoms**: French slang like "lé-par", "teuf", "ouf" rejected

**Fix**: Add to custom words:
```swift
// In TextRecognizer.swift, in recognizeText():
request.customWords = [
    "lé-par",  // Verlan for parler
    "teuf",    // Verlan for fête
    "ouf",     // Verlan for fou
    "meuf",    // Verlan for femme
    "chelou"   // Verlan for louche
]
```

---

## 📊 Success Metrics

After fixing issues, you should see:

### Console Output Quality

```
✅ Good indicators:
- "Languages: fr-FR, en-US" appears in output
- Accent characters in kept text: "é", "à", "ç"
- Cleaning messages: "(Cleaned from: ...)"
- High confidence: >70%
- No zero-duration warnings

❌ Problem indicators:
- No language specification
- validFrench: false for real French
- Many rejected candidates
- Low confidence: <30%
- Zero-duration entries
```

### SRT File Quality

```
✅ Good SRT:
- French accents present: café, été, être
- No gibberish: No "Ef&8", "tEU"
- Valid durations: All > 0.1s
- Clean text: No [cite_start], no extra spaces
- Proper punctuation: "!" not " !"

❌ Problem SRT:
- No accents: cafe, ete, etre
- Gibberish present
- Zero-duration entries
- OCR artifacts: [cite_start]
- Wrong punctuation spacing
```

### Performance Metrics

```
✅ Expected on M4 Pro:
- Frame processing: 45-55ms
- Extraction rate: 18-22 FPS
- GPU usage: ~40%
- Memory: Stable

❌ Performance issues:
- Frame processing: >100ms
- Extraction rate: <10 FPS
- (os/kern) failure errors
- Memory growing continuously
```

---

## 🎯 Final Verification

Run this complete test:

```swift
func verifyFrenchExtractionSetup() async {
    print("=== French Extraction Verification ===")
    
    // 1. Check language configuration
    let recognizer = TextRecognizer(
        languages: ["fr-FR", "en-US"],
        recognitionLevel: .accurate,
        filterConfig: .default,
        preprocessingMode: .binarize
    )
    print("✅ Recognizer configured with French")
    
    // 2. Test preprocessing
    let preprocessor = ImagePreprocessor(mode: .binarize)
    print("✅ Preprocessor initialized")
    
    // 3. Test filter
    let filter = SmartTextFilter(config: .default)
    let testText = "J'AI PETE"
    let cleaned = await filter.cleanFrenchText(testText)
    print("   Original: \(testText)")
    print("   Cleaned: \(cleaned)")
    if cleaned.contains("É") || cleaned.contains("É") {
        print("✅ French cleaning works")
    } else {
        print("⚠️  French cleaning may need tuning")
    }
    
    // 4. Test validation
    let isValid = await filter.isValidFrenchText("café")
    print(isValid ? "✅ French validation works" : "❌ French validation broken")
    
    // 5. Test duration validation
    let entry = SubtitleEntry(
        index: 1,
        startTime: CMTime(seconds: 10.0, preferredTimescale: 600),
        endTime: CMTime(seconds: 10.0, preferredTimescale: 600),
        text: "Test"
    )
    print("   Zero-duration entry duration: \(entry.duration)s")
    if entry.duration >= 0.1 {
        print("✅ Duration validation works")
    } else {
        print("❌ Duration validation broken")
    }
    
    print("=== Verification Complete ===")
}
```

**Expected output**:
```
=== French Extraction Verification ===
✅ Recognizer configured with French
✅ Preprocessor initialized
   Original: J'AI PETE
   Cleaned: J'ai pété
✅ French cleaning works
✅ French validation works
   Zero-duration entry duration: 0.1s
✅ Duration validation works
=== Verification Complete ===
```

**If any ❌ appears**: Check the specific file mentioned in that test.

---

## 🚀 Ready to Extract!

Once all checks pass:

1. ✅ Console shows French language active
2. ✅ Accents detected correctly
3. ✅ No zero-duration entries
4. ✅ Gibberish filtered out
5. ✅ French characters validated

**You're ready to extract clean French subtitles!** 🎉

Run your full extraction and compare output to the checklist above. If everything matches, your setup is perfect!

---

## 📞 Quick Troubleshooting

| Symptom | Quick Fix |
|---------|-----------|
| No accents | Add `languages: ["fr-FR"]` |
| Gibberish | Use `preprocessingMode: .binarize` |
| Zero-duration | Updated `SubtitleEntry.swift`? |
| All caps | Add case normalization |
| Too strict | Lower confidence to 0.20 |
| Too lenient | Raise confidence to 0.35 |
| Slang rejected | Add to `customWords` |
| Slow processing | Try `.fast` recognition (but lose accents) |

---

Good luck with your French subtitle extraction! 🇫🇷✨
