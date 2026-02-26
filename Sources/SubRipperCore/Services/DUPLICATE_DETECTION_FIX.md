# Fixing Missing Repeated Text (Music Videos)

## Problem: Some Repeated Text is Missing

You're seeing this issue:
```
✅ Verse 1: "Doudou tombé love"     → Captured
❌ Chorus:  "Doudou tombé love"     → Missing!
✅ Verse 2: "Il est tombé dans"     → Captured
❌ Chorus:  "Doudou tombé love"     → Missing again!
```

**Root Cause:** The "Skip Duplicate Frames" feature is enabled, which removes repeated text.

---

## Quick Fix

### In Your App UI:

**Disable "Skip Duplicate Frames":**

1. Open your app
2. Find the **Settings** section
3. Look for **"Skip Duplicate Frames"** toggle
4. **Turn it OFF** ❌

This is controlled in `SettingsView.swift`:
```swift
Toggle("Skip Duplicate Frames", isOn: $skipDuplicates)
```

---

## Why This Happens

### The Duplicate Detection Logic (SubtitleProcessor.swift)

```swift
// In SubtitleProcessor.swift - process() method:

if let pending = currentSubtitle {
    let similarity = calculateSimilarity(pending.text, text)
    
    if skipDuplicates && similarity > 0.9 {
        // Same text as previous - just extend duration
        currentSubtitle?.lastSeenTime = time
        
        // ⚠️ Does NOT create a new subtitle entry!
    } else {
        // Different text - create new subtitle
        // This is where subtitles get added
    }
}
```

### What It Does:

**With `skipDuplicates = true`:**
```
Frame 1:  "Doudou tombé love"  → Creates subtitle #1
Frame 2:  "Doudou tombé love"  → Extends subtitle #1 duration
Frame 3:  "Doudou tombé love"  → Still extending #1
Frame 10: "Il est tombé dans"  → Creates subtitle #2
Frame 20: "Doudou tombé love"  → Extends subtitle #1 (BUG!)
```

Result: Only 2 subtitles in output, missing the repeated chorus!

**With `skipDuplicates = false`:**
```
Frame 1:  "Doudou tombé love"  → Creates subtitle #1
Frame 2:  "Doudou tombé love"  → Creates subtitle #2 (duplicate)
Frame 3:  "Doudou tombé love"  → Creates subtitle #3 (duplicate)
Frame 10: "Il est tombé dans"  → Creates subtitle #4
Frame 20: "Doudou tombé love"  → Creates subtitle #5 ✅
```

Result: Many duplicates, but **all repeated lyrics are captured!**

---

## Recommended Settings for Music Videos

### Option 1: Simple - Disable Duplicate Skipping (Best for Music)

```swift
skipDuplicates: false  // Capture all text, including repeats
```

**Pros:**
- ✅ Captures all repeated lyrics (choruses, refrains)
- ✅ No lyrics are missed
- ✅ Works perfectly for music videos

**Cons:**
- ⚠️ May create many consecutive identical subtitles
- ⚠️ Longer SRT files

**When to use:** Music videos, karaoke, lyrics videos

---

### Option 2: Smart - Improve Duplicate Detection

Modify `SubtitleProcessor.swift` to only skip **consecutive** duplicates, not **all** duplicates:

```swift
// Current logic (skips ALL duplicates):
if skipDuplicates && similarity > 0.9 {
    currentSubtitle?.lastSeenTime = time
}

// Better logic (only skips CONSECUTIVE duplicates):
if skipDuplicates && similarity > 0.9 {
    // Check if this is truly consecutive or if time has passed
    let timeSinceLastSeen = CMTimeGetSeconds(time) - CMTimeGetSeconds(pending.lastSeenTime)
    
    if timeSinceLastSeen < 5.0 {  // Within 5 seconds = consecutive
        currentSubtitle?.lastSeenTime = time
    } else {
        // More than 5 seconds = new occurrence (like a chorus)
        // Create new subtitle
        let finalizedEntry = SubtitleEntry(...)
        subtitleEntries.append(finalizedEntry)
        
        currentSubtitle = PendingSubtitle(
            index: index,
            text: text,
            startTime: time,
            lastSeenTime: time
        )
        index += 1
    }
}
```

**Pros:**
- ✅ Captures repeated lyrics that come later
- ✅ Still merges truly consecutive duplicates
- ✅ Best of both worlds

**Cons:**
- ⚠️ Requires code modification
- ⚠️ Need to tune the 5-second threshold

---

## Implementation: Smart Duplicate Detection

Let me show you the exact code change needed in `SubtitleProcessor.swift`:

### Find This Section:

```swift
if let pending = currentSubtitle {
    let similarity = calculateSimilarity(pending.text, text)

    if skipDuplicates && similarity > 0.9 {
        // Same text - update the last seen time
        currentSubtitle?.lastSeenTime = time
    } else {
        // Different text - finalize previous subtitle
        // ... create new subtitle
    }
}
```

### Replace With:

