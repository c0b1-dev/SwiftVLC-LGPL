#!/usr/bin/env bash
#
# Checks patch 0009 in a built engine: "play" after a seek while paused brings the picture back.
# Builds scripts/check-paused-seek.m against the Mac Catalyst slice and runs it four times at
# once on a film it makes with ffmpeg: 80 s of a moving test picture, 1920x1080, 25 pictures a
# second, no sound. Fails if any run's picture stands after "play". Measured 2026-12-20: the
# engine without the patch froze in 19 of 20 runs (5 rounds failed), with it in none of 12. A
# 320x180 film froze only about half the runs, too seldom for a check: the larger pictures keep
# VideoToolbox busy longer, and more of them wait in the paused output.
#
# And patch 0019, with the same program: an HEVC transport stream and an interlaced H.264 file whose
# pictures say "a field" (pic_struct 1) where the rest of the stream says otherwise. The engine
# without the patch ends its process on the first and stands still after 12 pictures of the second.
#
#   ./scripts/check-paused-seek.sh [path/to/libvlc.a]     default: Vendor's Mac Catalyst slice
#
# Mac only, and on purpose not a simulator test: the freeze needs the real VideoToolbox. On the
# iOS Simulator the decoder works only a picture or two ahead while paused, so the engine without
# the patch plays on there too (measured 2026-12-20); on this Mac it froze in every run.
# Needs ffmpeg (brew install ffmpeg). Opens no window and makes no sound.

set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
lib=${1:-$repo_root/Vendor/libvlc.xcframework/ios-arm64_x86_64-maccatalyst/libvlc.a}
headers="$(dirname "$lib")/Headers"
[ -f "$lib" ] || { echo "error: $lib not found — build or fetch the engine first" >&2; exit 1; }
[ -d "$headers/vlc" ] || { echo "error: no libVLC headers next to $lib" >&2; exit 1; }
command -v ffmpeg >/dev/null || { echo "error: ffmpeg not found (brew install ffmpeg)" >&2; exit 1; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

ffmpeg -v error -f lavfi -i testsrc2=s=1920x1080:r=25 -t 80 -c:v libx264 -g 50 -crf 38 -preset veryfast \
  -pix_fmt yuv420p -an -movflags +faststart "$work/film.mp4"
ffmpeg -v error -f lavfi -i testsrc2=s=640x360:r=25 -t 80 -c:v libx265 -preset ultrafast \
  -x265-params log-level=error:keyint=50:pic-struct=0 -pix_fmt yuv420p -an "$work/hevc.ts"
ffmpeg -v error -f lavfi -i testsrc2=s=640x576:r=50,interlace -t 80 -c:v libx264 -g 50 -crf 38 -preset veryfast \
  -flags +ildct+ilme -x264-params tff=1:pic-struct=1 -pix_fmt yuv420p -an "$work/h264.ts"
python3 - "$work" <<'PY'
import re, sys
# The picture timing message each encoder writes before every picture; its next four bits are pic_struct.
for name, message in (("hevc", rb"\x00\x00\x01\x4e\x01\x01\x01"), ("h264", rb"\x00\x00\x01\x06\x01\x01")):
    path = f"{sys.argv[1]}/{name}.ts"
    stream = bytearray(open(path, "rb").read())
    places = [match.end() for match in re.finditer(message, bytes(stream))]
    if len(places) < 1000: sys.exit(f"error: only {len(places)} pictures of {name}.ts could be marked")
    for place in places: stream[place] = 0x10 | (stream[place] & 0x0F)
    open(path, "wb").write(stream)
PY
ffmpeg -v error -i "$work/h264.ts" -c copy "$work/h264.mp4"

sdk=$(xcrun --sdk macosx --show-sdk-path)
frameworks=(AudioToolbox AVFoundation AVKit CoreAudio CoreFoundation CoreGraphics CoreImage CoreMedia
  CoreServices CoreText CoreVideo Foundation IOKit IOSurface Metal OpenGL QuartzCore Security
  SystemConfiguration UIKit VideoToolbox)
links=()
for framework in "${frameworks[@]}"; do links+=(-framework "$framework"); done
xcrun clang -O1 -fobjc-arc -target arm64-apple-ios18.0-macabi -isysroot "$sdk" \
  -iframework "$sdk/System/iOSSupport/System/Library/Frameworks" -L"$sdk/System/iOSSupport/usr/lib" \
  -I"$headers" "$repo_root/scripts/check-paused-seek.m" "$lib" \
  "${links[@]}" -lbz2 -lc++ -liconv -lresolv -lsqlite3 -lxml2 -lz \
  -o "$work/check-paused-seek" 2>&1 | grep -v "^ld: warning" || true
[ -x "$work/check-paused-seek" ] || { echo "error: the check program did not build" >&2; exit 1; }

pids=()
for run in 1 2 3 4; do
  "$work/check-paused-seek" "$work/film.mp4" > "$work/run-$run.txt" 2>/dev/null &
  pids+=($!)
done
for film in hevc.ts h264.mp4; do
  "$work/check-paused-seek" "$work/$film" > "$work/run-$film.txt" 2>/dev/null &
  pids+=($!)
done
failed=0
for run in 1 2 3 4; do
  status=0
  wait "${pids[$((run - 1))]}" || status=$?
  echo "run $run: $(cat "$work/run-$run.txt")"
  [ "$status" -eq 0 ] || failed=$((failed + 1))
done

if [ "$failed" -ne 0 ]; then
  echo "FAIL: $failed of 4 runs — after a seek while paused, play left the picture standing (patch 0009 missing?)" >&2
  exit 1
fi
echo "paused-seek check passed: the picture runs after play in 4 of 4 runs"

run=4
for film in hevc.ts h264.mp4; do
  run=$((run + 1)); status=0
  wait "${pids[$((run - 1))]}" || status=$?
  echo "$film that says fields: $(cat "$work/run-$film.txt")"
  [ "$status" -eq 0 ] || { echo "FAIL: exit $status — a stream that contradicts itself (patch 0019 missing?)" >&2; failed=1; }
done
[ "$failed" -eq 0 ] || exit 1
echo "odd-pictures check passed: both play"
