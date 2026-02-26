# Visual Guide: Frame Grouping and Duration Filtering

## The Problem You Had

**Before**: Each frame with text created a separate subtitle entry

```
Video Timeline:
├────┼────┼────┼────┼────┼────┼────┼────┤
0s   0.5s  1s   1.5s  2s   2.5s  3s   3.5s

Text: "Hello" appears at all frames

SRT Output (WRONG):
1
00:00:00,000 --> 00:00:00,500
Hello

2
00:00:00,500 --> 00:00:01,000
Hello

3
00:00:01,000 --> 00:00:01,500
Hello

4
00:00:01,500 --> 00:00:02,000
Hello

... (many duplicates) ❌
```

## The Solution Now

**After**: Consecutive frames are grouped into ONE subtitle entry

```
Video Timeline:
├────┼────┼────┼────┼────┼────┼────┼────┤
0s   0.5s  1s   1.5s  2s   2.5s  3s   3.5s

Text: "Hello" ████████████████████████████ (stays visible)

SRT Output (CORRECT):
1
00:00:00,000 --> 00:00:03,500
Hello

✅ ONE entry, correct duration
```

## How Duration Filtering Works

```
Setting: minimumSubtitleDuration = 2.0 seconds

Timeline:
├─────┼─────┼─────┼─────┼─────┼─────┼─────┤
0s    1s    2s    3s    4s    5s    6s

Text A: █████████████████ (0s → 3s) = 3s
        Duration: 3.0s >= 2.0s ✅ SAVED

Text B: ████ (3s → 4s) = 1s  
        Duration: 1.0s < 2.0s ❌ FILTERED OUT

Text C: ████████████████████████ (4s → 6s) = 2s
        Duration: 2.0s >= 2.0s ✅ SAVED

SRT Output:
1
00:00:00,000 --> 00:00:03,000
Text A

2
00:00:04,000 --> 00:00:06,000
Text C

(Text B not included - too short)
```

## Real Example: Music Video Lyrics

```
Video: 30 seconds, checking frames every 0.5s

Timeline:
├─────┼─────┼─────┼─────┼─────┼─────┤
0s    5s   10s   15s   20s   25s   30s

"Je suis là"    ████████████████████  (2s → 12s)
                Duration: 10s ✅

"Pour"                              █  (14s → 14.5s)
                                    Duration: 0.5s ❌

"Toujours"                            ████████████████  (16s → 28s)
                                      Duration: 12s ✅

Frames Processed: 60 frames (30s ÷ 0.5s interval)
Subtitle Entries Created: 2 (only text visible ≥ 2s)

SRT Output:
1
00:00:02,000 --> 00:00:12,000
Je suis là

2
00:00:16,000 --> 00:00:28,000
Toujours
```

## Text Similarity Matching

How the system determines if text is "the same":

```
Frame 1: "Hello world"     ─┐
Frame 2: "Hello world!"    ├─► 91% similar → SAME TEXT
Frame 3: "Hello world"     ─┘

Threshold: 85% (default)
Result: Grouped into ONE subtitle

────────────────────────────────────────────

Frame 1: "Bonjour"         ─┐
Frame 2: "Au revoir"       ─┘
                            
Similarity: 15%
Result: Two SEPARATE subtitles
```

### Levenshtein Distance Example

```
Text 1: "Hello world"  (12 characters)
Text 2: "Hello world!" (13 characters)

Differences: 1 character ('!' added)
Distance: 1
Max Length: 13

Similarity = 1 - (1/13) = 1 - 0.077 = 0.923 (92.3%)

Since 92.3% > 85% threshold → SAME TEXT ✅
```

## Configuration Impact

### Example Video: 10 seconds with text "Hello" visible 0s → 10s

#### Config 1: `.default` (0.5s minimum)
```
minimumSubtitleDuration: 0.5s
Result: ✅ SAVED (10s > 0.5s)

1
00:00:00,000 --> 00:00:10,000
Hello
```

#### Config 2: `.strictDuration` (2.0s minimum)
```
minimumSubtitleDuration: 2.0s
Result: ✅ SAVED (10s > 2.0s)

1
00:00:00,000 --> 00:00:10,000
Hello
```

#### Config 3: Custom (15.0s minimum)
```
minimumSubtitleDuration: 15.0s
Result: ❌ FILTERED OUT (10s < 15.0s)

(empty SRT file)
```

## skipDuplicates Parameter

### skipDuplicates: true ✅ (CORRECT)

```
Frame 1: "Hello" ─┐
Frame 2: "Hello" ─├─► Grouped into ONE entry
Frame 3: "Hello" ─┘

SRT:
1
00:00:00,000 --> 00:00:01,500
Hello
```

