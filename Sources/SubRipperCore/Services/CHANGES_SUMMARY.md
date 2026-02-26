# Summary of Changes: Duration-Based Subtitle Grouping

## Problem Statement
You wanted the system to:
1. Detect when text stays visible for a specific duration (e.g., 2 seconds)
2. Group consecutive frames with the same text into ONE subtitle entry
3. Only save subtitles that meet the minimum duration requirement
4. Output SRT format with start→end time (not individual frames)

## Solution Implemented

### ✅ Changes to `SmartTextFilter.swift`

#### 1. Added Duration Configuration
```swift
// New properties in FilterConfiguration
public let minimumSubtitleDuration: TimeInterval  // Minimum duration in seconds
public let textSimilarityThreshold: Double        // How similar text must be (0-1)
```

#### 2. New Pre-configured Settings

**`.strictDuration`** - For your 2-second requirement:
```swift
public static var strictDuration: FilterConfiguration {
    FilterConfiguration(
        minimumConfidence: 0.4,
        minimumSubtitleDuration: 2.0,      // ⭐ 2 seconds minimum
        textSimilarityThreshold: 0.90,     // 90% similarity
        filterStaticText: false,
        filterByPosition: false,
        filterBySize: false
    )
}
```

**`.default`** - Updated with duration settings:
```swift
public static var `default`: FilterConfiguration {
    FilterConfiguration(
        minimumConfidence: 0.3,
        minimumSubtitleDuration: 0.5,      // 0.5 seconds minimum
        textSimilarityThreshold: 0.85,     // 85% similarity
        filterStaticText: false,
        filterByPosition: false,
        filterBySize: false
    )
}
```

**`.extractAll`** - Most permissive:
```swift
public static var extractAll: FilterConfiguration {
    FilterConfiguration(
        minimumConfidence: 0.1,
        minimumSubtitleDuration: 0.3,      // 0.3 seconds minimum
        textSimilarityThreshold: 0.80,     // 80% similarity
        filterStaticText: false,
        filterByPosition: false,
        filterBySize: false,
        useImageClassification: false
    )
}
```

#### 3. Improved Text Similarity Detection

Added **Levenshtein distance** algorithm for accurate text comparison:

```swift
public func isSameSubtitle(_ text1: String, _ text2: String, threshold: Double = 0.85) -> Bool
private func calculateLevenshteinSimilarity(_ s1: String, _ s2: String) -> Double
```

This properly handles OCR variations like:
- "Hello world" vs "Hello world!" → 91% similar ✅
- "Bonjour" vs "Bonjour!" → 88% similar ✅
- Case differences → Handled automatically

### ✅ Changes to `SubtitleProcessor.swift`

#### 1. Added SmartFilter Instance

```swift
private let smartFilter: SmartTextFilter  // For better similarity checking
```

#### 2. Enhanced Frame Grouping Logic

**When text is detected:**
```swift
// Use SmartTextFilter's improved similarity
let isSame = await smartFilter.isSameSubtitle(
    pending.text, 
    text, 
    threshold: filterConfig.textSimilarityThreshold
)

if skipDuplicates && isSame {
    // Same text - extend duration
    currentSubtitle?.lastSeenTime = time
    print("⏱️  EXTENDING subtitle: duration now Xs")
}
```

**When text changes or disappears:**
```swift
// Check duration before saving
let duration = CMTimeGetSeconds(lastSeenTime) - CMTimeGetSeconds(startTime)

if duration >= filterConfig.minimumSubtitleDuration {
    // SAVE - meets duration requirement
    subtitleEntries.append(finalizedEntry)
    print("💾 SAVED subtitle: start → end (duration: Xs)")
} else {
    // SKIP - too short
    print("⏭️  SKIPPED subtitle: too short (Xs < minimum)")
}
```

#### 3. Enhanced Console Logging

Added detailed logs for debugging:
- `🆕 NEW subtitle X starting at Xs`
- `⏱️  EXTENDING subtitle X: duration now Xs`
- `💾 SAVED subtitle X: startTime → endTime (duration: Xs)`
- `⏭️  SKIPPED subtitle X: too short (Xs < minimum)`
- `📊 EXTRACTION SUMMARY` at the end

#### 4. Three Save Points with Duration Checks

1. **When text changes:**
   ```swift
   if text != previousText {
       // Check duration and save if >= minimum
   }
   ```

2. **When text disappears:**
   ```swift
   if noTextDetected {
       // Check duration and save if >= minimum
   }
   ```

3. **At end of video:**
   ```swift
   // Finalize any remaining subtitle
   // Check duration and save if >= minimum
   ```

### ✅ New Documentation Files

#### `SUBTITLE_DURATION_GUIDE.md`
Complete guide covering:
- How duration tracking works
- Configuration examples
- Pre-defined configurations
- Troubleshooting

#### `DURATION_TRACKING_EXPLAINED.md`
Visual explanations with:
- Timeline diagrams
- Code flow examples
- State machine diagrams
- Real-world scenarios

