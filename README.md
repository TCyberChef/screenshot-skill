# Screenshot Skill for Claude Code

Give Claude Code eyes on macOS - capture, analyze, annotate, and create visual guides.

## Features

- **Smart capture** - by app name, area selection, full screen, or specific region
- **Fuzzy app matching** - `capture.sh app chrome` finds "Google Chrome"
- **Screen analysis** - Claude reads and understands captured images
- **Annotations** - borders, arrows, boxes, text labels, blur, numbered markers
- **CleanShot X integration** - OCR, scrolling capture, pinning, annotation editor
- **Privacy-first** - defaults to terminal-only capture, always asks before capturing

## Install

```bash
npx skills add TCyberChef/screenshot-skill
```

Or manually:
```bash
git clone https://github.com/TCyberChef/screenshot-skill.git
# Copy skills/screenshot/ to ~/.claude/skills/screenshot/
```

## Requirements

- macOS (screencapture is built-in)
- Screen Recording permission for your terminal app
- CleanShot X (optional, for OCR/annotation editor/scrolling capture)
- ImageMagick (optional, for advanced annotations: `brew install imagemagick`)

## Scripts

| Script | Purpose |
|--------|---------|
| `capture.sh` | Screen capture with smart window targeting |
| `annotate.sh` | Programmatic image annotations |

## Capture Modes

```bash
capture.sh area              # Interactive selection
capture.sh full              # Full screen
capture.sh window            # Click to select window
capture.sh app Safari        # Capture specific app (fuzzy match)
capture.sh region 100,200,800,600  # Specific rectangle
capture.sh list-windows      # Show all visible windows
capture.sh cleanshot text    # CleanShot OCR
```

## Annotation Commands

```bash
annotate.sh input.png output.png border red 4
annotate.sh input.png output.png arrow 100,200,400,200 blue
annotate.sh input.png output.png box 50,50,200,100 yellow
annotate.sh input.png output.png text 10,30 "Error here" red
annotate.sh input.png output.png blur 100,100,200,50
annotate.sh input.png output.png number 150,150 1
```

## License

MIT
