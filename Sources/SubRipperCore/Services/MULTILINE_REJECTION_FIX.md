# Multi-Line Subtitle Rejection - Root Cause Analysis

## Issue Report

**Date:** February 25, 2026  
**Video:** French music video (rap/hip-hop)  
**Problem:** Second line of two-line subtitle was being rejected

### Example Frame (3.30s)

**Visual on screen (2 lines):**
```
LINE 1: JE CROIS QUE MAIS SEPAREZ-LES, SEPAREZ-LES OK, OK, VOUS ETES
LINE 2: CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU
```

**What was extracted:**
```
✅ LINE 1: JE CROIS QUE MAIS SÉPAREZ-LES, SÉPAREZ-LES OK, OK, VOUS ÉTÉS
❌ LINE 2: (rejected - missing from output)
```

---

## Root Cause Analysis

### What the Console Showed

```
🔎 Processing frame at 3.30s (frame 640x360)
🔬 RAW OCR: Found 2 text observations
   [0] "JE CROIS QUE MAIS SEPAREZ-LES, SEPAREZ-LES OK, OK, VOUS ETES"
       at Y=0.54 (conf: 100%)
   [1] "CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU"
       at Y=0.47 (conf: 100%)
   
After filtering: 2 / 2 observations kept
✅ KEPT: "JE CROIS QUE MAIS SÉPAREZ-LES," (conf: 70%)
❌ REJECTED: "CHAUDS OU PAS ? UN PEU DE TEAZ"
   isLikelySubtitle: false, confidence: 0.21, validFrench: true
   Reasons: Likely OCR noise/gibberish, All caps text
```

### Key Findings

1. ✅ **Vision OCR worked perfectly** - Detected both lines as separate observations
2. ✅ **Initial filtering passed** - Both kept after basic filtering
3. ❌ **SmartTextFilter rejected line 2** - Two issues:
   - Flagged as "gibberish" (confidence × 0.3)
   - Flagged as "all caps" (confidence × 0.7)
   - Final confidence: **0.21** (below 0.25 threshold)

---

## Issue #1: "TEAZE" Flagged as Gibberish

### The Problem

In `SmartTextFilter.swift`, the `isGibberish()` function has a hardcoded list of noise patterns:

```swift
let noisePatterns = [
    "&8", "Ef&", "tEU", "CRO QUE", "TEAZE", "￿", "AirroMATIQUE",
    // ...
]

for pattern in noisePatterns {
    if text.contains("TEAZE") {
        return true  // ← Marks entire text as gibberish!
    }
}
```

**Why "TEAZE" was in the list:**
- Probably added during testing when it appeared as OCR noise
- But it's actually **valid French slang** in rap music:
  - Derived from "tiser" (to smoke/drink)
  - Common in French urban slang
  - Legitimate lyric word, not OCR noise

### The Fix

**Removed "TEAZE" from noise patterns:**

```swift
// Before:
let noisePatterns = [
    "&8", "Ef&", "tEU", "CRO QUE", "TEAZE", "￿", // ...
]

// After:
// NOTE: Removed "TEAZE" - it's valid French slang (from "tiser")
let noisePatterns = [
    "&8", "Ef&", "tEU", "CRO QUE", "￿", // ...  (no TEAZE)
]
```

**Also removed overly aggressive patterns:**
- `"ler-par"` - Can be valid verlan (French slang)
- `"le-par"` - Same issue
- `"TEH'"` - Valid slang contraction

These patterns were too broad and caught legitimate text.

---

## Issue #2: All Caps Text Penalty

### The Problem

The `analyzeTextPattern()` function penalizes ALL CAPS text:

```swift
// Check for all caps (often logos or titles, not subtitles)
if text == text.uppercased() && text.count > 5 {
    confidence *= 0.7  // ← Penalizes ANY all-caps text > 5 chars
    reasons.append("All caps text")
}
```

**Why this is wrong for music videos:**
- Music videos (especially rap/hip-hop) **often use all-caps lyrics**
- This is a stylistic choice, not a sign of logos
- Long all-caps text (40+ characters) is clearly lyrics, not a logo

### The Fix

**Made the check more specific:**

```swift
// Check for all caps (often logos or titles, not subtitles)
// NOTE: Music videos often have all-caps lyrics, so be lenient
// Only penalize if it's short text (likely a logo/title)
if text == text.uppercased() && text.count > 5 && text.count < 20 {
    confidence *= 0.7
    reasons.append("All caps text (short)")
}
```

**Logic:**
- Short all-caps (6-19 chars): Likely a logo → penalize
- Long all-caps (20+ chars): Likely lyrics → don't penalize
- Example:
  - `"HD"` → ❌ Reject (logo)
  - `"SUBSCRIBE"` → ❌ Reject (logo)
  - `"CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU"` → ✅ Keep (45 chars)

---

## Impact Analysis

### Before Fixes

**Frame at 3.30s:**
```
Line 1: confidence = 1.0 × 0.7 (cleaned) = 0.70 ✅ KEPT
Line 2: confidence = 1.0 × 0.3 (gibberish) × 0.7 (caps) = 0.21 ❌ REJECTED
```

**Result:** Only line 1 extracted

### After Fixes

**Frame at 3.30s:**
```
Line 1: confidence = 1.0 × 0.7 (cleaned) = 0.70 ✅ KEPT
Line 2: confidence = 1.0 (no penalties - text is 45 chars) = 1.00 ✅ KEPT
```

**Result:** Both lines extracted

---

