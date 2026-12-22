#!/usr/bin/env bash
set -euo pipefail

# Pre-encodes a raw iPhone or Mac screen capture into a compact, App-Store-safe H.264 clip
# suitable for standard Git (< 20 MB) without Git LFS.
#
# Usage:
#   sh packages/cli/src/prep-recording.sh <preset: ios-preview|mac-preview|demo-wide|promo-vertical> <input> <output> [start_sec] [duration_sec]
#
# Example:
#   sh packages/cli/src/prep-recording.sh ios-preview raw.mov apps/byokchat/public/recordings/ios-preview.mp4 0 24

if [[ $# -lt 3 ]]; then
  echo "Usage: $0 <ios-preview|mac-preview|demo-wide|promo-vertical> <input> <output> [start_sec] [duration_sec]" >&2
  exit 1
fi

PRESET="$1"
INPUT="$2"
OUTPUT="$3"
START="${4:-0}"
DURATION="${5:-}"

case "$PRESET" in
  ios-preview)    WIDTH=886;  HEIGHT=1920 ;;
  mac-preview)    WIDTH=1920; HEIGHT=1080 ;;
  demo-wide)      WIDTH=1920; HEIGHT=1080 ;;
  promo-vertical) WIDTH=1080; HEIGHT=1920 ;;
  *)
    echo "Unknown preset: $PRESET (expected ios-preview, mac-preview, demo-wide, or promo-vertical)" >&2
    exit 1
    ;;
esac

mkdir -p "$(dirname "$OUTPUT")"

TRIM_ARGS=(-ss "$START")
if [[ -n "$DURATION" ]]; then
  TRIM_ARGS+=(-t "$DURATION")
fi

ffmpeg -y "${TRIM_ARGS[@]}" -i "$INPUT" \
  -vf "scale=${WIDTH}:${HEIGHT}:force_original_aspect_ratio=decrease,pad=${WIDTH}:${HEIGHT}:(ow-iw)/2:(oh-ih)/2:black,fps=30,format=yuv420p" \
  -c:v libx264 -profile:v high -level 4.0 -crf 18 -preset slow \
  -c:a aac -ar 48000 -ac 2 -b:a 192k \
  -movflags +faststart \
  "$OUTPUT"

BYTES=$(stat -f%z "$OUTPUT" 2>/dev/null || stat -c%s "$OUTPUT")
MB=$(awk "BEGIN { printf \"%.2f\", $BYTES / 1048576 }")
echo "Wrote $OUTPUT (${WIDTH}x${HEIGHT} @ 30fps, ${MB} MiB)"
