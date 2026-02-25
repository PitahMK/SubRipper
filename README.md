# SubRipper

Extract text from video frames using OCR and convert to SRT subtitle format.

## Overview

SubRipper is a macOS command-line tool that analyzes video files, extracts text from frames using Apple's Vision framework, and generates standard SRT subtitle files. Perfect for extracting hardcoded subtitles or creating subtitles from text overlays in videos.

## Features

- **Accurate OCR**: Uses Apple's Vision framework with auto-language detection
- **Frame Extraction**: AVFoundation-based frame extraction at configurable intervals
- **Smart Duplicate Detection**: Automatically merges consecutive frames with identical text
- **SRT Format**: Generates standard SubRip subtitle format compatible with all media players
- **Progress Reporting**: Real-time progress updates with optional verbose mode
- **Memory Efficient**: Streaming architecture processes one frame at a time
- **Multi-language Support**: Auto-detect multiple languages or specify priority languages

## Requirements

- macOS 13.0 (Ventura) or later
- Swift 5.9 or later
- Xcode command line tools (for building)

## Installation

### Build from Source

```bash
cd SubRipper
swift build -c release
```

The executable will be at `.build/release/subripper`

### Optional: Install to PATH

```bash
cp .build/release/subripper /usr/local/bin/
```

## Usage

### Basic Usage

```bash
subripper input.mp4 output.srt
```

### Custom Frame Interval

Extract frames every 1 second instead of the default 0.5 seconds:

```bash
subripper input.mp4 output.srt --interval 1.0
```

### Multiple Languages

Specify language priority for OCR:

```bash
subripper input.mp4 output.srt --languages "en,es,fr"
```

### Verbose Progress

Show detailed progress with timestamps:

```bash
subripper input.mp4 output.srt --verbose
```

### All Options

```bash
USAGE: subripper <input-video> <output-srt> [--interval <interval>] [--languages <languages>] [--verbose] [--skip-duplicates]

ARGUMENTS:
  <input-video>           Path to the input video file
  <output-srt>            Path to the output SRT file

OPTIONS:
  -i, --interval <interval>
                          Frame extraction interval in seconds (default: 0.5)
  -l, --languages <languages>
                          Recognition languages in priority order (comma-separated, e.g., 'en,es,fr') (default: en)
  -v, --verbose           Show detailed progress information
  --skip-duplicates       Skip duplicate text from consecutive frames (default: true)
  --version               Show the version.
  -h, --help              Show help information.
```

## How It Works

1. **Frame Extraction**: Extracts video frames at specified intervals (default: every 0.5 seconds)
2. **Text Recognition**: Uses Vision framework to detect and extract text from each frame
3. **Duplicate Filtering**: Merges consecutive frames with similar text to avoid redundant subtitles
4. **SRT Generation**: Formats extracted text with timestamps into standard SRT format

## SRT Format

SubRipper generates standard SubRip subtitle files with the format:

```
1
00:00:00,500 --> 00:00:02,000
First subtitle text

2
00:00:02,500 --> 00:00:05,000
Second subtitle
Can span multiple lines

```

## Supported Video Formats

- MP4 (.mp4)
- QuickTime (.mov)
- M4V (.m4v)
- AVI (.avi) - if codecs are available

Any format supported by AVFoundation on macOS should work.

## Examples

### Extract subtitles from a movie

```bash
subripper movie.mp4 movie.srt
```

### Process with different frame interval

```bash
# Faster processing, may miss quick subtitle changes
subripper video.mp4 output.srt --interval 1.0

# More accurate but slower
subripper video.mp4 output.srt --interval 0.25
```

### Multi-language content

```bash
# Prioritize Spanish, then English
subripper spanish-video.mp4 output.srt --languages "es,en"
```

## Troubleshooting

### No text detected

- Ensure the video actually contains visible text
- Try reducing the frame interval: `--interval 0.25`
- Check if the text is large enough (very small text may be filtered out)

### Incorrect text recognition

- Specify the correct language: `--languages "fr"` for French
- Try using a different frame interval
- Ensure video quality is sufficient

### Video cannot be read

- Verify the video file is not corrupted
- Check file permissions
- Ensure the video codec is supported by macOS

## Performance

- **Processing Speed**: Approximately 2-5x real-time (depends on text density)
- **Memory Usage**: ~100-200 MB for typical videos
- **Scales**: Linearly with video length due to streaming architecture

## Future Features

- SwiftUI GUI application
- Batch processing multiple videos
- Real-time preview during extraction
- Subtitle editing capabilities
- Additional output formats (VTT, ASS)

## Architecture

SubRipper uses a modular, actor-based architecture:

- **FrameExtractor**: AVFoundation-based frame extraction
- **TextRecognizer**: Vision framework OCR with spatial sorting
- **SubtitleProcessor**: Pipeline coordinator
- **SRTGenerator**: SRT file generation
- **ProgressReporter**: User feedback

All components use Swift Concurrency (async/await) for efficient, thread-safe processing.

## Contributing

Contributions are welcome! The codebase is designed to be clean, modular, and extensible.

## License

This project is provided as-is for educational and personal use.

## Credits

Built with:
- Swift 5.9+
- AVFoundation (Apple)
- Vision (Apple)
- ArgumentParser (Apple)
