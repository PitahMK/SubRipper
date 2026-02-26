# Skip Duplicates - Now Disabled by Default

## What Changed

**File:** `ExtractionViewModel.swift`  
**Line:** 104

```swift
// Before:
var skipDuplicates: Bool = true  ❌

// After:
var skipDuplicates: Bool = false  ✅
```

---

## What This Means

### Before (skipDuplicates = true)
- Repeated lyrics were merged/skipped
- Choruses only appeared once
- Result: Incomplete subtitle files for music videos

**Example:**
```srt
1
00:00:00,000 --> 00:00:05,000
Doudou tombé love

2
00:00:10,000 --> 00:00:15,000
Il est tombé dans mes bras

[Missing: Second occurrence of "Doudou tombé love" ❌]
```

---

### After (skipDuplicates = false)
- **ALL text is captured**, including repeats
- Choruses appear multiple times (as they should!)
- Result: Complete subtitle files for music videos

**Example:**
```srt
1
00:00:00,000 --> 00:00:05,000
Doudou tombé love

2
00:00:10,000 --> 00:00:15,000
Il est tombé dans mes bras

3
00:00:20,000 --> 00:00:25,000
Doudou tombé love  ✅ Captured!

4
00:00:30,000 --> 00:00:35,000
Affection perfection

5
00:00:45,000 --> 00:00:50,000
Doudou tombé love  ✅ Captured again!
```

---

## User Control

The user can still toggle this in the UI:

**Settings → "Skip Duplicate Frames"**
- ✅ **OFF** (default now) - Capture all text, including repeats
- ⬜ ON - Merge consecutive identical text (for movies/tutorials)

---

## Best Use Cases

### skipDuplicates = false (Default ✅)
**Perfect for:**
- 🎵 Music videos
- 🎤 Karaoke videos
- 📝 Lyrics videos
- 🎶 Songs with choruses/refrains

**Why:** Captures all repeated lyrics naturally

---

### skipDuplicates = true
**Perfect for:**
- 🎬 Movies
- 📺 TV shows
- 🎓 Tutorials
- 📹 Documentary videos

**Why:** Prevents spam of identical consecutive frames

---

## Technical Details

### What Happens Under the Hood

**With `skipDuplicates = false`:**
```swift
// In SubtitleProcessor.swift
if let pending = currentSubtitle {
    let similarity = calculateSimilarity(pending.text, text)
    
    if skipDuplicates && similarity > 0.9 {
        // This block is SKIPPED (skipDuplicates = false)
    } else {
        // Always creates new subtitle for different text
        // OR repeated text (when skipDuplicates = false)
        let finalizedEntry = SubtitleEntry(...)
        subtitleEntries.append(finalizedEntry)
    }
}
```

**Result:** Every distinct text occurrence gets its own subtitle entry.

---

## Performance Impact

### Before:
- Fewer subtitle entries
- Faster SRT generation
- Missing repeated content ❌

### After:
- More subtitle entries (complete)
- Slightly larger SRT files
- All content captured ✅

**Impact:** Negligible - still processes in real-time!

---

## Verification

After this change, when you process a music video:

### Check Console Output:
```
✅ Extraction complete! Total subtitles: 45
📊 extractedSubtitles array has: 45 items
```

If you see **more subtitles** than before → ✅ Working!

### Check SRT File:
- Look for repeated lyrics
- Verify choruses appear multiple times
- Count subtitle entries (should match all text appearances)

---

## Reverting (If Needed)

To go back to skipping duplicates:

**Option 1: In UI**
- Settings → Toggle "Skip Duplicate Frames" **ON**

**Option 2: In Code**
```swift
// ExtractionViewModel.swift, line 104
var skipDuplicates: Bool = true  // Changed back to true
```

---

## Related Files

This setting affects:
- ✅ `ExtractionViewModel.swift` - Stores the setting
- ✅ `SettingsView.swift` - Displays the toggle
- ✅ `SubtitleProcessor.swift` - Uses the setting during extraction
- ✅ `ContentView.swift` - Passes setting to SubtitleProcessor

---

## Summary

**What:** Changed default from `skipDuplicates = true` to `false`  
**Why:** Music videos need repeated lyrics captured  
**Impact:** All repeated text now appears in output  
**User control:** Still available via UI toggle  

**Result: Complete, accurate subtitle files for music videos!** 🎵✅
