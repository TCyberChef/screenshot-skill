---
name: screenshot
version: 1.0.0
description: Take screenshots, analyze screen content, extract text via OCR, and create visual guides on macOS. Uses CleanShot X with native screencapture fallback. Use when user asks to "look at my screen", "take a screenshot", "capture this", "make a guide with screenshots", "read text from screen", or needs visual context for debugging.
allowed-tools: Read, Bash, Write, Edit, Glob, AskUserQuestion
---

# Screenshot: See and Capture the Mac Screen

Take screenshots, analyze visual content, extract screen text, and create step-by-step guides with embedded images.

## Rule: Terminal Only

By default, only capture the terminal window (iTerm2). Do NOT capture full screen or other applications unless the user explicitly asks for a specific app or full screen. This avoids capturing personal or sensitive content from other windows.

- Default capture: `bash scripts/capture.sh app iTerm2`
- Only use `full`, `area`, or other app names when the user explicitly requests it

## Quick Reference

| Task | Command |
|------|---------|
| Capture area (interactive) | `bash scripts/capture.sh area` |
| Capture full screen | `bash scripts/capture.sh full` |
| Capture window | `bash scripts/capture.sh window` |
| Capture region | `bash scripts/capture.sh region X,Y,W,H` |
| Capture app window by name | `bash scripts/capture.sh app Safari` |
| List visible windows | `bash scripts/capture.sh list-windows` |
| OCR text extraction | `bash scripts/capture.sh cleanshot text` |
| Annotate image | `bash scripts/capture.sh cleanshot annotate --filepath /path/to/img.png` |
| Scrolling capture | `bash scripts/capture.sh cleanshot scroll --start --autoscroll` |
| Pin for reference | `bash scripts/capture.sh cleanshot pin --filepath /path/to/img.png` |

Scripts are at: `scripts/capture.sh`

## Core Workflow: Capture and Analyze

### Step 1: Take the screenshot

For automated capture-then-analyze workflows, use native modes (area/full/window). They save to a known path and print it:

```bash
# Interactive area selection - user draws a rectangle
filepath=$(bash scripts/capture.sh area)

# Full screen
filepath=$(bash scripts/capture.sh full)

# Specific window (user clicks it)
filepath=$(bash scripts/capture.sh window --no-shadow)
```

The script prints the saved file path (e.g., `/tmp/claude-screenshots/screenshot_20260211_143022.png`).

### Step 2: Analyze with Read tool

Use the Read tool with the captured file path. Claude can see and analyze the image:

- Describe what's on screen
- Identify UI elements, errors, status indicators
- Read text from the image
- Compare against expected state
- Spot issues in terminal output, dashboards, etc.

### Step 3: Act on findings

Based on the analysis, take action - fix an issue, document what you see, answer the user's question.

## Workflows

### "Look at my screen" - Quick Analysis

1. `bash scripts/capture.sh area` (or `full` for everything)
2. Read the captured file to analyze
3. Describe what you see and respond to the user's question

### "Extract text from screen" - OCR

**Option A - CleanShot OCR (interactive, copies to clipboard):**
```bash
bash scripts/capture.sh cleanshot text
```
User selects area, CleanShot extracts text to clipboard.

**Option B - Visual analysis (automated):**
1. Capture with `bash scripts/capture.sh area`
2. Read the image - Claude can read text from screenshots directly

### "Make a guide with screenshots" - Documentation

For creating step-by-step visual guides:

1. **Plan the steps** - List what needs to be demonstrated
2. **Capture each step** sequentially:
   ```bash
   step1=$(bash scripts/capture.sh area)
   # ... user performs next action ...
   step2=$(bash scripts/capture.sh area)
   # etc.
   ```
3. **Build the markdown guide** with embedded images:
   ```markdown
   ## Step 1: Open the settings panel
   ![Step 1](screenshot_step1.png)
   Click the gear icon in the top-right corner...

   ## Step 2: Configure the option
   ![Step 2](screenshot_step2.png)
   Select "Advanced" from the dropdown...
   ```
4. **Save the guide** to the user's preferred location
5. Optionally **annotate** key screenshots:
   ```bash
   bash scripts/capture.sh cleanshot annotate --filepath "$step1"
   ```