### skipDuplicates: false ❌ (WRONG)

```
Frame 1: "Hello" → Entry 1
Frame 2: "Hello" → Entry 2
Frame 3: "Hello" → Entry 3

SRT:
1
00:00:00,000 --> 00:00:00,500
Hello

2
00:00:00,500 --> 00:00:01,000
Hello

3
00:00:01,000 --> 00:00:01,500
Hello
```

## Processing Flow Diagram

```
START
  ↓
Extract Frame
  ↓
Recognize Text → [No text] → Finalize current subtitle
  ↓                           (check duration)
[Text found]
  ↓
Compare with current subtitle
  ↓
┌─────────────┴──────────────┐
│                             │
SAME TEXT                  DIFFERENT TEXT
│                             │
Update lastSeenTime       Finalize old subtitle
│                         (check duration)
└─────────────┬──────────────┤
              │              │
              ↓              ↓
         Continue        Start new subtitle
              │              │
              └──────┬───────┘
                     ↓
              More frames?
                     ↓
              ┌─────┴─────┐
             YES          NO
              │            │
              └→ Loop      ↓
                      Finalize last
                      (check duration)
                           ↓
                      Save to SRT
                           ↓
                         END
```

## Duration Check Logic

```swift
// When text changes or disappears:

let duration = lastSeenTime - startTime

if duration >= minimumSubtitleDuration {
    // ✅ SAVE
    subtitles.append(SubtitleEntry(
        startTime: startTime,
        endTime: lastSeenTime,
        text: text
    ))
} else {
    // ❌ SKIP (too short)
    print("Filtered out: only \(duration)s")
}
```

## Complete Example: Step by Step

```
Video: 5 seconds, frameInterval: 1.0s, minimum: 2.0s

Frame 0 (0s): "Hello" 
  Action: Start subtitle 1
  State: subtitle(index=1, start=0s, last=0s, text="Hello")

Frame 1 (1s): "Hello"
  Action: Same text → extend duration
  State: subtitle(index=1, start=0s, last=1s, text="Hello")

Frame 2 (2s): "Hello"
  Action: Same text → extend duration
  State: subtitle(index=1, start=0s, last=2s, text="Hello")

Frame 3 (3s): "Goodbye"
  Action: Different text!
  Check: duration = 2s - 0s = 2s
  Compare: 2s >= 2s ✅
  Save: Subtitle 1 (0s → 2s "Hello")
  
  Start subtitle 2
  State: subtitle(index=2, start=3s, last=3s, text="Goodbye")

Frame 4 (4s): "Goodbye"
  Action: Same text → extend duration
  State: subtitle(index=2, start=3s, last=4s, text="Goodbye")

Frame 5 (5s): (end of video)
  Action: Finalize subtitle 2
  Check: duration = 4s - 3s = 1s
  Compare: 1s >= 2s ❌
  Skip: Subtitle 2 too short

RESULT:
1
00:00:00,000 --> 00:00:02,000
Hello

(Only 1 subtitle saved)
```

## Quick Reference

| Setting | Description | Your Value |
|---------|-------------|------------|
| `skipDuplicates` | Group consecutive frames | **`true`** ✅ |
| `minimumSubtitleDuration` | Minimum duration (seconds) | **`2.0`** ⭐ |
| `textSimilarityThreshold` | How similar = same (0-1) | **`0.90`** (90%) |
| `frameInterval` | Time between frame checks | **`0.5`** seconds |
| `filterConfig` | Pre-configured preset | **`.strictDuration`** |

## Configuration Presets

```swift
.default
├─ minimumDuration: 0.5s
├─ similarity: 85%
└─ Use case: General subtitle extraction

.extractAll
├─ minimumDuration: 0.3s
├─ similarity: 80%
└─ Use case: Catch all text (very permissive)

.strictDuration ⭐
├─ minimumDuration: 2.0s
├─ similarity: 90%
└─ Use case: Your requirement (2+ seconds only)
```

## Summary

✅ **One subtitle = one continuous text appearance**  
✅ **Duration = time text stays on screen**  
✅ **Only saved if duration ≥ minimum**  
✅ **Minor OCR variations handled automatically**  
✅ **Set `skipDuplicates: true` to enable**  

**Your configuration:**
```swift
SubtitleProcessor(
    frameInterval: 0.5,
    languages: ["fr"],
    skipDuplicates: true,         // Groups frames
    filterConfig: .strictDuration // 2s minimum
)
```

**Result:** SRT file with only text visible for 2+ seconds! 🎉
