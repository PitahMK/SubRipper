# Multi-Line Subtitle Detection Issue

## Problem Description

When OCR detects multi-line subtitles (e.g., two lines stacked on screen), sometimes only the first line appears in the exported SRT file, or the player only displays one line.

**Example from screenshot:**
```
Visual on screen (2 lines):
LINE 1: JE CROIS QUE MAIS SEPAREZ-LES, SEPAREZ-LES OK, OK, VOUS ETES
LINE 2: CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU

Detected in app:
JE CROIS QUE MAIS SEPAREZ-LES, SEPAREZ-LES OK, OK, VOUS ETES
```

## Possible Causes

### 1. Vision OCR Grouping Lines
**Most Likely Issue**

Vision's OCR might be detecting both lines as **separate observations**,  but one observation is being **filtered out** before it reaches the final output.

**Check:**
- Run extraction with debug logging enabled
- Look for console output: `🔬 RAW OCR: Found X text observations`
- If it says "Found 2 observations" but only 1 appears in result = **filtering issue**
- If it says "Found 1 observation" = **Vision grouping issue**

### 2. Confidence Filtering
The second line might have lower OCR confidence and gets filtered out.

**Current threshold:** 0.25 (25% confidence)

```swift
let highConfidenceTexts = recognizedTexts.filter { $0.confidence > 0.25 }
```

### 3. Smart Filter Removing Second Line
The `SmartTextFilter` might be classifying the second line as:
- Gibberish (if it contains unusual characters)
- Logo/watermark (if position is wrong)
- Low quality text (if confidence multiplier reduces it below threshold)

### 4. Position Filtering
If position filtering is enabled, the second line might be slightly outside the accepted region.

**Vision Coordinate System:**
- Origin (0,0) is at **bottom-left**
- Y increases upward
- Bottom subtitle region: `centerY < 0.70` (bottom 70% of frame)

Two stacked lines might have different Y coordinates:
- Top line: Y ≈ 0.25
- Bottom line: Y ≈ 0.15

If position filter is too strict, it might reject one of them.

### 5. SRT Format Issue (Player-Side)
The SRT file might actually contain both lines correctly, but the video player:
- Only renders first line
- Doesn't support multi-line subtitles properly
- Has font size too large (pushes second line off screen)

## Debugging Steps

### Step 1: Check Console Output

Run the extraction and look for these debug messages:

```
🔬 RAW OCR: Found X text observations
   [0] "LINE 1 TEXT ⏎ LINE 2 TEXT" (2 lines)
       at Y=0.20 (conf: 85%)
```

**Key Questions:**
- How many observations were found?
- Does any observation contain "⏎" (newline character)?
- What are the Y coordinates of each observation?

### Step 2: Check Filtering Output

```
After filtering: X / Y observations kept
```

If "After filtering" is less than "RAW OCR", something is being removed.

### Step 3: Check Rejection Reasons

```
❌ REJECTED: "TEXT HERE"
   isLikelySubtitle: false, confidence: 0.28, validFrench: true
   Reasons: Likely OCR noise/gibberish
```

This tells you **why** text was rejected.

### Step 4: Verify Final Output

```
📝 FINAL RESULT: X lines combined
   "LINE 1 ⏎ LINE 2"
```

This shows the final text that will be saved to SRT.

### Step 5: Check SRT File Directly

Open the `.srt` file in a text editor:

```srt
1
00:00:04,200 --> 00:00:07,500
JE CROIS QUE MAIS SEPAREZ-LES, SEPAREZ-LES OK, OK, VOUS ETES
CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU
```

**If both lines are present** = Player issue
**If only one line** = OCR/filtering issue

## Solutions

### Solution 1: Disable All Filtering (Recommended First Try)

Use the `.extractAll` configuration:

```swift
let filterConfig = SmartTextFilter.FilterConfiguration.extractAll
```

This sets:
- Very low confidence threshold (0.1)
- No position filtering
- No size filtering
- No logo detection

### Solution 2: Lower Confidence Threshold

In `TextRecognizer.swift`:

```swift
// Current:
let highConfidenceTexts = recognizedTexts.filter { $0.confidence > 0.25 }

// Change to:
let highConfidenceTexts = recognizedTexts.filter { $0.confidence > 0.15 }  // Lower threshold
```

### Solution 3: Expand Position Region

If position filtering is enabled, expand the accepted region:

```swift
case .bottom:
    return centerY < 0.85  // Accept bottom 85% of frame (was 0.70)
```

