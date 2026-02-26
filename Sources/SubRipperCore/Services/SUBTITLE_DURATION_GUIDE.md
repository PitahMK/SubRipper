# Subtitle Duration and Grouping Guide

## Overview

The subtitle extraction system now properly groups consecutive frames with the same text into **single subtitle entries** with start and end times, instead of creating separate entries for each frame.

## How It Works

### 1. **Text Detection Across Frames**
When processing video frames:
- **Text appears** → Start new subtitle, record `startTime`
- **Same text continues** → Extend subtitle duration by updating `lastSeenTime`
- **Text changes or disappears** → Finalize subtitle with `endTime = lastSeenTime`

### 2. **Minimum Duration Filtering**
Subtitles are only saved if they meet the minimum duration requirement:
- **Default**: 0.5 seconds
- **Strict**: 2.0 seconds (your requirement)
- This prevents brief OCR noise from being saved

### 3. **Text Similarity Detection**
The system uses **Levenshtein distance** to determine if text is "the same":
- Handles minor OCR variations (e.g., "Hello" vs "Hello!")
- Configurable threshold (default 85% similarity)
- Case-insensitive comparison

## Configuration Examples

### For 2-Second Minimum Duration (Your Use Case)

```swift
import Foundation

// Use the strict duration configuration
let filterConfig = SmartTextFilter.FilterConfiguration.strictDuration

let processor = SubtitleProcessor(
    frameInterval: 0.5,              // Check frames every 0.5s
    languages: ["fr"],               // French language
    skipDuplicates: true,            // IMPORTANT: Must be true to group frames
    filterConfig: filterConfig       // Use strict 2-second minimum
)

let subtitles = try await processor.process(
    inputURL: videoURL,
    outputURL: srtOutputURL
)
```

### Custom Configuration

```swift
// Create a custom configuration
let customConfig = SmartTextFilter.FilterConfiguration(
    minimumConfidence: 0.4,              // OCR confidence threshold
    minimumSubtitleDuration: 2.0,        // Text must stay for 2 seconds
    textSimilarityThreshold: 0.90,       // 90% similar = same text
    filterStaticText: false,             // Don't filter static text (for lyrics)
    filterByPosition: false,             // Accept text anywhere on screen
    filterBySize: false,                 // Accept all text sizes
    useImageClassification: false        // Skip logo detection (faster)
)

let processor = SubtitleProcessor(
    frameInterval: 0.5,
    languages: ["fr"],
    skipDuplicates: true,                // Must be true!
    filterConfig: customConfig
)
```

## Understanding the Output

### Console Logs

You'll see detailed logs during extraction:

```
🔎 Processing frame at 10.50s (frame 1920x1080)
✅ TEXT FOUND: "Bonjour le monde"
🆕 NEW subtitle 1 starting at 10.50s

🔎 Processing frame at 11.00s (frame 1920x1080)
✅ TEXT FOUND: "Bonjour le monde"
⏱️  EXTENDING subtitle 1: duration now 0.50s

🔎 Processing frame at 11.50s (frame 1920x1080)
✅ TEXT FOUND: "Bonjour le monde"
⏱️  EXTENDING subtitle 1: duration now 1.00s

🔎 Processing frame at 12.00s (frame 1920x1080)
✅ TEXT FOUND: "Bonjour le monde"
⏱️  EXTENDING subtitle 1: duration now 1.50s

🔎 Processing frame at 12.50s (frame 1920x1080)
✅ TEXT FOUND: "Bonjour le monde"
⏱️  EXTENDING subtitle 1: duration now 2.00s

🔎 Processing frame at 13.00s (frame 1920x1080)
✅ TEXT FOUND: "Au revoir"
💾 SAVED subtitle 1: 10.50s → 12.50s (duration: 2.00s)
   Text: "Bonjour le monde"
🆕 NEW subtitle 2 starting at 13.00s
```

