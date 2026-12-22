#!/usr/bin/env bash
# film_strip.sh - pull frames out of a film at chosen times and lay them out as one labelled strip.
#
# Usage:
#   film_strip.sh <film.mp4> <out.png> --at 0.5,0.74,1.01        frames at these times (seconds)
#   film_strip.sh <film.mp4> <out.png> --count 12                 12 frames evenly over the whole film
#   film_strip.sh <film.mp4> <out.png> --from 2.0 --to 2.6 --every 0.0333   consecutive frames in a window
#   options: --columns N (default 4), --tile W (default 600), --keep DIR (also keep the single PNGs there)
#
# Motion is judged from consecutive frames, not from one viewing of a film. Use --every 0.0333 (30 fps)
# or 0.0167 (60 fps films) around anything that might snap. Read the film's events.txt alongside.
# Needs ffmpeg and ffprobe. Labels need `swift` (uses contact_sheet.swift next to this script);
# without it the strip is made by ffmpeg's tile filter, unlabelled, and the times are printed instead.
# Prints `RESULT: PASS (<n> frames)` or `RESULT: FAIL (<n> problems)`. Exit 0 pass, 1 failure, 2 usage.
set -euo pipefail

usage() {
  echo "film_strip: $1"
  echo "usage: film_strip.sh <film.mp4> <out.png> (--at t1,t2,... | --count N | --from A --to B --every S) [--columns N] [--tile W] [--keep DIR]"
  echo "RESULT: FAIL (1 problems)"
  exit 2
}

[ $# -ge 2 ] || usage "needs a film and an output file"
case "$1" in -h|--help) usage "help" ;; esac
film="$1"; out="$2"; shift 2
at=""; count=""; from=""; to=""; every=""; columns=4; tile=600; keep=""
while [ $# -gt 0 ]; do
  [ $# -ge 2 ] || usage "$1 needs a value"
  case "$1" in
    --at) at="$2" ;;
    --count) count="$2" ;;
    --from) from="$2" ;;
    --to) to="$2" ;;
    --every) every="$2" ;;
    --columns) columns="$2" ;;
    --tile) tile="$2" ;;
    --keep) keep="$2" ;;
    *) usage "unknown option $1" ;;
  esac
  shift 2
done

command -v ffmpeg >/dev/null || { echo "FAIL ffmpeg [missing] Fix: install ffmpeg"; echo "RESULT: FAIL (1 problems)"; exit 1; }
command -v ffprobe >/dev/null || { echo "FAIL ffprobe [missing] Fix: install ffmpeg"; echo "RESULT: FAIL (1 problems)"; exit 1; }
[ -f "$film" ] || { echo "FAIL $film [read] no such film"; echo "RESULT: FAIL (1 problems)"; exit 1; }

duration=$(ffprobe -v error -show_entries format=duration -of default=nw=1:nk=1 "$film")
[ -n "$duration" ] || { echo "FAIL $film [probe] no duration"; echo "RESULT: FAIL (1 problems)"; exit 1; }

# The list of times, one per line.
if [ -n "$at" ]; then
  times=$(echo "$at" | tr ',' '\n')
elif [ -n "$count" ]; then
  times=$(awk -v d="$duration" -v n="$count" 'BEGIN { if (n < 1) exit 1; for (i = 0; i < n; i++) printf "%.3f\n", (n == 1 ? 0 : i * (d - 0.05) / (n - 1)) }') || usage "--count needs a positive number"
elif [ -n "$from" ] && [ -n "$to" ] && [ -n "$every" ]; then
  times=$(awk -v a="$from" -v b="$to" -v s="$every" 'BEGIN { if (s <= 0) exit 1; n = 0; for (t = a; t <= b + 1e-9 && n < 400; t += s) { printf "%.4f\n", t; n++ } }') || usage "--every must be above 0"
else
  usage "give --at, --count, or --from/--to/--every"
fi

work=$(mktemp -d -t film_strip.XXXXXX)
trap 'rm -rf "$work"' EXIT

problems=0; n=0; sheet_args=()
while IFS= read -r t; do
  [ -n "$t" ] || continue
  if awk -v t="$t" -v d="$duration" 'BEGIN { exit !(t > d) }'; then
    echo "FAIL $film [time] $t s is past the end ($duration s)"; problems=$((problems + 1)); continue
  fi
  f=$(printf '%s/f_%04d.png' "$work" "$n")
  if ffmpeg -v error -y -ss "$t" -i "$film" -frames:v 1 "$f" && [ -s "$f" ]; then
    sheet_args+=("$f=$(printf '%.3f s' "$t")")
    n=$((n + 1))
  else
    echo "FAIL $film [extract] no frame at $t s"; problems=$((problems + 1))
  fi
done <<< "$times"

[ "$n" -gt 0 ] || { echo "RESULT: FAIL ($((problems + 1)) problems)"; exit 1; }

if [ -n "$keep" ]; then mkdir -p "$keep"; cp "$work"/f_*.png "$keep"/; fi

here="$(cd "$(dirname "$0")" && pwd)"
if command -v swift >/dev/null && [ -f "$here/contact_sheet.swift" ]; then
  name=$(basename "$film")
  swift "$here/contact_sheet.swift" "$out" --columns "$columns" --tile "$tile" --title "$name" "${sheet_args[@]}" | grep -v '^RESULT' || problems=$((problems + 1))
  [ -s "$out" ] || problems=$((problems + 1))
else
  rows=$(( (n + columns - 1) / columns ))
  ffmpeg -v error -y -framerate 1 -i "$work/f_%04d.png" -vf "scale=${tile}:-2,tile=${columns}x${rows}:padding=10:margin=10:color=0x221F26" -frames:v 1 "$out" \
    || problems=$((problems + 1))
  echo "unlabelled strip (no swift); frame times in reading order:"
  printf '  %s\n' "${sheet_args[@]#*=}"
fi

echo "wrote $out from $n frames of $film ($duration s)"
if [ "$problems" -eq 0 ]; then echo "RESULT: PASS ($n frames)"; exit 0; fi
echo "RESULT: FAIL ($problems problems)"; exit 1
