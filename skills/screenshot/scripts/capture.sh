#!/usr/bin/env bash
# capture.sh - Screenshot capture helper for Claude Code
# Uses macOS screencapture for reliable automated captures
# CleanShot X enhanced features invoked separately via URL scheme

set -euo pipefail

SCREENSHOT_DIR="/tmp/claude-screenshots"
TIMESTAMP=$(date +%Y%m%d_%H%M%S)

usage() {
    cat <<'USAGE'
Usage: capture.sh <mode> [options]

Modes:
  area              Interactive area selection
  full              Full screen capture
  window            Window capture (click to select)
  region X,Y,W,H   Capture specific rectangle
  app NAME          Capture specific app's window by name (no interaction)
  list-windows      List visible windows (app|title|x,y,w,h)
  cleanshot CMD     Invoke CleanShot X URL scheme command

Options:
  --output PATH     Save to specific path (default: /tmp/claude-screenshots/)
  --name NAME       Custom name for the screenshot file
  --delay N         Delay N seconds before capture
  --no-shadow       Remove window shadow (window mode)
  --cursor          Include cursor in capture
  --display N       Target display (1=main, 2=secondary)

CleanShot commands (via cleanshot mode):
  area, fullscreen, window, text, annotate, scroll,
  pin, all-in-one, previous-area, record, history

Examples:
  capture.sh area
  capture.sh full --delay 3
  capture.sh window --no-shadow
  capture.sh region 100,200,800,600
  capture.sh app Safari
  capture.sh app "iTerm2" --no-shadow
  capture.sh list-windows
  capture.sh cleanshot text
  capture.sh cleanshot annotate --filepath /path/to/img.png
  capture.sh cleanshot scroll --start --autoscroll
USAGE
    exit 1
}

ensure_dir() {
    mkdir -p "$SCREENSHOT_DIR"
}

# Check if CleanShot X is installed
has_cleanshot() {
    [ -d "/Applications/CleanShot X.app" ] || mdfind "kMDItemCFBundleIdentifier == 'pl.maketheweb.cleanshotx'" -count 2>/dev/null | grep -q '[1-9]'
}

# Native screencapture (reliable, returns path)
capture_native() {
    local mode="$1"
    shift
    local output=""
    local delay=""
    local custom_name=""
    local extra_flags=()

    # Fix: extract region coords BEFORE the option-parsing loop
    local coords=""
    if [[ "$mode" == "region" ]]; then
        coords="$1"; shift
    fi

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --output) output="$2"; shift 2 ;;
            --name) custom_name="$2"; shift 2 ;;
            --delay) delay="$2"; shift 2 ;;
            --no-shadow) extra_flags+=("-o"); shift ;;
            --cursor) extra_flags+=("-C"); shift ;;
            --display) extra_flags+=("-D" "$2"); shift 2 ;;
            --*) echo "WARNING: Unknown option '$1'" >&2; shift ;;
            *) break ;;
        esac
    done

    # Validate --delay is numeric
    if [[ -n "$delay" ]] && ! [[ "$delay" =~ ^[0-9]+$ ]]; then
        echo "ERROR: --delay must be a positive integer, got '$delay'" >&2
        exit 1
    fi

    # Validate region coords format (X,Y,W,H - 4 numbers)
    if [[ "$mode" == "region" ]]; then
        if ! [[ "$coords" =~ ^[0-9]+,[0-9]+,[0-9]+,[0-9]+$ ]]; then
            echo "ERROR: region coords must be X,Y,W,H (4 numbers), got '$coords'" >&2
            exit 1
        fi
    fi

    ensure_dir
    output="${output:-$SCREENSHOT_DIR/${custom_name:-screenshot_${TIMESTAMP}}.png}"

    if [[ -n "$delay" ]]; then
        extra_flags+=("-T" "$delay")
    fi

    case "$mode" in
        area)
            screencapture -i ${extra_flags[@]+"${extra_flags[@]}"} "$output" ;;
        full)
            screencapture ${extra_flags[@]+"${extra_flags[@]}"} "$output" ;;
        window)
            screencapture -w ${extra_flags[@]+"${extra_flags[@]}"} "$output" ;;
        region)
            IFS=',' read -r x y w h <<< "$coords"
            screencapture -R "${x},${y},${w},${h}" ${extra_flags[@]+"${extra_flags[@]}"} "$output" ;;
    esac

    if [[ -f "$output" ]]; then
        echo "$output"
    else
        echo "ERROR: Capture cancelled or failed" >&2
        exit 1
    fi
}

# List visible windows (app name, title, bounds)
list_windows() {
    osascript -e '
tell application "System Events"
    set procNames to name of every application process whose visible is true
    set windowList to ""
    repeat with pName in procNames
        try
            set appProc to application process pName
            repeat with win in (every window of appProc)
                set winName to name of win
                set {x, y} to position of win
                set {w, h} to size of win
                set windowList to windowList & (pName as text) & "|" & winName & "|" & x & "," & y & "," & w & "," & h & linefeed
            end repeat
        end try
    end repeat
    return windowList
end tell'
}

# Fuzzy match app name against visible windows
resolve_app_name() {
    local input="$1"
    local windows
    windows=$(list_windows 2>/dev/null) || true

    if [[ -z "$windows" ]]; then
        echo "$input"
        return
    fi

    # Extract unique app names from window list
    local apps
    apps=$(echo "$windows" | cut -d'|' -f1 | sort -u)

    # Exact match
    if echo "$apps" | grep -qx "$input"; then
        echo "$input"
        return
    fi

    # Case-insensitive match
    local ci_match
    ci_match=$(echo "$apps" | grep -ix "$input" | head -1)
    if [[ -n "$ci_match" ]]; then
        echo "$ci_match"
        return
    fi

    # Partial match (input is substring of app name)
    local partial_match
    partial_match=$(echo "$apps" | grep -i "$input" | head -1)
    if [[ -n "$partial_match" ]]; then
        echo "$partial_match"
        return
    fi

    # No match found - print available apps and signal failure
    echo "ERROR: No app matching '$input'. Available apps:" >&2
    echo "$apps" | sed 's/^/  /' >&2
    return 1
}

