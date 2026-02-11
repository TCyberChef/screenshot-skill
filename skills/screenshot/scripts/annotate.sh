#!/usr/bin/env bash
# annotate.sh - Add annotations to screenshots programmatically
# Priority: ImageMagick (full features) > sips (border only, macOS built-in)

set -euo pipefail

# --- Tool detection ---
HAS_MAGICK=false
MAGICK_CMD=""
HAS_SIPS=false

detect_tools() {
    if command -v magick &>/dev/null; then
        HAS_MAGICK=true
        MAGICK_CMD="magick"
    elif command -v convert &>/dev/null && convert --version 2>/dev/null | grep -q ImageMagick; then
        HAS_MAGICK=true
        MAGICK_CMD="convert"
    fi
    if command -v sips &>/dev/null; then
        HAS_SIPS=true
    fi
}

require_magick() {
    if ! $HAS_MAGICK; then
        echo "ERROR: This annotation requires ImageMagick." >&2
        echo "Install with: brew install imagemagick" >&2
        exit 1
    fi
}

# --- Color helpers ---
color_to_hex() {
    case "${1,,}" in
        red)    echo "FF0000" ;;
        green)  echo "00FF00" ;;
        blue)   echo "0000FF" ;;
        yellow) echo "FFFF00" ;;
        white)  echo "FFFFFF" ;;
        black)  echo "000000" ;;
        orange) echo "FF8800" ;;
        cyan)   echo "00FFFF" ;;
        *)      echo "${1#\#}" ;;  # strip leading # if present, pass through
    esac
}

# --- Usage ---
usage() {
    cat <<'USAGE'
Usage: annotate.sh <input> <output> <command> [args...]

Commands:
  border [COLOR] [WIDTH]         Add colored border (default: red, 4px)
  arrow  X1,Y1,X2,Y2 [COLOR]    Draw arrow between two points
  box    X,Y,W,H [COLOR]         Draw rectangle highlight
  text   X,Y "message" [COLOR]   Add text label at position
  blur   X,Y,W,H                 Blur a region (for sensitive info)
  number X,Y N [COLOR]           Add numbered circle marker

Arguments:
  input   - Source image file
  output  - Destination file (can be same as input)
  COLOR   - Color name (red,green,blue,yellow,orange,cyan,white,black) or hex
  WIDTH   - Border width in pixels

Tools (in priority order):
  - ImageMagick (magick/convert): Full feature support
  - sips (macOS built-in): Border only

Examples:
  annotate.sh shot.png out.png border
  annotate.sh shot.png out.png border red 6
  annotate.sh shot.png out.png arrow 100,200,400,200 blue
  annotate.sh shot.png out.png box 50,50,200,100 yellow
  annotate.sh shot.png out.png text 10,30 "Error here" red
  annotate.sh shot.png out.png blur 100,100,200,50
  annotate.sh shot.png out.png number 150,150 1
  annotate.sh shot.png out.png number 300,150 2 blue
USAGE
    exit 0
}

# --- Annotation commands ---

do_border() {
    local input="$1" output="$2"
    local color="${3:-red}" width="${4:-4}"

    if $HAS_MAGICK; then
        $MAGICK_CMD "$input" -bordercolor "$color" -border "$width" "$output"
    elif $HAS_SIPS; then
        local pw ph new_w new_h hex_color
        pw=$(sips -g pixelWidth "$input" 2>/dev/null | awk '/pixelWidth/{print $2}')
        ph=$(sips -g pixelHeight "$input" 2>/dev/null | awk '/pixelHeight/{print $2}')
        new_w=$((pw + width * 2))
        new_h=$((ph + width * 2))
        hex_color=$(color_to_hex "$color")
        cp "$input" "$output"
        sips --padToHeightWidth "$new_h" "$new_w" --padColor "$hex_color" "$output" >/dev/null 2>&1
    else
        echo "ERROR: No image tool available for border." >&2
        exit 1
    fi
    echo "$output"
}

do_arrow() {
    local input="$1" output="$2"
    local coords="$3"
    local color="${4:-red}"
    local stroke_width=3

    require_magick

    IFS=',' read -r x1 y1 x2 y2 <<< "$coords"

    # Calculate arrowhead triangle points using awk
    local draw_cmd
    draw_cmd=$(awk -v x1="$x1" -v y1="$y1" -v x2="$x2" -v y2="$y2" 'BEGIN {
        PI = 3.14159265
        dx = x2 - x1; dy = y2 - y1
        angle = atan2(dy, dx)
        size = 14
        a_angle = angle + PI * 0.85
        b_angle = angle - PI * 0.85
        ax = x2 + size * cos(a_angle)
        ay = y2 + size * sin(a_angle)
        bx = x2 + size * cos(b_angle)
        by = y2 + size * sin(b_angle)
        printf "line %d,%d %d,%d\npolygon %d,%d %d,%d %d,%d", x1, y1, x2, y2, int(x2), int(y2), int(ax), int(ay), int(bx), int(by)
    }')

    local line_draw arrow_draw
    line_draw=$(echo "$draw_cmd" | head -1)
    arrow_draw=$(echo "$draw_cmd" | tail -1)

    $MAGICK_CMD "$input" \
        -stroke "$color" -strokewidth "$stroke_width" -fill none -draw "$line_draw" \
        -fill "$color" -stroke none -draw "$arrow_draw" \
        "$output"
    echo "$output"
}

