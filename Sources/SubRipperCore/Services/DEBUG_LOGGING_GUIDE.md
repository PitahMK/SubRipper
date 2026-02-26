# Debug Logging Now Active! 🔍

## What You'll See Now

When you run your extraction again, you'll see detailed OCR debugging information:

### 1. **Per-Frame OCR Analysis**

Every time a frame is processed, you'll see:

```
🔎 Processing frame at 0:15s (frame 640x360)
```

### 2. **Raw OCR Detection**

If Vision API detects ANY text (before filtering):

```
🔬 RAW OCR: Found 5 text observations
   [0] "Hello world" at Y=0.25 (conf: 92%)
   [1] "© 2024 Studio" at Y=0.85 (conf: 88%)
   [2] "HD" at Y=0.90 (conf: 95%)
```

**Y coordinate legend:**
- Y=0.00 = Bottom of frame
- Y=0.35 = Top of subtitle region (bottom 35%)
- Y=1.00 = Top of frame

### 3. **After Initial Filtering**

Shows how many survived position/size/static filters:

```
   After filtering: 2 / 5 observations kept
```

### 4. **Pattern Analysis Results**

For each text observation, shows why it was kept or rejected:

```
   ✅ KEPT: "Hello world" (conf: 85%)

   ❌ REJECTED: "© 2024 Studio"
      isLikelySubtitle: false, confidence: 0.20
      Reasons: Contains common non-subtitle text: ©

   ❌ REJECTED: "HD"
      isLikelySubtitle: true, confidence: 0.49
      Reasons: Very short text
```

### 5. **Final Result**

```
   📊 Final: 1 subtitle candidates
✅ TEXT FOUND: "Hello world"
```

## What Each Debug Output Tells You

| Output | Meaning | What to Check |
|--------|---------|---------------|
| **No "🔬 RAW OCR" messages** | Vision isn't detecting ANY text | • Video has no text<br>• Text too blurry/small<br>• Wrong language setting |
| **"RAW OCR: Found 0"** | Same as above | Check video quality, zoom in on subtitle area |
| **"RAW OCR: Found X" but "After filtering: 0"** | Text found but filtered out | Position filter too strict |
| **Text kept but "Final: 0"** | Pattern analysis rejecting it | Check rejection reasons |
| **"Final: X" but no "TEXT FOUND"** | Low confidence filter rejecting | Lower confidence threshold in code |
| **"TEXT FOUND" appears** | SUCCESS! Text being recognized | Should see subtitles being extracted |

## Common Scenarios

### Scenario 1: No Raw OCR Messages
```
🔎 Processing frame at 0:15s (frame 640x360)
🔎 Processing frame at 0:16s (frame 640x360)
🔎 Processing frame at 0:17s (frame 640x360)
```

**Problem:** Vision API isn't detecting any text at all.

**Causes:**
1. Video doesn't have burned-in subtitles
2. Subtitles are too small (downsized from 1920x1080 to 640x360)
3. Wrong language setting
4. Video quality too low

**Fix:** Try removing the downscaling in FrameExtractor:
```swift
// Comment out this line:
// imageGenerator.maximumSize = CGSize(width: 640, height: 360)
```

### Scenario 2: Text Found But All Filtered
```
🔬 RAW OCR: Found 3 text observations
   [0] "Welcome" at Y=0.42 (conf: 90%)
   After filtering: 0 / 3 observations kept
```

**Problem:** Text is outside the subtitle region (Y > 0.35 for bottom region).

**Fix:** In ExtractionViewModel, set `smartFilterMode = .off` or change to `.permissive`

### Scenario 3: Text Kept But Pattern Rejected
```
🔬 RAW OCR: Found 2 text observations
   After filtering: 2 / 2 observations kept
   ❌ REJECTED: "CHAPTER 1"
      isLikelySubtitle: true, confidence: 0.49
      Reasons: All caps text
   📊 Final: 0 subtitle candidates
```

**Problem:** Pattern analysis is too strict.

**Fix:** Lower the confidence threshold or adjust pattern rules.

### Scenario 4: SUCCESS!
```
🔬 RAW OCR: Found 2 text observations
   [0] "Welcome to our video" at Y=0.22 (conf: 92%)
   After filtering: 1 / 2 observations kept
   ✅ KEPT: "Welcome to our video" (conf: 85%)
   📊 Final: 1 subtitle candidates
✅ TEXT FOUND: "Welcome to our video"

📝 Subtitle #1 extracted:
   ⏱️  0:05 → 0:08 (duration: 3.0s)
   📄 "Welcome to our video"
```

**This is what you want to see!** 🎉

## Quick Diagnostic Checklist

Run your extraction and answer these:

- [ ] Do you see any "🔬 RAW OCR" messages?
  - **NO** → OCR isn't detecting text (video/quality issue)
  - **YES** → Continue...

- [ ] What's in the raw OCR results?
  - Check the Y coordinates
  - Check confidence levels
  - Verify it's the text you expect

- [ ] How many survive initial filtering?
  - **0** → Position/size filter too strict
  - **Some** → Good, continue...

- [ ] Are they being kept or rejected?
  - Look at rejection reasons
  - Check if isLikelySubtitle is false

- [ ] Do you see "✅ TEXT FOUND"?
  - **NO** → Confidence threshold too high
  - **YES** → It's working!

## Compilation Error Fix

If you still see "Extra argument 'logger' in call":

1. **Clean Build Folder**: `Product > Clean Build Folder` (⇧⌘K)
2. **Quit Xcode completely**
3. **Delete Derived Data**:
   ```bash
   rm -rf ~/Library/Developer/Xcode/DerivedData
   ```
4. **Reopen project and rebuild**

The code is correct - this is a stale build cache issue.

## If You Still See 0 Subtitles

After adding all this debug logging, you should see exactly where the problem is. The most likely issues:

1. **No Raw OCR** → Video scaling issue
   - Remove the `maximumSize` setting
   - OCR needs higher resolution to detect small text

2. **Position Filter** → Text not in expected location
   - Set Smart Filter to "Off"
   - Check Y coordinates in debug output

3. **Pattern Rejection** → Too strict rules
   - Look at rejection reasons
   - Adjust filters accordingly

## Next Run

Build and run again. **You will now see exactly where text is being lost!**

The debug output will tell you:
- Is Vision detecting text? (Raw OCR count)
- Where is the text located? (Y coordinate)
- Why is it being filtered? (Rejection reasons)
- What confidence levels? (For tuning thresholds)

Then we can make a targeted fix based on what you see! 🎯
