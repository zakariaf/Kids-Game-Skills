#!/usr/bin/env bash
# Validates the repository before a commit or pull request.
#
# Usage: scripts/validate.sh [repo-root]
#
# Checks:
#   1. every skills/<name>/SKILL.md starts with frontmatter holding `name` and `description`,
#      and `name` equals the folder name (lowercase letters, digits, hyphens, at most 64 chars)
#   2. every relative Markdown link and image path (outside code fences) resolves
#   3. skills.json and .claude-plugin/marketplace.json list exactly the skill folders
#   4. size limits: images (jpg/jpeg/png) at most 1 MB each, any other file at most 256 KB
#   5. every shell script parses (bash -n)
# Prints one line per problem and ends with RESULT: PASS or RESULT: FAIL (<n> problems).
set -euo pipefail

ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$ROOT"

IMAGE_MAX=$((1024 * 1024))
FILE_MAX=$((256 * 1024))
problems=0

fail() {
  echo "FAIL $*"
  problems=$((problems + 1))
}

# 1. Frontmatter -------------------------------------------------------------
folders=()
for dir in skills/*/; do
  name="$(basename "$dir")"
  folders+=("$name")
  file="${dir}SKILL.md"
  if [[ ! -f "$file" ]]; then
    fail "$dir [frontmatter] missing SKILL.md"
    continue
  fi
  if [[ "$(head -n 1 "$file")" != "---" ]]; then
    fail "$file:1 [frontmatter] first line must be ---"
    continue
  fi
  front="$(awk 'NR == 1 { next } /^---$/ { exit } { print }' "$file")"
  fm_name="$(printf '%s\n' "$front" | sed -n 's/^name:[[:space:]]*//p' | tr -d '"' | head -n 1)"
  fm_desc="$(printf '%s\n' "$front" | sed -n 's/^description:[[:space:]]*//p' | head -n 1)"
  [[ -n "$fm_name" ]] || fail "$file [frontmatter] missing name"
  [[ -n "$fm_desc" && "$fm_desc" != '""' ]] || fail "$file [frontmatter] missing description"
  if [[ -n "$fm_name" && "$fm_name" != "$name" ]]; then
    fail "$file [frontmatter] name '$fm_name' does not match folder '$name'"
  fi
  if [[ ! "$name" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ || ${#name} -gt 64 ]]; then
    fail "$dir [frontmatter] folder name must be kebab-case, at most 64 chars"
  fi
done

# 2. Links and images ---------------------------------------------------------
while IFS= read -r -d '' md; do
  mddir="$(dirname "$md")"
  skilldir=""
  if [[ "$md" == ./skills/*/* ]]; then
    skilldir="$(echo "$md" | cut -d/ -f1-3)"
  fi
  # Drop fenced code blocks and inline code, then pull out link and image targets.
  targets="$(awk '/^[[:space:]]*```/ { fence = !fence; next } !fence { print }' "$md" \
    | sed 's/`[^`]*`//g' \
    | grep -oE '\]\([^)]+\)|src="[^"]+"' || true)"
  [[ -n "$targets" ]] || continue
  while IFS= read -r raw; do
    t="$raw"
    t="${t#](}"; t="${t%)}"
    t="${t#src=\"}"; t="${t%\"}"
    t="${t#<}"; t="${t%>}"
    t="${t%% *}"          # drop a link title
    t="${t%%#*}"          # drop an anchor
    [[ -z "$t" ]] && continue
    case "$t" in
      http://*|https://*|mailto:*) continue ;;
    esac
    if [[ "$t" == *'${CLAUDE_SKILL_DIR}'* ]]; then
      [[ -n "$skilldir" ]] || { fail "$md [link] \${CLAUDE_SKILL_DIR} used outside a skill: $t"; continue; }
      t="${t//\$\{CLAUDE_SKILL_DIR\}/$skilldir}"
      path="$t"
    elif [[ "$t" == /* ]]; then
      fail "$md [link] absolute path: $t"
      continue
    else
      path="$mddir/$t"
    fi
    [[ -e "$path" ]] || fail "$md [link] does not resolve: $t"
  done <<< "$targets"
done < <(find . -name '*.md' -not -path './.git/*' -not -path '*/node_modules/*' -print0)

# 3. Catalogue and manifests -------------------------------------------------------
check_list() { # <file> <label> <list of names, one per line>
  local file="$1" label="$2" listed="$3"
  local want got
  want="$(printf '%s\n' "${folders[@]}" | sort)"
  got="$(printf '%s\n' "$listed" | sed '/^$/d' | sort)"
  if [[ "$want" != "$got" ]]; then
    fail "$file [$label] skill list differs from skills/ folders"
    diff <(echo "$want") <(echo "$got") | sed 's/^/     /' || true
  fi
}
if [[ -f skills.json ]]; then
  check_list skills.json catalogue "$(grep -oE '"path": *"skills/[^"]+"' skills.json | sed -E 's/.*skills\/([^"]+)"/\1/')"
  count="$(grep -oE '"count": *[0-9]+' skills.json | grep -oE '[0-9]+$' || true)"
  [[ "$count" == "${#folders[@]}" ]] || fail "skills.json [catalogue] count $count, folders ${#folders[@]}"
else
  fail "skills.json [catalogue] missing"
fi
if [[ -f .claude-plugin/marketplace.json ]]; then
  check_list .claude-plugin/marketplace.json marketplace "$(grep -oE '"\./skills/[^"]+"' .claude-plugin/marketplace.json | sed -E 's/"\.\/skills\/([^"]+)"/\1/')"
else
  fail ".claude-plugin/marketplace.json [marketplace] missing"
fi
for json in skills.json .claude-plugin/*.json .codex-plugin/*.json; do
  [[ -f "$json" ]] || continue
  if command -v python3 >/dev/null 2>&1; then
    python3 -I -c 'import json, sys; json.load(open(sys.argv[1]))' "$json" 2>/dev/null \
      || fail "$json [json] does not parse"
  fi
done

# 4. Sizes ---------------------------------------------------------------------
while IFS= read -r -d '' f; do
  size="$(wc -c < "$f" | tr -d ' ')"
  case "$f" in
    *.jpg|*.jpeg|*.png|*.JPG|*.JPEG|*.PNG)
      (( size <= IMAGE_MAX )) || fail "$f [size] image is $size bytes, limit $IMAGE_MAX" ;;
    *)
      (( size <= FILE_MAX )) || fail "$f [size] file is $size bytes, limit $FILE_MAX" ;;
  esac
done < <(find . -type f -not -path './.git/*' -print0)

# 5. Shell scripts parse ------------------------------------------------------------
while IFS= read -r -d '' sh; do
  bash -n "$sh" 2>/dev/null || fail "$sh [script] bash -n failed"
done < <(find . -name '*.sh' -not -path './.git/*' -print0)

echo "Checked ${#folders[@]} skills."
if (( problems == 0 )); then
  echo "RESULT: PASS"
else
  echo "RESULT: FAIL ($problems problems)"
  exit 1
fi