### "Debug what I'm seeing" - Visual Debugging

1. `bash scripts/capture.sh area` - capture the problem
2. Read and analyze the image
3. Identify errors, unexpected states, or UI issues
4. Provide diagnosis and fixes

## App-Specific and Window Modes

### Capture by App Name

Capture a specific app's frontmost window without user interaction. The script fuzzy-matches the name against visible windows (case-insensitive, partial match).

```bash
# Exact or fuzzy match
filepath=$(bash scripts/capture.sh app Safari)
filepath=$(bash scripts/capture.sh app "iTerm2" --no-shadow)
```

If the app is not found, the script lists available apps to stderr and exits with an error.

### List Visible Windows

Show all visible windows with their app name, title, and bounds:

```bash
bash scripts/capture.sh list-windows
```

Output format: `AppName|WindowTitle|X,Y,W,H` (one window per line). Useful for identifying exact app names before using `app` mode.

## CleanShot X Enhanced Features

These invoke CleanShot X directly via URL scheme. They open CleanShot's UI for user interaction.

> **Note:** `ocr` is an alias for `text` in cleanshot mode - both invoke CleanShot's text extraction.

### Annotation
```bash
# Open image in CleanShot annotator (arrows, boxes, text, blur, etc.)
bash scripts/capture.sh cleanshot annotate --filepath /path/to/screenshot.png
```

### Scrolling Capture
```bash
# Capture long content (web pages, logs, etc.)
bash scripts/capture.sh cleanshot scroll --start --autoscroll
```

### Pin Screenshot
```bash
# Pin image as floating overlay for reference
bash scripts/capture.sh cleanshot pin --filepath /path/to/screenshot.png
```

### Desktop Icons
```bash
# Hide desktop icons for clean captures
bash scripts/capture.sh cleanshot hide-icons

# Show them again
bash scripts/capture.sh cleanshot show-icons
```

### All-in-One Mode
```bash
# Launch CleanShot's unified tool picker
bash scripts/capture.sh cleanshot all-in-one
```

## Options Reference

| Option | Modes | Description |
|--------|-------|-------------|
| `--output PATH` | area/full/window/region | Save to specific path |
| `--delay N` | area/full/window | Wait N seconds before capture |
| `--no-shadow` | window | Remove window shadow |
| `--cursor` | all native | Include cursor in capture |
| `--display N` | all | Target display (1=main, 2=secondary) |
| `--action VALUE` | cleanshot | Post-capture action (copy/save/annotate/upload/pin) |
| `--filepath PATH` | cleanshot annotate/pin/text | Image to open |
| `--start` | cleanshot scroll | Auto-start scrolling capture |
| `--autoscroll` | cleanshot scroll | Enable auto-scroll |
| `--linebreaks true` | cleanshot text | Preserve line breaks in OCR |

## Tips

- **Clean captures**: Use `bash scripts/capture.sh cleanshot hide-icons` before capturing desktop
- **Consistent area**: Use `bash scripts/capture.sh cleanshot previous-area` to recapture same region
- **Delayed capture**: `bash scripts/capture.sh area --delay 3` to capture dropdown menus or tooltips
- **Guide images**: Save to a dedicated directory with `--output ./guide/step1.png`
- Screenshots save to `/tmp/claude-screenshots/` by default (cleaned on reboot)

## Error Handling

| Situation | What Happens |
|-----------|-------------|
| User cancels native capture (Escape) | Script exits with "ERROR: Capture cancelled or failed" to stderr, exit code 1. No file is created. |
| App not found (`app` mode) | Lists available apps to stderr and exits with code 1. Use `list-windows` to find the correct name. |
| CleanShot X not installed | Cleanshot commands exit with "ERROR: CleanShot X not found" and a link to cleanshot.com. Native modes (area/full/window/region/app) still work without CleanShot. |
| Invalid region coords | Exits with "ERROR: region coords must be X,Y,W,H" if format is wrong. |
| Invalid delay value | Exits with "ERROR: --delay must be a positive integer" if non-numeric. |

When a capture fails, check stderr for the specific error message before retrying or trying an alternative mode.
