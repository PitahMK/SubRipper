# How Duration Tracking Works

## Visual Example: Text Staying for 2 Seconds

```
Timeline:
├─────────┼─────────┼─────────┼─────────┼─────────┼─────────┤
0.0s     0.5s      1.0s      1.5s      2.0s      2.5s      3.0s

Frame 1 (0.0s): "Hello world" ───┐
Frame 2 (0.5s): "Hello world"    ├─► GROUPED INTO ONE SUBTITLE
Frame 3 (1.0s): "Hello world"    │   Start: 0.0s
Frame 4 (1.5s): "Hello world"    │   End: 2.0s
Frame 5 (2.0s): "Hello world" ───┘   Duration: 2.0s ✅ SAVED

Frame 6 (2.5s): "Goodbye"     ───┐
Frame 7 (3.0s): (no text)     ───┘   Duration: 0.5s ❌ TOO SHORT (< 2.0s)
```

## What Gets Saved in SRT

**Only subtitles meeting minimum duration:**

```srt
1
00:00:00,000 --> 00:00:02,000
Hello world

```

**Not saved** (too short):
- "Goodbye" (only 0.5 seconds)

## Code Flow

### Step-by-Step Processing

```swift
// Frame 1 at 0.0s - Text: "Hello world"
if text == "Hello world" {
    // First time seeing this text
    currentSubtitle = PendingSubtitle(
        index: 1,
        text: "Hello world",
        startTime: 0.0s,
        lastSeenTime: 0.0s
    )
}

// Frame 2 at 0.5s - Text: "Hello world"
if text == previousText {  // Same text!
    // Extend duration
    currentSubtitle.lastSeenTime = 0.5s
    // Duration is now: 0.5s - 0.0s = 0.5s
}

// Frame 3 at 1.0s - Text: "Hello world"
if text == previousText {  // Still same!
    currentSubtitle.lastSeenTime = 1.0s
    // Duration is now: 1.0s - 0.0s = 1.0s
}

// Frame 4 at 1.5s - Text: "Hello world"
if text == previousText {
    currentSubtitle.lastSeenTime = 1.5s
    // Duration is now: 1.5s - 0.0s = 1.5s
}

// Frame 5 at 2.0s - Text: "Hello world"
if text == previousText {
    currentSubtitle.lastSeenTime = 2.0s
    // Duration is now: 2.0s - 0.0s = 2.0s ✅
}

// Frame 6 at 2.5s - Text: "Goodbye" (DIFFERENT!)
if text != previousText {
    // Finalize previous subtitle
    let duration = 2.0s - 0.0s = 2.0s
    
    if duration >= minimumDuration {  // 2.0s >= 2.0s ✅
        // SAVE IT!
        subtitles.append(SubtitleEntry(
            index: 1,
            startTime: 0.0s,
            endTime: 2.0s,
            text: "Hello world"
        ))
    }
    
    // Start new subtitle
    currentSubtitle = PendingSubtitle(
        index: 2,
        text: "Goodbye",
        startTime: 2.5s,
        lastSeenTime: 2.5s
    )
}

// Frame 7 at 3.0s - No text detected
if noText {
    // Finalize "Goodbye" subtitle
    let duration = 2.5s - 2.5s = 0.0s... wait, update:
    // Actually duration = lastSeenTime - startTime = 2.5s - 2.5s = 0.0s
    // But we should have updated at 2.5s, so it's 0.5s gap
    
    let duration = 2.5s - 2.5s = 0.5s
    
    if duration >= minimumDuration {  // 0.5s >= 2.0s ❌
        // TOO SHORT - DON'T SAVE
    }
}
```

## Real-World Example: Music Video Lyrics

```
Video Timeline with Lyrics:

├────────┼────────┼────────┼────────┼────────┼────────┤
0s      5s      10s      15s      20s      25s      30s

"Je suis là"        ████████████████        (5s → 15s) = 10s ✅
                                     
"Pour toi"                           ██     (20s → 21s) = 1s ❌

"Toujours"                              ████████████  (22s → 30s) = 8s ✅
```

### SRT Output:

```srt
1
00:00:05,000 --> 00:00:15,000
Je suis là

2
00:00:22,000 --> 00:00:30,000
Toujours

```

**Note**: "Pour toi" was filtered out because it only appeared for 1 second (less than 2-second minimum).

## Key Configuration Parameters

### 1. `skipDuplicates: Bool`

**`true`** (Recommended):
- Groups consecutive frames with same text
- One subtitle entry per text appearance
- **Result**: `10.0s → 12.5s "Hello"`

**`false`**:
- Creates new subtitle for each frame
- Multiple entries for same text
- **Result**: 
  ```
  10.0s → 10.5s "Hello"
  10.5s → 11.0s "Hello"
  11.0s → 11.5s "Hello"
  ...
  ```

### 2. `minimumSubtitleDuration: TimeInterval`

Filters out text that appears too briefly:
- **0.3s**: Very permissive, catches brief flashes
- **0.5s**: Default, good balance
- **2.0s**: Strict, only text visible for 2+ seconds
- **5.0s**: Very strict, only long-lasting text

### 3. `textSimilarityThreshold: Double`

How similar text must be to be considered "the same":
- **0.80 (80%)**: Very lenient, "Hello" ≈ "Hello!" ≈ "Helo"
- **0.85 (85%)**: Balanced, handles minor OCR errors
- **0.90 (90%)**: Strict, requires very close match
- **1.0 (100%)**: Exact match only

## Common Scenarios

### Scenario 1: Lyrics Stay On Screen

```
Frame 1-10 (0s → 5s): "La vie en rose" ✅ 5 seconds → SAVED
```

### Scenario 2: Flash Text (Logo)

```
Frame 1-2 (0s → 1s): "SUBSCRIBE" ❌ 1 second → FILTERED OUT
```

### Scenario 3: OCR Variations

```
Frame 1: "Hello world"
Frame 2: "Hello world!"  (85% similar)
Frame 3: "Hello world"

→ Treated as ONE subtitle if similarity >= 0.85
```

### Scenario 4: Text Changes Quickly

```
Frame 1-2 (0s → 1s): "Bonjour" ❌ Too short
Frame 3-4 (1s → 2s): "Hello"   ❌ Too short
Frame 5-8 (2s → 5s): "Salut"   ✅ 3 seconds → SAVED
```

## Implementation Details

### Internal State Machine

```
STATE: NO_SUBTITLE
  ↓ [Text detected]
STATE: TRACKING_SUBTITLE (index=1, start=X, last=X, text="...")
  ↓ [Same text] → Update lastSeenTime
  ↓ [Same text] → Update lastSeenTime
  ↓ [Same text] → Update lastSeenTime
  ↓ [Different text OR no text]
  → Check duration: if >= minimum → SAVE
  → Reset to NO_SUBTITLE or start new TRACKING_SUBTITLE
```

### Similarity Check (Levenshtein Distance)

```swift
// Example: Compare "Hello world" vs "Hello world!"
// 
// Levenshtein distance = 1 (one character different: '!')
// Max length = 12
// Similarity = 1 - (1/12) = 1 - 0.083 = 0.917 (91.7%)
//
// Since 0.917 > 0.85 threshold → SAME TEXT
```

## Summary

✅ **One subtitle entry = one continuous text appearance**  
✅ **Duration = lastSeenTime - startTime**  
✅ **Only saved if duration >= minimum requirement**  
✅ **Minor OCR variations handled via similarity threshold**  
✅ **Set `skipDuplicates: true` to enable grouping**  

This ensures your SRT file contains **only meaningful subtitles** that stayed on screen long enough, not every single frame that was processed.