```swift
if let pending = currentSubtitle {
    let similarity = calculateSimilarity(pending.text, text)

    if skipDuplicates && similarity > 0.9 {
        // Check if this is a consecutive duplicate or a later repeat
        let currentTime = CMTimeGetSeconds(time)
        let lastSeenTime = CMTimeGetSeconds(pending.lastSeenTime)
        let timeSinceLastSeen = currentTime - lastSeenTime
        
        // If less than 3 seconds apart, treat as consecutive (merge)
        // If more than 3 seconds, treat as new occurrence (chorus/refrain)
        if timeSinceLastSeen < 3.0 {
            // Consecutive duplicate - just extend duration
            currentSubtitle?.lastSeenTime = time
        } else {
            // Non-consecutive repeat (like a chorus) - create new subtitle
            let finalizedEntry = SubtitleEntry(
                index: pending.index,
                startTime: pending.startTime,
                endTime: pending.lastSeenTime,
                text: pending.text
            )
            subtitleEntries.append(finalizedEntry)
            await delegate?.didExtractSubtitle(finalizedEntry)
            await opLogger.logSubtitleExtracted(
                index: pending.index,
                text: pending.text,
                startTime: CMTimeGetSeconds(pending.startTime),
                endTime: CMTimeGetSeconds(pending.lastSeenTime)
            )

            // Start new subtitle with same text
            currentSubtitle = PendingSubtitle(
                index: index,
                text: text,
                startTime: time,
                lastSeenTime: time
            )
            index += 1
        }
    } else {
        // Different text - finalize previous subtitle
        let finalizedEntry = SubtitleEntry(
            index: pending.index,
            startTime: pending.startTime,
            endTime: pending.lastSeenTime,
            text: pending.text
        )
        subtitleEntries.append(finalizedEntry)
        await delegate?.didExtractSubtitle(finalizedEntry)
        await opLogger.logSubtitleExtracted(
            index: pending.index,
            text: pending.text,
            startTime: CMTimeGetSeconds(pending.startTime),
            endTime: CMTimeGetSeconds(pending.lastSeenTime)
        )

        // Start new subtitle
        currentSubtitle = PendingSubtitle(
            index: index,
            text: text,
            startTime: time,
            lastSeenTime: time
        )
        index += 1
    }
}
```

---

## Tuning the Time Threshold

### Adjust Based on Your Content:

```swift
// Very fast-paced (rap, EDM):
if timeSinceLastSeen < 1.5 {  // 1.5 seconds

// Normal music videos:
if timeSinceLastSeen < 3.0 {  // 3 seconds (recommended)

// Slow songs, ballads:
if timeSinceLastSeen < 5.0 {  // 5 seconds
```

**How to choose:**
- Too low (< 1s): Creates many duplicate subtitles
- Too high (> 5s): May merge distant repeats
- Sweet spot: **2-3 seconds** for most music videos

---

## Testing

### Test Case 1: Consecutive Duplicates
```
0:00 - "Hello"
0:01 - "Hello"  (same text, 1s later)
0:02 - "Hello"  (same text, 2s later)

Expected: ONE subtitle (0:00-0:02) "Hello"
```

### Test Case 2: Repeated Chorus
```
0:00 - "Hello"
0:10 - "World"
0:20 - "Hello"  (same text, but 20s later - new chorus!)

Expected: THREE subtitles
  1) 0:00-0:01 "Hello"
  2) 0:10-0:11 "World"
  3) 0:20-0:21 "Hello"  ✅ Should appear!
```

---

## Quick Reference

| Setting | Use Case | Repeated Lyrics | Duplicate Frames |
|---------|----------|-----------------|------------------|
| `skipDuplicates: false` | **Music videos** | ✅ All captured | ⚠️ Many duplicates |
| `skipDuplicates: true` + threshold | **Music videos (smart)** | ✅ All captured | ✅ Merged |
| `skipDuplicates: true` | Movies, tutorials | ⚠️ May miss repeats | ✅ Merged |

---

## Immediate Fix (No Code Changes)

### In Your App:

1. **Open Settings**
2. **Find "Skip Duplicate Frames"**
3. **Turn it OFF**
4. **Re-run extraction**

Your output will now include all repeated lyrics! ✅

---

## Example Output

### Before (skipDuplicates = true):
```srt
1
00:00:00,000 --> 00:00:10,000
Doudou tombé love

2
00:00:10,000 --> 00:00:20,000
Il est tombé dans mes bras

[Missing repeated chorus! ❌]
```

### After (skipDuplicates = false):
```srt
1
00:00:00,000 --> 00:00:03,000
Doudou tombé love

2
00:00:10,000 --> 00:00:13,000
Il est tombé dans mes bras

3
00:00:20,000 --> 00:00:23,000
Doudou tombé love  ✅ Captured!

4
00:00:30,000 --> 00:00:33,000
Affection perfection

5
00:00:45,000 --> 00:00:48,000
Doudou tombé love  ✅ Captured again!
```

---

## Summary

**Problem:** Music video choruses being skipped  
**Cause:** `skipDuplicates` feature  
**Quick fix:** Turn off "Skip Duplicate Frames" in settings  
**Smart fix:** Add time threshold to duplicate detection (3 seconds)

**For music videos, ALWAYS disable duplicate skipping!** 🎵✅