### Solution 4: Force Line Splitting

If Vision groups both lines into one observation with `\n`, they should already be separated in the SRT. But if not showing correctly in player, manually split:

```swift
// In recognizeTextLines()
let result = highConfidenceTexts
    .flatMap { text in
        // Split on newlines to ensure each line is separate
        text.text.components(separatedBy: .newlines)
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    }
    .joined(separator: "\n")
```

### Solution 5: Use Revision 3 (macOS 13+)

Already implemented:

```swift
if #available(macOS 13.0, *) {
    request.revision = VNRecognizeTextRequestRevision3
}
```

This version has better multi-line detection.

### Solution 6: Adjust minimumTextHeight

Very small text might be filtered out:

```swift
// Current:
request.minimumTextHeight = 0.01  // 1% of image height

// Try:
request.minimumTextHeight = 0.005  // 0.5% of image height (catches smaller text)
```

## Testing Your Fix

### Test 1: Console Output Check
Run extraction and verify:
```
🔬 RAW OCR: Found 2 text observations  ← Should detect both lines
   [0] "LINE 1 TEXT" (1 line)
   [1] "LINE 2 TEXT" (1 line)
After filtering: 2 / 2 observations kept  ← Should keep both
✅ KEPT: "LINE 1 TEXT"
✅ KEPT: "LINE 2 TEXT"
📝 FINAL RESULT: 2 lines combined
   "LINE 1 TEXT ⏎ LINE 2 TEXT"
```

### Test 2: SRT File Check
Open in text editor - both lines should be present:
```srt
1
00:00:04,200 --> 00:00:07,500
JE CROIS QUE MAIS SEPAREZ-LES, SEPAREZ-LES OK, OK, VOUS ETES
CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU
```

### Test 3: Player Check
Load SRT in VLC, QuickTime, or IINA:
- Both lines should display
- Second line should appear below first line
- Text should not overlap

## Code Changes Made

### 1. Enhanced Debug Logging (`TextRecognizer.swift`)

**Before:**
```swift
print("   [\(i)] \"\(text.string)\" at Y=...")
```

**After:**
```swift
let lineCount = text.string.components(separatedBy: .newlines).filter { !$0.isEmpty }.count
let preview = text.string.replacingOccurrences(of: "\n", with: " ⏎ ")
print("   [\(i)] \"\(preview)\" (\(lineCount) line\(lineCount == 1 ? "" : "s"))")
```

Now shows:
- Number of lines in each observation
- Newlines as visible "⏎" symbol
- Makes it obvious if Vision is grouping lines

### 2. Final Result Logging

Added before returning result:
```swift
let lineCount = result.components(separatedBy: .newlines).filter { !$0.isEmpty }.count
print("📝 FINAL RESULT: \(lineCount) line\(lineCount == 1 ? "" : "s") combined")
print("   \"\(result.replacingOccurrences(of: "\n", with: " ⏎ "))\"")
```

Shows exactly what will be saved to SRT file.

### 3. Vision Revision 3 (macOS 13+)

Added revision setting for better detection:
```swift
if #available(macOS 13.0, *) {
    request.revision = VNRecognizeTextRequestRevision3
}
```

## Next Steps

1. **Run extraction again** with the updated debug logging
2. **Check console output** for the patterns described above
3. **Identify which issue** is causing the problem
4. **Apply appropriate solution** from the list above
5. **Verify fix** using the test steps

## Expected Behavior

With proper configuration, you should see:

**Console:**
```
🔬 RAW OCR: Found 2 text observations
   [0] "JE CROIS QUE MAIS SEPAREZ-LES, SEPAREZ-LES OK, OK, VOUS ETES" (1 line)
   [1] "CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU" (1 line)
After filtering: 2 / 2 observations kept
✅ KEPT: "JE CROIS QUE MAIS SEPAREZ-LES..."
✅ KEPT: "CHAUDS OU PAS ? UN PEU DE TEAZE..."
📝 FINAL RESULT: 2 lines combined
```

**SRT File:**
```srt
1
00:00:04,200 --> 00:00:07,500
JE CROIS QUE MAIS SEPAREZ-LES, SEPAREZ-LES OK, OK, VOUS ETES
CHAUDS OU PAS ? UN PEU DE TEAZE, JE VOIS FLOU
```

**Player:** Both lines visible on screen

---

**TL;DR:** Run the app again with new debug logging, check console output, and adjust filtering settings based on what you see.