do_box() {
    local input="$1" output="$2"
    local coords="$3"
    local color="${4:-red}"
    local stroke_width=3

    require_magick

    IFS=',' read -r x y w h <<< "$coords"
    local x2=$((x + w))
    local y2=$((y + h))

    $MAGICK_CMD "$input" \
        -stroke "$color" -strokewidth "$stroke_width" -fill none \
        -draw "rectangle $x,$y $x2,$y2" \
        "$output"
    echo "$output"
}

do_text() {
    local input="$1" output="$2"
    local x="$3" y="$4"
    local message="$5"
    local color="${6:-red}"
    local fontsize="${7:-20}"

    require_magick

    # Draw text with a slight shadow for readability
    $MAGICK_CMD "$input" \
        -fill black -stroke none -pointsize "$fontsize" \
        -annotate "+$((x+1))+$((y+1))" "$message" \
        -fill "$color" -stroke none -pointsize "$fontsize" \
        -annotate "+${x}+${y}" "$message" \
        "$output"
    echo "$output"
}

do_blur() {
    local input="$1" output="$2"
    local coords="$3"

    require_magick

    IFS=',' read -r x y w h <<< "$coords"

    $MAGICK_CMD "$input" \
        -region "${w}x${h}+${x}+${y}" \
        -blur 0x12 \
        +region \
        "$output"
    echo "$output"
}

do_number() {
    local input="$1" output="$2"
    local x="$3" y="$4"
    local num="$5"
    local color="${6:-red}"
    local radius=14
    local fontsize=16

    require_magick

    # Edge of circle (for ImageMagick circle primitive: center + edge point)
    local edge_x=$((x + radius))

    # Text positioning: approximate center alignment for single/double digits
    local char_count=${#num}
    local tx=$((x - fontsize * char_count / 4))
    local ty=$((y + fontsize / 3))

    $MAGICK_CMD "$input" \
        -fill "$color" -stroke white -strokewidth 2 \
        -draw "circle $x,$y $edge_x,$y" \
        -fill white -stroke none -pointsize "$fontsize" \
        -font Helvetica \
        -draw "text $tx,$ty '$num'" \
        "$output"
    echo "$output"
}

# --- Main ---
detect_tools

# Handle help flags
case "${1:---help}" in
    -h|--help|help) usage ;;
esac

# Validate args
if [[ $# -lt 3 ]]; then
    echo "ERROR: Not enough arguments. Run with --help for usage." >&2
    exit 1
fi

INPUT="$1"
OUTPUT="$2"
COMMAND="$3"
shift 3

if [[ ! -f "$INPUT" ]]; then
    echo "ERROR: Input file not found: $INPUT" >&2
    exit 1
fi

case "$COMMAND" in
    border)
        do_border "$INPUT" "$OUTPUT" "${1:-red}" "${2:-4}" ;;
    arrow)
        [[ $# -lt 1 ]] && { echo "ERROR: arrow requires X1,Y1,X2,Y2" >&2; exit 1; }
        do_arrow "$INPUT" "$OUTPUT" "$1" "${2:-red}" ;;
    box)
        [[ $# -lt 1 ]] && { echo "ERROR: box requires X,Y,W,H" >&2; exit 1; }
        do_box "$INPUT" "$OUTPUT" "$1" "${2:-red}" ;;
    text)
        [[ $# -lt 2 ]] && { echo "ERROR: text requires X,Y and message" >&2; exit 1; }
        # text X,Y "message" [color]
        IFS=',' read -r tx ty <<< "$1"
        do_text "$INPUT" "$OUTPUT" "$tx" "$ty" "$2" "${3:-red}" ;;
    blur)
        [[ $# -lt 1 ]] && { echo "ERROR: blur requires X,Y,W,H" >&2; exit 1; }
        do_blur "$INPUT" "$OUTPUT" "$1" ;;
    number)
        [[ $# -lt 2 ]] && { echo "ERROR: number requires X,Y and N" >&2; exit 1; }
        IFS=',' read -r nx ny <<< "$1"
        do_number "$INPUT" "$OUTPUT" "$nx" "$ny" "$2" "${3:-red}" ;;
    *)
        echo "ERROR: Unknown command '$COMMAND'. Run with --help for usage." >&2
        exit 1 ;;
esac