# Capture a specific app's frontmost window by name
capture_app() {
    local app_name="$1"
    shift
    local output=""
    local custom_name=""
    local extra_flags=()

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --output) output="$2"; shift 2 ;;
            --name) custom_name="$2"; shift 2 ;;
            --no-shadow) extra_flags+=("-o"); shift ;;
            --cursor) extra_flags+=("-C"); shift ;;
            --*) echo "WARNING: Unknown option '$1'" >&2; shift ;;
            *) break ;;
        esac
    done

    # Fuzzy-match the app name against visible windows
    local resolved_name
    resolved_name=$(resolve_app_name "$app_name") || exit 1
    app_name="$resolved_name"

    # Sanitize app name to prevent AppleScript injection
    app_name=$(echo "$app_name" | tr -cd 'a-zA-Z0-9 .-')

    # Get window bounds via AppleScript (with 10s timeout)
    local bounds
    bounds=$(osascript -e "
tell application \"System Events\"
    with timeout of 10 seconds
        try
            set appProc to application process \"${app_name}\"
            set win to first window of appProc
            set {x, y} to position of win
            set {w, h} to size of win
            return (x as text) & \",\" & (y as text) & \",\" & (w as text) & \",\" & (h as text)
        on error errMsg
            return \"ERROR: \" & errMsg
        end try
    end timeout
end tell" 2>&1)

    if [[ "$bounds" == ERROR:* ]]; then
        echo "ERROR: Could not find window for '$app_name'. Run 'capture.sh list-windows' to see available apps." >&2
        exit 1
    fi

    ensure_dir
    output="${output:-$SCREENSHOT_DIR/${custom_name:-${app_name// /_}_${TIMESTAMP}}.png}"

    IFS=',' read -r x y w h <<< "$bounds"
    screencapture -R "${x},${y},${w},${h}" ${extra_flags[@]+"${extra_flags[@]}"} "$output"

    if [[ -f "$output" ]]; then
        echo "$output"
    else
        echo "ERROR: Capture failed for '$app_name'" >&2
        exit 1
    fi
}

# CleanShot X URL scheme invocation
capture_cleanshot() {
    if ! has_cleanshot; then
        echo "ERROR: CleanShot X not found. Install from https://cleanshot.com" >&2
        exit 1
    fi

    local cmd="$1"
    shift
    local params=""
    local filepath=""

    # Parse CleanShot-specific flags
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --action) params="${params:+$params&}action=$2"; shift 2 ;;
            --filepath) filepath="$2"; params="${params:+$params&}filepath=$2"; shift 2 ;;
            --display) params="${params:+$params&}display=$2"; shift 2 ;;
            --linebreaks) params="${params:+$params&}linebreaks=$2"; shift 2 ;;
            --start) params="${params:+$params&}start=true"; shift ;;
            --autoscroll) params="${params:+$params&}autoscroll=true"; shift ;;
            --x) params="${params:+$params&}x=$2"; shift 2 ;;
            --y) params="${params:+$params&}y=$2"; shift 2 ;;
            --width) params="${params:+$params&}width=$2"; shift 2 ;;
            --height) params="${params:+$params&}height=$2"; shift 2 ;;
            *) shift ;;
        esac
    done

    # Map friendly names to URL scheme commands
    local url_cmd
    case "$cmd" in
        area) url_cmd="capture-area" ;;
        fullscreen|full) url_cmd="capture-fullscreen" ;;
        window) url_cmd="capture-window" ;;
        text|ocr) url_cmd="capture-text" ;;
        annotate) url_cmd="open-annotate" ;;
        scroll) url_cmd="scrolling-capture" ;;
        pin) url_cmd="pin" ;;
        all-in-one|aio) url_cmd="all-in-one" ;;
        previous-area|prev) url_cmd="capture-previous-area" ;;
        record) url_cmd="record-screen" ;;
        history) url_cmd="open-history" ;;
        hide-icons) url_cmd="hide-desktop-icons" ;;
        show-icons) url_cmd="show-desktop-icons" ;;
        toggle-icons) url_cmd="toggle-desktop-icons" ;;
        self-timer|timer) url_cmd="self-timer" ;;
        *) url_cmd="$cmd" ;;  # Pass through raw command names
    esac

    local url="cleanshot://${url_cmd}"
    [[ -n "$params" ]] && url="${url}?${params}"

    open "$url"
    echo "OK: Opened CleanShot X ($url_cmd)"
}

# Main
[[ $# -eq 0 ]] && usage

mode="$1"
shift

case "$mode" in
    area|full|window)
        capture_native "$mode" "$@" ;;
    region)
        [[ $# -eq 0 ]] && { echo "ERROR: region requires X,Y,W,H coordinates" >&2; exit 1; }
        capture_native "region" "$@" ;;
    app)
        [[ $# -eq 0 ]] && { echo "ERROR: app mode requires an application name" >&2; exit 1; }
        capture_app "$@" ;;
    list-windows|lw)
        list_windows ;;
    cleanshot|cs)
        [[ $# -eq 0 ]] && { echo "ERROR: cleanshot mode requires a command" >&2; exit 1; }
        capture_cleanshot "$@" ;;
    help|--help|-h)
        usage ;;
    *)
        echo "ERROR: Unknown mode '$mode'. Run 'capture.sh help' for usage." >&2
        exit 1 ;;
esac