#### `SubtitleExtractionExamples.swift`
9 practical examples showing:
- 2-second minimum extraction (your requirement)
- Custom duration settings
- Adaptive frame extraction
- Progress reporting
- Post-extraction filtering

## How It Works Now

### Before (Without Duration Filter)
```
Frame 1 (0.0s): "Hello" → Subtitle 1: 0.0s → 0.5s
Frame 2 (0.5s): "Hello" → Subtitle 2: 0.5s → 1.0s
Frame 3 (1.0s): "Hello" → Subtitle 3: 1.0s → 1.5s
...
Result: 10+ subtitle entries for the same text ❌
```

### After (With Duration Filter)
```
Frame 1 (0.0s): "Hello" ─┐
Frame 2 (0.5s): "Hello"  ├─► Grouped into ONE subtitle
Frame 3 (1.0s): "Hello"  │
Frame 4 (1.5s): "Hello"  │
Frame 5 (2.0s): "Hello" ─┘
Result: 1 subtitle entry: 0.0s → 2.0s (duration: 2.0s) ✅
```

## Usage

### Quick Start (2-Second Minimum)

```swift
let processor = SubtitleProcessor(
    frameInterval: 0.5,
    languages: ["fr"],
    skipDuplicates: true,           // ⭐ REQUIRED
    filterConfig: .strictDuration   // ⭐ 2-second minimum
)

let subtitles = try await processor.process(
    inputURL: videoURL,
    outputURL: srtURL
)
```

### Custom Duration

```swift
let config = SmartTextFilter.FilterConfiguration(
    minimumSubtitleDuration: 3.0,   // Your custom minimum
    textSimilarityThreshold: 0.90,
    // ... other settings
)

let processor = SubtitleProcessor(
    frameInterval: 0.5,
    languages: ["fr"],
    skipDuplicates: true,           // ⭐ REQUIRED
    filterConfig: config
)
```

## Key Requirements

### ✅ Must Have
1. **`skipDuplicates: true`** - Enables frame grouping
2. **`minimumSubtitleDuration`** - Sets minimum duration
3. **Frame interval ≤ minimum duration** - Ensures enough samples

### ⚠️ Common Mistakes
1. **`skipDuplicates: false`** → Creates separate entry for each frame
2. **Frame interval too large** → May miss text changes
3. **Similarity threshold too strict** → Won't group OCR variations

## Console Output Example

```
🔎 Processing frame at 10.00s (frame 1920x1080)
✅ TEXT FOUND: "Bonjour le monde"
🆕 NEW subtitle 1 starting at 10.00s

🔎 Processing frame at 10.50s (frame 1920x1080)
✅ TEXT FOUND: "Bonjour le monde"
⏱️  EXTENDING subtitle 1: duration now 0.50s

🔎 Processing frame at 11.00s (frame 1920x1080)
✅ TEXT FOUND: "Bonjour le monde"
⏱️  EXTENDING subtitle 1: duration now 1.00s

🔎 Processing frame at 11.50s (frame 1920x1080)
✅ TEXT FOUND: "Bonjour le monde"
⏱️  EXTENDING subtitle 1: duration now 1.50s

🔎 Processing frame at 12.00s (frame 1920x1080)
✅ TEXT FOUND: "Au revoir"
💾 SAVED subtitle 1: 10.00s → 11.50s (duration: 1.50s)
   Text: "Bonjour le monde"
⏭️  SKIPPED: too short (1.50s < 2.00s)
🆕 NEW subtitle 2 starting at 12.00s

============================================================
📊 EXTRACTION SUMMARY
============================================================
✅ Total subtitles extracted: 5
⏱️  Minimum duration filter: 2.0s
🎯 Text similarity threshold: 90%
============================================================
```

## Testing

To test the changes:

1. **Use `.strictDuration` config** for 2-second minimum
2. **Monitor console logs** to see grouping in action
3. **Check SRT output** - should only contain subtitles ≥ 2 seconds
4. **Verify duration** in subtitle entries

## Benefits

✅ **One subtitle per text appearance** (not per frame)  
✅ **Filtered by duration** (removes brief noise)  
✅ **Accurate text matching** (Levenshtein distance)  
✅ **Configurable thresholds** (minimum duration, similarity)  
✅ **Detailed logging** (easy debugging)  
✅ **Pre-configured presets** (easy setup)  

## Files Modified

1. ✅ `SmartTextFilter.swift` - Added duration config, improved similarity
2. ✅ `SubtitleProcessor.swift` - Added duration checks, enhanced logging

## Files Created

1. ✅ `SUBTITLE_DURATION_GUIDE.md` - Complete usage guide
2. ✅ `DURATION_TRACKING_EXPLAINED.md` - Visual explanations
3. ✅ `SubtitleExtractionExamples.swift` - Code examples

## Next Steps

1. **Test with your video** using `.strictDuration` config
2. **Review console logs** to verify grouping behavior
3. **Check SRT output** for expected results
4. **Adjust thresholds** if needed (duration, similarity)

The system now properly groups consecutive frames into single subtitle entries and only saves those that meet your minimum duration requirement! 🎉
