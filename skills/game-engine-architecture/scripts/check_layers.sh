#!/usr/bin/env bash
# check_layers.sh: enforce module layering in a Swift game with grep, no build needed.
#
# Usage:
#   check_layers.sh [--rules FILE] DIR [DIR...]
#
#   DIR    a folder whose sub-folders are modules (SwiftPM `Sources/`, or an app folder). Module rules
#          apply to DIR/<Module>/**/*.swift; single-owner rules scan every DIR together.
#   FILE   rules, one per line (defaults below match the skill's templates/Package.swift):
#            <Module>: <Forbidden> ...      module may not `import` these (frameworks or other modules)
#            @pure: <Module> ...            module never reads a clock or unseeded randomness
#            @once: <Symbol> ...            at most ONE non-test file in all DIRs mentions each symbol (one owner per platform API)
#          `#` starts a comment.
#
# Output: one line per problem, `FAIL <file>:<line> [rule] message Fix: ...`, then `RESULT: PASS` or
# `RESULT: FAIL (<n> problems)`. Exit 0 on pass, 1 on problems, 2 on a usage error.
# Comment lines (starting with //) are ignored; the check is textual, so keep imports one per line.
set -euo pipefail

DEFAULT_RULES='
# Pure core: plain Swift (plus simd/CoreGraphics value types). Tested headless on any machine.
GameCore:    SpriteKit UIKit SwiftUI AppKit AVFoundation AVFAudio CoreHaptics CoreMotion GameController GameMotion GameRender GameWorld GameSamples
# Timelines, layout, small rules: pure as well.
GameMotion:  SpriteKit UIKit SwiftUI AppKit AVFoundation AVFAudio CoreHaptics CoreMotion GameController GameRender GameWorld GameSamples
# Render layer: shows what the core computes; no platform UI, sound or sensors.
GameRender:  UIKit SwiftUI AppKit AVFoundation AVFAudio CoreHaptics CoreMotion GameController GameWorld GameSamples
# The world scene: reaches out only through its delegate.
GameWorld:   UIKit SwiftUI AppKit AVFoundation AVFAudio CoreHaptics CoreMotion GameController GameSamples
# Imitated input: tests and review tools only.
GameSamples: SpriteKit UIKit SwiftUI AppKit AVFoundation GameRender GameWorld
@pure: GameCore GameMotion
@once: UITouch CMMotionManager AVAudioEngine CHHapticEngine FileManager.default
'

usage() { awk 'NR > 1 && /^#/ { sub(/^# ?/, ""); print; next } NR > 1 { exit }' "$0"; }

RULES=""
DIRS=()
while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --rules) [ $# -ge 2 ] || { echo "--rules needs a file" >&2; exit 2; }; RULES="$2"; shift 2 ;;
    -*) echo "unknown option $1" >&2; usage >&2; exit 2 ;;
    *) DIRS+=("$1"); shift ;;
  esac
