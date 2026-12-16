#!/usr/bin/env bash
# Render frames of a scene to PNG with Godot's Movie Maker mode.
# Usage: tools/capture.sh [SCENE] [FRAMES] [OUT_DIR] [SCENE_ARG...]
# Arguments after OUT_DIR (use "" for the default OUT_DIR) are passed to the scene
# as user args (after `--`), e.g. start_tick=600 speed=5 for replay_capture.tscn.
# FRAMES is a positive integer (default 20). OUT_DIR may only hold earlier
# capture output (frameNNN.png, frame.wav, .gdignore); anything else makes it refuse.
# Env: GODOT=/path/to/godot overrides the Godot binary.
#      FREEZE_WARN_FRAMES (default 40): warn when that many consecutive frames are identical.
#      CAPTURE_NO_FREEZE_CHECK=1 turns that check off (use it for static scenes).
set -euo pipefail

usage() {
    echo "Usage: tools/capture.sh [SCENE] [FRAMES] [OUT_DIR] [SCENE_ARG...]" >&2
}

SCENE="${1:-res://presentation/capture/empty_capture.tscn}"
FRAMES="${2:-20}"
FPS=20 # matches the simulation tick
SCENE_ARGS=()
if [ "$#" -gt 3 ]; then
    SCENE_ARGS=("${@:4}")
fi
[ -n "${GODOT:-}" ] && GODOT_OVERRIDDEN=1
GODOT="${GODOT:-godot}"

case "$FRAMES" in
    ''|*[!0-9]*)
        echo "ERROR: FRAMES must be a positive integer, got '$FRAMES'" >&2
        usage
        exit 2
        ;;
esac
if [ "$((10#$FRAMES))" -lt 1 ]; then
    echo "ERROR: FRAMES must be a positive integer, got '$FRAMES'" >&2
    usage
    exit 2
fi
FRAMES=$((10#$FRAMES))

NAME="$(basename "$SCENE")"
NAME="${NAME%.*}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DIR="${3:-$ROOT/captures/$NAME}"
# Resolve to an absolute path relative to the caller's cwd (we cd to ROOT later).
OUT_PARENT="$(dirname "$OUT_DIR")"
mkdir -p "$OUT_PARENT"
OUT_DIR="$(cd "$OUT_PARENT" && pwd)/$(basename "$OUT_DIR")"

if ! command -v "$GODOT" >/dev/null 2>&1; then
    echo "ERROR: Godot binary '$GODOT' not found. Install Godot 4 or set GODOT=/path/to/godot." >&2
    exit 1
fi

# Refuse a folder holding anything other than earlier capture output.
if [ -d "$OUT_DIR" ]; then
    OTHER="$(find "$OUT_DIR" -mindepth 1 -maxdepth 1 ! -name 'frame[0-9]*.png' ! -name 'frame.wav' ! -name '.gdignore' | head -n 1)"
    if [ -n "$OTHER" ]; then
        echo "ERROR: $OUT_DIR contains files that are not capture output (e.g. $OTHER); use an empty or dedicated folder." >&2
        exit 2
    fi
fi

mkdir -p "$OUT_DIR"
find "$OUT_DIR" -mindepth 1 -maxdepth 1 \( -name 'frame[0-9]*.png' -o -name 'frame.wav' \) -delete

# Keep Godot from importing captured frames: never let it see them.
touch "$OUT_DIR/.gdignore"
mkdir -p "$ROOT/captures"
touch "$ROOT/captures/.gdignore"

cd "$ROOT"
LIMIT=$((FRAMES / FPS + 60))
# Movie Maker needs a real renderer, so no --headless; a window may open briefly.
# perl alarm gives a hard time limit without needing coreutils' timeout.
status=0
GODOT_ARGS=(--path "$ROOT" --write-movie "$OUT_DIR/frame.png" --fixed-fps "$FPS" --disable-vsync
    --quit-after "$FRAMES" "$SCENE" ${SCENE_ARGS[@]+-- "${SCENE_ARGS[@]}"})
# On macOS the default Godot is started with `open -g -j`, so its window does not take the focus
# or pop up over other work (frames are identical). `open` hides Godot's exit status; the frame
# count check below catches a failed run. CAPTURE_FOREGROUND=1, a GODOT override or no
# /Applications/Godot.app (GODOT_APP) use the plain launch.
GODOT_APP="${GODOT_APP:-/Applications/Godot.app}"
if [ "$(uname)" = Darwin ] && [ -d "$GODOT_APP" ] && [ -z "${CAPTURE_FOREGROUND:-}" ] && [ -z "${GODOT_OVERRIDDEN:-}" ]; then
    perl -e 'alarm shift; exec @ARGV' "$LIMIT" open -W -g -j -n -a "$GODOT_APP" \
        --stdout "$OUT_DIR/godot.log" --stderr "$OUT_DIR/godot.log" --args "${GODOT_ARGS[@]}" || status=$?
else
    perl -e 'alarm shift; exec @ARGV' "$LIMIT" "$GODOT" "${GODOT_ARGS[@]}" || status=$?
fi
if [ "$status" -eq 142 ] || [ "$status" -eq 14 ]; then
    echo "capture failed: Godot exceeded the ${LIMIT}s time limit and was killed" >&2
    exit 1
elif [ "$status" -ne 0 ]; then
    echo "capture failed: Godot exited with status $status" >&2
    exit 1
fi

COUNT="$(find "$OUT_DIR" -maxdepth 1 -name 'frame[0-9]*.png' | wc -l | tr -d ' ')"
MIN=$((FRAMES - 1))
if [ "$COUNT" -lt "$MIN" ]; then
    echo "capture failed: expected about $FRAMES frames in $OUT_DIR, found $COUNT" >&2
    exit 1
fi
echo "Wrote $COUNT frames to $OUT_DIR"

# Warn (never fail) when a long run of consecutive frames is identical: the scene froze or ended.
# Static scenes: set CAPTURE_NO_FREEZE_CHECK=1.
FREEZE_WARN_FRAMES="${FREEZE_WARN_FRAMES:-40}"
case "$FREEZE_WARN_FRAMES" in
    ''|*[!0-9]*|0|00*)
        echo "WARNING: FREEZE_WARN_FRAMES must be a positive integer, got '$FREEZE_WARN_FRAMES'; freeze check skipped." >&2
        CAPTURE_NO_FREEZE_CHECK=1
        ;;
esac
if [ "${CAPTURE_NO_FREEZE_CHECK:-0}" != "1" ] && [ "$FRAMES" -gt "$FREEZE_WARN_FRAMES" ]; then
    # cksum prints "crc size name"; the glob sorts in frame order. Never fails the script.
    FREEZE="$( (cd "$OUT_DIR" && cksum frame[0-9]*.png) 2>/dev/null \
        | awk -v warn="$FREEZE_WARN_FRAMES" '
            { key = $1 " " $2
              if (key == prev) { run++ } else { run = 1; start = $3 }
              if (run > best) { best = run; best_start = start }
              prev = key }
            END { if (best >= warn) print best, best_start }' || true)" || true
    if [ -n "$FREEZE" ]; then
        echo "WARNING: ${FREEZE%% *} consecutive identical frames starting at ${FREEZE#* } (the scene may have frozen or ended; static scene? set CAPTURE_NO_FREEZE_CHECK=1)." >&2
    fi
fi
