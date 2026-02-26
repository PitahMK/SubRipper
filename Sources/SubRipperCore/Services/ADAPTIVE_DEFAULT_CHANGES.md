# Adaptive Extraction Mode - Now Default and Simplified

## Summary of Changes

**Date**: February 25, 2026

### What Changed

The app now **always uses Adaptive Extraction mode** by default. This intelligent frame detection system only extracts text when content actually changes, making the process more efficient and reducing duplicate processing.

### Why This Change?

- **Better Performance**: Only processes frames with new content
- **Cleaner Output**: Automatically avoids processing static logos and repeated frames
- **Simpler UX**: Users don't need to understand technical settings
- **Optimal Defaults**: Settings are pre-configured for best results

### Technical Details

#### 1. **Default Settings Changed** (`ExtractionViewModel.swift`)

**Before:**
```swift
var extractionMode: ExtractionMode = .fixedInterval
var frameInterval: Double = 0.2
var adaptiveSensitivity: AdaptiveSensitivity = .sensitive
var skipDuplicates: Bool = false
```

**After:**
```swift
var extractionMode: ExtractionMode = .adaptive  // Always adaptive
var adaptiveSensitivity: AdaptiveSensitivity = .balanced  // Balanced (1.2%)
var skipDuplicates: Bool = true  // Enabled by default
```

#### 2. **UI Simplified** (`SettingsView.swift`)

**Removed from UI:**
- ❌ Extraction Mode picker (Fixed Interval vs Adaptive)
- ❌ Frame Interval slider (not needed in adaptive mode)
- ❌ Sensitivity picker (set to balanced by default)

**Added to UI:**
- ✅ Info badge showing "Adaptive Extraction Enabled" with sparkle icon
- ✅ Description: "Intelligently extracts text only when content changes"

**Still Configurable:**
- ✅ Skip Duplicate Frames toggle (enabled by default)
- ✅ Smart Filtering mode (Off/Permissive/Balanced/Aggressive)
- ✅ Filter Logos & Watermarks toggle
- ✅ Filter by Position toggle

### How Adaptive Mode Works

The **Adaptive Extraction** mode uses the `FrameDifferenceDetector` to:

1. **Compare consecutive frames** for visual changes
2. **Calculate pixel difference** between frames
3. **Only extract text** when difference exceeds threshold (1.2% for balanced)
4. **Skip static content** like persistent logos or watermarks

### Sensitivity Configuration (Hidden from UI)

The **Balanced sensitivity (1.2%)** threshold is optimal for most videos:

- **Sensitive (0.8%)**: Detects even tiny changes (not needed, creates duplicates)
- **Balanced (1.2%)**: ✅ **Default** - Catches all subtitle changes without noise
- **Aggressive (2.0%)**: Only major changes (might miss quick subtitles)

### Benefits for Users

1. **Faster Processing**: Skips unchanged frames automatically
2. **Cleaner Results**: No duplicate text from static frames
3. **Better Accuracy**: Focuses OCR on frames with actual content changes
4. **Less Confusion**: No need to understand technical extraction strategies

### Migration Notes

**For Existing Users:**
- Previous "Fixed Interval" settings will automatically switch to Adaptive mode
- Skip Duplicates will be enabled automatically (recommended)
- Processing may be faster and produce cleaner results

**For Developers:**
- `extractionMode`, `frameInterval`, and `adaptiveSensitivity` properties still exist in `ExtractionViewModel` for backward compatibility
- UI no longer exposes these options
- Can still be programmatically changed if needed for testing

### Code Changes Summary

**Files Modified:**
1. `ExtractionViewModel.swift` - Changed default values
2. `SettingsView.swift` - Removed UI controls, added info badge
3. `ContentView.swift` - Removed unused bindings
4. `SmartTextFilter.swift` - Fixed unused variable warning

**Lines of Code:**
- **Removed**: ~60 lines (UI controls, conditional logic)
- **Added**: ~10 lines (info badge, comments)
- **Net Reduction**: ~50 lines of code

### Testing Recommendations

After this change, test with:

1. **Music videos with fast text changes** - Should capture all lyrics
2. **Videos with static watermarks** - Should ignore persistent logos
3. **Videos with slow subtitle changes** - Should detect all transitions
4. **Videos with no text** - Should skip all frames efficiently

### Configuration (Advanced)

If you need to override defaults programmatically:

```swift
// In ExtractionViewModel or test code
viewModel.extractionMode = .fixedInterval  // Force fixed interval
viewModel.frameInterval = 0.5  // Check every 0.5 seconds
viewModel.adaptiveSensitivity = .aggressive  // Less sensitive detection
```

### Related Documentation

- `FrameDifferenceDetector.swift` - Implements adaptive frame detection
- `SubtitleProcessor.swift` - Uses extraction strategy
- `DUPLICATE_DETECTION_FIX.md` - Technical details on duplicate handling

---

**Result**: A simpler, more efficient subtitle extraction experience with intelligent defaults. 🎉