done
[ ${#DIRS[@]} -gt 0 ] || { usage >&2; exit 2; }
for d in "${DIRS[@]}"; do [ -d "$d" ] || { echo "not a folder: $d" >&2; exit 2; }; done
if [ -n "$RULES" ]; then
  [ -f "$RULES" ] || { echo "no rules file: $RULES" >&2; exit 2; }
  RULE_TEXT="$(cat "$RULES")"
else
  RULE_TEXT="$DEFAULT_RULES"
fi

problems=0
fail() { echo "FAIL $1 [$2] $3 Fix: $4"; problems=$((problems + 1)); }

# Prints "file:line:text" for code lines (not // comments) in the given files matching an extended regex.
code_grep() {
  local pattern="$1"; shift
  [ $# -gt 0 ] || return 0
  awk -v pat="$pattern" '
    { line = $0; sub(/^[ \t]+/, "", line) }
    line ~ /^\/\// { next }
    { code = $0; i = index(code, "//"); if (i > 0) code = substr(code, 1, i - 1) }
    code ~ pat { printf "%s:%d:%s\n", FILENAME, FNR, $0 }
  ' "$@"
}

module_files() {  # all .swift files of module $1 across DIRs
  local m="$1" d
  for d in "${DIRS[@]}"; do
    [ -d "$d/$m" ] && find "$d/$m" -name '*.swift' -type f
  done
  return 0
}

all_files() {  # every .swift file except tests, which may poke the owner's API to test it
  local d
  for d in "${DIRS[@]}"; do find "$d" -name '*.swift' -type f ! -name '*Tests.swift' ! -path '*/Tests/*' ! -path '*/UITests/*'; done
}

# Patterns use [(] and [.] rather than backslashes: awk -v would eat the backslashes.
CLOCK='(Date[(][)]|Date[.]now|CACurrentMediaTime|ContinuousClock[.]now|SuspendingClock[.]now|DispatchTime[.]now|CFAbsoluteTimeGetCurrent|mach_absolute_time|systemUptime)'
# Unseeded randomness; a call that passes `using:` is seeded and allowed.
RANDOM_='([.]random[(]|SystemRandomNumberGenerator|arc4random|[.]shuffled[(][)]|[.]randomElement[(][)])'

checked_modules=0
while IFS= read -r raw; do
  line="${raw%%#*}"
  line="$(echo "$line" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  [ -n "$line" ] || continue
  key="${line%%:*}"; values="${line#*:}"
  case "$key" in
    @pure)
      for m in $values; do
        files=(); while IFS= read -r f; do files+=("$f"); done < <(module_files "$m")
        [ ${#files[@]} -gt 0 ] || continue
        while IFS= read -r hit; do
          [ -n "$hit" ] || continue
          fail "${hit%%:*}:$(echo "$hit" | cut -d: -f2)" "pure-clock" "module $m reads a clock" \
               "take the time (ms or seconds) as a parameter, or inject a clock closure from the scene"
        done < <(code_grep "$CLOCK" "${files[@]}")
        while IFS= read -r hit; do
          [ -n "$hit" ] || continue
          fail "${hit%%:*}:$(echo "$hit" | cut -d: -f2)" "pure-random" "module $m uses unseeded randomness" \
               "pass a SeededRandom inout and call .random(in:using:) or rng.next()"
        done < <(code_grep "$RANDOM_" "${files[@]}" | grep -v 'using:' || true)
      done ;;
    @once)
      for sym in $values; do
        pat="$(echo "$sym" | sed 's/\./[.]/g')"
        owners="$(code_grep "(^|[^A-Za-z0-9_])${pat}([^A-Za-z0-9_]|$)" $(all_files) | cut -d: -f1 | sort -u)"
        n="$(printf '%s' "$owners" | grep -c . || true)"
        if [ "$n" -gt 1 ]; then
          first="$(echo "$owners" | head -1)"
          fail "$first:1" "one-owner" "$sym appears in $n files: $(echo "$owners" | paste -sd " " -)" \
               "keep $sym in one owner file and pass plain values to everybody else"
        fi
      done ;;
    @*) echo "unknown rule $key" >&2; exit 2 ;;
    *)
      m="$key"
      files=(); while IFS= read -r f; do files+=("$f"); done < <(module_files "$m")
      if [ ${#files[@]} -eq 0 ]; then echo "SKIP $m: no such module folder in ${DIRS[*]}"; continue; fi
      checked_modules=$((checked_modules + 1))
      for forbidden in $values; do
        while IFS= read -r hit; do
          [ -n "$hit" ] || continue
          fail "${hit%%:*}:$(echo "$hit" | cut -d: -f2)" "layer" "$m imports $forbidden" \
               "move this code to a layer allowed to use $forbidden, or send a value up through the delegate"
        done < <(code_grep "^[[:space:]]*(@testable[[:space:]]+|@_exported[[:space:]]+|@preconcurrency[[:space:]]+)?import[[:space:]]+((class|struct|enum|protocol|func|var|let|typealias)[[:space:]]+)?${forbidden}([.[:space:]]|$)" "${files[@]}")
      done ;;
  esac
done <<< "$RULE_TEXT"

if [ "$checked_modules" -eq 0 ]; then
  echo "NOT APPLICABLE: no module named in the rules was found under ${DIRS[*]}"
  echo "RESULT: FAIL (1 problems)"
  exit 1
fi
if [ "$problems" -eq 0 ]; then echo "RESULT: PASS"; exit 0; fi
echo "RESULT: FAIL ($problems problems)"
exit 1