### Filtered Out (Too Short)

```
🔎 Processing frame at 5.00s (frame 1920x1080)
✅ TEXT FOUND: "Quick flash"
🆕 NEW subtitle 1 starting at 5.00s

🔎 Processing frame at 5.50s (frame 1920x1080)
(no text detected)
⏭️  SKIPPED subtitle 1: too short (0.50s < 2.00s)
```

## SRT Output Format

The generated `.srt` file will only contain subtitles that met the duration requirement:

```
1
00:00:10,500 --> 00:00:12,500
Bonjour le monde

2
00:00:13,000 --> 00:00:15,500
Au revoir

```

**Note**: Each entry represents a continuous period where the text was visible, NOT individual frames.

## Important Settings

### ✅ Required for Duration Grouping

```swift
skipDuplicates: true  // MUST be true to group frames together
```

If `skipDuplicates` is `false`, each frame with text creates a new subtitle entry (not what you want).

### Frame Interval Selection

```swift
frameInterval: 0.5  // Extract frame every 0.5 seconds

// For 2-second minimum duration, you need at least 4 frames:
// Frame 1 (0.0s) → Frame 2 (0.5s) → Frame 3 (1.0s) → Frame 4 (1.5s) → Frame 5 (2.0s)
```

**Recommendation**: Use 0.5s interval for 2-second minimum duration.

## Pre-defined Configurations

### `.default` (Balanced)
- Minimum duration: **0.5 seconds**
- Text similarity: **85%**
- Good for general subtitle extraction

### `.extractAll` (Permissive)
- Minimum duration: **0.3 seconds**
- Text similarity: **80%**
- Catches brief text, more forgiving OCR matching

### `.strictDuration` (Your Use Case)
- Minimum duration: **2.0 seconds** ⭐
- Text similarity: **90%**
- Only saves text that stays visible for at least 2 seconds

## Troubleshooting

### Problem: Text visible for 2+ seconds but not saved

**Possible causes**:
1. `skipDuplicates` is set to `false` → Change to `true`
2. Text similarity threshold too strict → Lower from 0.90 to 0.85
3. Frame interval too large → Use 0.5s or smaller

### Problem: Too many short subtitles saved

**Solution**: Increase `minimumSubtitleDuration`:

```swift
let config = SmartTextFilter.FilterConfiguration(
    minimumSubtitleDuration: 3.0,  // Require 3 seconds minimum
    // ... other settings
)
```

### Problem: Similar but different text treated as same

**Example**: "Hello world" and "Hello world!" grouped together

**Solution**: Increase `textSimilarityThreshold`:

```swift
let config = SmartTextFilter.FilterConfiguration(
    textSimilarityThreshold: 0.95,  // Require 95% similarity (stricter)
    // ... other settings
)
```

## Advanced: Adaptive Frame Extraction

For even better performance with dynamic content:

```swift
let adaptiveConfig = FrameDifferenceDetector.Configuration(
    changeThreshold: 0.15,         // 15% change triggers new frame
    focusSubtitleRegion: false,    // Check entire frame
    maximumSkipDuration: 1.0       // Extract at least every 1 second
)

let processor = SubtitleProcessor(
    extractionStrategy: .adaptive(adaptiveConfig),
    languages: ["fr"],
    skipDuplicates: true,
    filterConfig: .strictDuration
)
```

This dynamically adjusts frame extraction based on content changes, extracting more frames when text changes and fewer during static scenes.

## Summary

✅ **Use `skipDuplicates: true`** to group consecutive frames  
✅ **Set `minimumSubtitleDuration: 2.0`** for 2-second requirement  
✅ **Use `.strictDuration` config** for your use case  
✅ **Check console logs** to see what's being filtered  
✅ **Each subtitle entry = one continuous text display**, not per-frame

The system now properly creates **one subtitle entry per text appearance** with start→end timing, filtering out text that doesn't meet the minimum duration requirement.