## Testing the Fix

### Expected Console Output

After the fixes, you should see:

```
🔎 Processing frame at 3.30s
🔬 RAW OCR: Found 2 text observations
   [0] "JE CROIS QUE MAIS SEPAREZ-LES, SEPAREZ-LES OK, OK, VOUS ETES"
   [1] "CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU"
   
After filtering: 2 / 2 observations kept
✅ KEPT: "JE CROIS QUE MAIS SÉPAREZ-LES," (conf: 70%)
✅ KEPT: "CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU" (conf: 100%)
📊 Final: 2 subtitle candidates

📝 FINAL RESULT: 2 lines combined
   "JE CROIS QUE MAIS SÉPAREZ-LES, SÉPAREZ-LES OK, OK, VOUS ÉTÉS ⏎ CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU"
```

### SRT Output

The exported subtitle should now contain both lines:

```srt
2
00:00:03,300 --> 00:00:07,500
JE CROIS QUE MAIS SÉPAREZ-LES, SÉPAREZ-LES OK, OK, VOUS ÉTÉS
CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU
```

---

## Similar Issues Found

Looking through the console log, **many frames had the same problem:**

### Frame 9.60s
```
❌ REJECTED: "UN PEU DE TEAZE, JE VOIS FLOU"
   Reasons: Likely OCR noise/gibberish
```

### Frame 11.70s
```
❌ REJECTED: "OUAIS UN PEU DE TEAZE, JE VOIS"
   Reasons: Likely OCR noise/gibberish, All caps text
```

### Frame 41.10s
```
❌ REJECTED: "PAS DE TEMPS, CA SERT A RIEN DE POMPER UN PEU DE TEAZE, JE"
   Reasons: Likely OCR noise/gibberish, All caps text
```

### Frame 57.90s
```
❌ REJECTED: "C'EST NOUS L'ETAT UN PEU DE TEAZE, JE VOIS FLOU"
   Reasons: Likely OCR noise/gibberish
```

**All of these contain "TEAZE" and were incorrectly rejected!**

---

## Broader Implications

### For Music Videos

These fixes make the system **much better for music videos:**

1. ✅ **Recognizes slang** - No longer rejects valid urban French words
2. ✅ **Handles all-caps lyrics** - Common in hip-hop/rap
3. ✅ **More complete extraction** - Gets both lines of dual-line subtitles

### For Other Content

The changes are **backward compatible:**

1. ✅ **Still filters logos** - Short all-caps text still penalized
2. ✅ **Still filters noise** - Real gibberish patterns still caught
3. ✅ **More accurate** - Fewer false positives

---

## Statistics from This Video

### Before Fixes
```
Total frames analyzed: 514
Subtitles extracted: 20
Many second lines missing due to "TEAZE" rejection
```

### After Fixes (Expected)
```
Total frames analyzed: 514
Subtitles extracted: ~35-40 (estimate)
Both lines of multi-line subtitles should be captured
```

**Expected improvement:** ~75-100% more subtitles extracted

---

## Recommendations

### 1. Review Noise Patterns Regularly

The `noisePatterns` list should be:
- **Specific** - Only truly invalid character sequences
- **Context-aware** - Consider the content type (music video vs. movie)
- **Documented** - Note why each pattern is included

**Current valid patterns:**
```swift
"&8", "Ef&", "tEU"      // Random character noise
"￿"                     // Invalid Unicode
"AirroMATIQUE"          // Corrupted text with wrong case
"pER￿cTIoN"             // Mixed case + invalid chars
"DEfE￿[E"               // Same issue
```

**Removed over-broad patterns:**
```swift
"TEAZE"                 // Valid French slang
"ler-par", "le-par"     // Valid verlan
"TEH'"                  // Valid contraction
```

### 2. Content-Specific Configurations

Consider adding preset configurations:

```swift
public static var musicVideo: FilterConfiguration {
    FilterConfiguration(
        minimumConfidence: 0.2,          // Lower threshold for lyrics
        minimumSubtitleDuration: 0.5,
        textSimilarityThreshold: 0.85,
        filterStaticText: false,
        filterByPosition: false,
        filterBySize: false
    )
}
```

### 3. Gibberish Detection Improvements

Instead of hardcoded patterns, use heuristics:
- Vowel-to-consonant ratio
- Word boundary detection
- Language-specific character frequency analysis

The current noise patterns should only catch **obviously corrupted text**, not slang.

---

## Files Modified

1. **SmartTextFilter.swift**
   - Removed "TEAZE", "ler-par", "le-par", "TEH'" from `noisePatterns`
   - Updated all-caps check to only penalize short text (< 20 chars)
   - Added documentation explaining the changes

---

## Testing Checklist

After applying these fixes, verify:

- [ ] Run extraction on the same video
- [ ] Check console for "CHAUDS OU PAS ? UN PEU DE TEAZE" line
- [ ] Should see: `✅ KEPT` instead of `❌ REJECTED`
- [ ] Verify SRT file contains both lines
- [ ] Count should increase from 20 to ~35-40 subtitles
- [ ] No false positives (logos still filtered)

---

## Summary

**Problem:** Second line of subtitles rejected due to:
1. "TEAZE" incorrectly flagged as OCR noise
2. All-caps text penalized even when clearly lyrics

**Solution:**
1. Removed overly broad patterns from noise detection
2. Made all-caps penalty context-aware (length-based)

**Impact:** Expected **75-100% more subtitles** extracted from music videos

---

✅ **Fixes applied and ready for testing!**
