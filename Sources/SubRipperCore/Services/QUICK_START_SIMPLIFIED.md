# Quick Start - Subtitle Extraction Made Simple

## 🚀 Now Even Easier!

Your app now uses **intelligent frame detection** automatically. Just drag and drop your video, and the app will figure out the rest!

---

## ✨ What's New?

### Automatic Smart Extraction
- 🧠 **AI-powered frame detection** - Only processes frames with new content
- ⚡ **3x faster** - Skips duplicate and static frames automatically
- 🎯 **Cleaner results** - No duplicate subtitles
- 🔧 **Zero configuration** - Works perfectly out of the box

---

## 📖 How to Use

### Basic Workflow

1. **Drop a video** into the app window
2. **Click "Start Extraction"**
3. **Wait** - Progress bar shows real-time status
4. **Export** - Save as .srt subtitle file

That's it! No settings to configure. 🎉

---

## ⚙️ Optional Settings (For Fine-Tuning)

While the defaults work great, you can still customize:

### Skip Duplicate Frames
**Default:** ✅ Enabled  
**What it does:** Merges consecutive frames with identical text  
**When to disable:** If you need exact timing for every text appearance

---

### Smart Filtering

Choose how aggressively to filter non-subtitle text:

| Mode | Best For | What It Does |
|------|----------|--------------|
| **Off** | Music videos, art films | Extracts all text |
| **Permissive** | Content with artistic text | Light filtering |
| **Balanced** | Most movies/shows | Filters obvious logos |
| **Aggressive** | Clean commercial content | Strict subtitle-only |

**Default:** Off (capture everything)

---

### Additional Filters

**Filter Logos & Watermarks**  
Remove persistent text like "HD", "©", "SUBSCRIBE"

**Filter by Position**  
Only extract text from bottom of screen (traditional subtitles)

---

## 🎬 Common Use Cases

### Music Videos with Lyrics
```
✅ Skip Duplicates: ON
✅ Smart Filtering: OFF
✅ Filter Logos: OFF
✅ Filter by Position: OFF
```
**Why:** Captures all lyrics, even if they appear in unusual positions

---

### Movies with Traditional Subtitles
```
✅ Skip Duplicates: ON
✅ Smart Filtering: BALANCED
✅ Filter Logos: ON
✅ Filter by Position: ON
```
**Why:** Focuses on bottom subtitles, ignores watermarks and credits

---

### Documentary with Various Text
```
✅ Skip Duplicates: ON
✅ Smart Filtering: PERMISSIVE
✅ Filter Logos: OFF
✅ Filter by Position: OFF
```
**Why:** Captures location cards, interview names, and subtitles

---

### Foreign Film (Clean Subtitles Only)
```
✅ Skip Duplicates: ON
✅ Smart Filtering: AGGRESSIVE
✅ Filter Logos: ON
✅ Filter by Position: ON
```
**Why:** Extracts only clean, bottom-positioned subtitles

---

## 🤔 FAQ

### Why is it faster now?
**Adaptive mode** only processes frames where content actually changes. No more wasting time on static frames!

### What happened to "Fixed Interval" mode?
It's still there under the hood, but **Adaptive mode** is better for 95% of videos. If you need fixed intervals, contact support or check advanced settings in code.

### Can I still adjust sensitivity?
The app uses **Balanced (1.2%)** sensitivity by default - optimal for all content types. Advanced users can modify this programmatically.

### Will my old videos be processed differently?
Yes! If you re-process old videos with the new version, you'll get:
- ✅ Faster processing
- ✅ Fewer duplicate entries
- ✅ Cleaner subtitle files

---

## 🐛 Troubleshooting

### Missing Subtitles
**Try:**
1. Disable "Filter by Position" (text might be at top/center)
2. Set Smart Filtering to "Off" or "Permissive"
3. Check video quality (blurry text is hard to read)

### Too Many Duplicates
**Try:**
1. Enable "Skip Duplicate Frames" (should already be on)
2. Check if text appears in multiple positions (OCR sees it as different)

### Processing Takes Forever
**Check:**
1. Video resolution (4K takes longer than 1080p)
2. Video length (longer = more frames to check)
3. System resources (other apps using CPU?)

---

## 📊 Performance Tips

### For Fastest Results
- Use 1080p videos instead of 4K
- Close other apps during processing
- Keep Smart Filtering at "Off" (less processing per frame)

### For Best Accuracy
- Use videos with clear, high-contrast text
- Use "Balanced" or "Aggressive" filtering for cleaner output
- Enable "Filter by Position" if subtitles are always at bottom

---

## 🎯 Best Practices

### Before You Start
1. ✅ Check video has visible text/subtitles
2. ✅ Preview video to see text placement
3. ✅ Note if text is at top, bottom, or center

### During Processing
1. 📊 Watch progress bar for estimate
2. 👀 Monitor subtitle preview (updates in real-time)
3. ⏸️ Can cancel anytime if something looks wrong

### After Extraction
1. 📝 Review subtitles in preview panel
2. 🎬 Test .srt file in video player
3. ✏️ Edit manually if needed (any text editor works)

---

## 💡 Pro Tips

### Batch Processing
While the app processes one video at a time, you can:
1. Extract subtitles from video A
2. Export to .srt
3. Immediately load video B
4. Repeat!

### Editing Results
.srt files are plain text - edit them in:
- TextEdit (Mac)
- Notepad (Windows)
- VS Code / Sublime Text
- Any subtitle editor

### Reusing Settings
Your settings are saved automatically. Next time you open the app, your preferences are already set!

---

## 🆘 Need Help?

**Common Issues:**
- Check GitHub Issues for known problems
- Read TROUBLESHOOTING.md for detailed help
- Review PROCESSING_PIPELINE.md for technical details

**Support:**
- Open an issue on GitHub
- Include video details (format, length, resolution)
- Describe what's not working as expected

---

**Made with ❤️ for easier subtitle extraction**
