# Subtitle Extraction Troubleshooting Guide

## Issue: 0 Subtitles Extracted Despite Good Frame Detection

If you're seeing:
- ✅ Good Metal performance (85% skip rate)
- ✅ Frames being processed
- ❌ But 0 subtitles extracted

The problem is in **text recognition or filtering**, not frame detection.

## What Was Fixed

### 1. **Position Filter Double-Check Bug** ✅
**Problem:** Text was being filtered twice by position:
1. First in `filterText()` 
2. Again in `analyzeTextPattern()` - even when `filterByPosition` was disabled!

**Fix Applied:** `analyzeTextPattern()` now respects the `filterByPosition` setting:
```swift
if config.filterByPosition && !config.subtitleRegion.contains(boundingBox) {
    // Only filter by position if enabled
}
```

### 2. **Added OCR Debug Logging** ✅
New logging shows exactly why text is being filtered:
```
✅ @ 0:15: Text recognized (confidence: 85%)
   📄 "Hello, world!"

🔍 @ 0:16: Text detected but filtered out
   📄 "© 2024 Studio"
   ❌ Reason: Position: Not in subtitle region (0.82)
```

## How to Debug

### Step 1: Check if OCR is Finding Text

Run your extraction and look for these logs:
```
✅ @ 0:15: Text recognized (confidence: 85%)
```

- **If you see this:** OCR is working! Text is being found.
- **If you don't:** OCR isn't detecting text at all.

### Step 2: Check if Text is Being Filtered

Look for:
```
🔍 @ 0:16: Text detected but filtered out
   ❌ Reason: Position: Not in subtitle region
```

This tells you exactly why text was rejected.

### Step 3: Common Rejection Reasons

| Reason | Meaning | Solution |
|--------|---------|----------|
| "Position: Not in subtitle region" | Text is outside bottom 35% | Use `filterByPosition: false` or adjust region |
| "Very short text" | Less than 3 characters | Normal - filters single letters/logos |
| "Contains common non-subtitle text: ©" | Logo detected | Normal - working as designed |
| "All caps text" | Everything uppercase | If subtitles are caps, adjust confidence threshold |
| "Too many lines for subtitle" | More than 4 lines | Unusual - might be detecting paragraph text |

## Quick Fixes

### Fix 1: Disable Position Filtering (Testing)

To see if position filtering is the issue:

```swift
let config = SmartTextFilter.FilterConfiguration(
    filterByPosition: false,  // Accept text anywhere
    filterBySize: true,
    filterStaticText: false   // Also disable static filter for testing
)
```

### Fix 2: Use Permissive Mode

Already built-in:

```swift
// In ExtractionViewModel, change:
var smartFilterMode: SmartFilterMode = .off  // or .permissive
```

### Fix 3: Adjust Subtitle Region

If your subtitles are in the middle or top:

```swift
let config = SmartTextFilter.FilterConfiguration(
    subtitleRegion: .anywhere,  // or .center, .top
    filterByPosition: true
)
```

### Fix 4: Lower Confidence Threshold

If text is being rejected for low confidence:

In `TextRecognizer.swift`, change line 79:
```swift
let highConfidenceTexts = recognizedTexts.filter { $0.confidence > 0.3 }  // Was 0.5
```

## Testing Methodology

### Test 1: Verify OCR Works (No Filters)

```swift
let config = SmartTextFilter.FilterConfiguration(
    filterStaticText: false,
    filterByPosition: false,
    filterBySize: false
)
```

**Expected:** You should see LOTS of text being extracted (including logos, watermarks, etc.)

- **If yes:** OCR works! Now tune filters.
- **If no:** OCR issue - check language settings, video quality.

### Test 2: Enable Only Position Filter

```swift
let config = SmartTextFilter.FilterConfiguration(
    filterStaticText: false,
    filterByPosition: true,   // Only this one
    filterBySize: false,
    subtitleRegion: .bottom   // Bottom 35%
)
```

**Expected:** Only text in bottom 35% of frame

- **If subtitles appear:** Great! Position filter is correct.
- **If still nothing:** Your subtitles might not be in bottom 35%.

### Test 3: Check Vision Coordinate System

Vision uses **flipped Y coordinates**: 
- Y=0 is at the **bottom**
- Y=1 is at the **top**

So `centerY < 0.35` means "bottom 35%" of the frame.

To verify where your subtitles are, temporarily add this to `analyzeTextPattern`:
```swift
print("📍 Text position: Y=\(boundingBox.midY) (0=bottom, 1=top)")
```

## What Your Logs Should Show (When Working)

```
================================================================================
🎬 SUBTITLE EXTRACTION STARTED
================================================================================

================================================================================
🎮 METAL GPU ACCELERATION ENABLED
================================================================================
   Device: Apple M4 Pro

✅ @ 0:05: Text recognized (confidence: 92%)
   📄 "Welcome to the video"

📝 Subtitle #1 extracted:
   ⏱️  0:05 → 0:08 (duration: 3.0s)
   📄 "Welcome to the video"

✅ @ 0:12: Text recognized (confidence: 88%)
   📄 "This is a test"

📝 Subtitle #2 extracted:
   ⏱️  0:12 → 0:15 (duration: 3.0s)
   📄 "This is a test"

--------------------------------------------------------------------------------
📊 PROGRESS UPDATE - 50% Complete
--------------------------------------------------------------------------------
   • Subtitles extracted: 2    <-- This should be > 0!
```

## Diagnostic Checklist

- [ ] Metal logs appear (GPU working)
- [ ] Frames are being processed (not all skipped)
- [ ] OCR logs show "Text recognized"
- [ ] Subtitles counter increases
- [ ] No "filtered out" messages (or understand why)

## Still Not Working?

### Check Your Video

1. **Does it actually have subtitles?**
   - Burned-in subtitles only (not separate subtitle track)
   - Visible on screen when you watch

2. **Are subtitles clear?**
   - Not too small
   - Good contrast (white on black is best)
   - Not stylized fonts

3. **Language setting correct?**
   - If subtitles are in Spanish, set `selectedLanguage: "es"`

### Test with Known Good Video

Try with a video that definitely has clear, burned-in English subtitles at the bottom.

## Advanced: Full OCR Debug Mode

Add this to `TextRecognizer.recognizeText()` to see everything:

```swift
// After line: guard let observations = request.results else {
print("🔬 Raw OCR results: \(observations.count) observations")
for (i, obs) in observations.enumerated() {
    if let text = obs.topCandidates(1).first {
        print("  [\(i)] \"\(text.string)\" (Y: \(obs.boundingBox.midY), confidence: \(text.confidence))")
    }
}
```

This shows you EVERYTHING Vision detected before any filtering.

## Summary

The most common issues (in order):

1. **Position filtering too strict** - Subtitles not in expected location
2. **Confidence threshold too high** - Valid text rejected as low confidence
3. **Video has no subtitles** - Or they're a separate track, not burned in
4. **Language mismatch** - OCR configured for wrong language
5. **Static text filter** - Subtitles detected as "static" (if they don't change often)

Start with **all filters OFF** and work your way up!
