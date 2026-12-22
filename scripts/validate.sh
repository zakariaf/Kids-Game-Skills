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
#   6. privacy: no email address, no home-folder or temp-folder path in any tracked text file, and no
#      word from the banned-words file (one word per line; default ~/.kids-game-skills/banned-words.txt,
#      or the file named by KGS_BANNED_WORDS_FILE; the list itself is never committed)
#   7. skills: every SKILL.md has the same frontmatter keys, a description of at most 300 characters
#      that equals its skills.json description, and at most 300 lines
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

# 6. Privacy ---------------------------------------------------------------------
# Patterns are split so this file does not match itself.
home_pat='/'"Users"'/'
tmp_pat='/private'"/tmp"
email_pat='[A-Za-z0-9._%+-]+''@''[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  tracked() { git ls-files -z; }
else
  tracked() { find . -type f -not -path './.git/*' -print0; }
fi
while IFS= read -r -d '' f; do
  [[ -f "$f" ]] || continue
  grep -Iq . "$f" 2>/dev/null || continue          # skip binary and empty files
  while IFS= read -r hit; do fail "$f:${hit%%:*} [privacy] email address"; done \
    < <(grep -nEo "$email_pat" "$f" || true)
  while IFS= read -r hit; do fail "$f:${hit%%:*} [privacy] home-folder path"; done \
    < <(grep -nF "$home_pat" "$f" || true)
  while IFS= read -r hit; do fail "$f:${hit%%:*} [privacy] temp-folder path"; done \
    < <(grep -nF "$tmp_pat" "$f" || true)
done < <(tracked)
banned_file="${KGS_BANNED_WORDS_FILE:-$HOME/.kids-game-skills/banned-words.txt}"
if [[ -f "$banned_file" ]]; then
  while IFS= read -r word; do
    [[ -z "$word" || "$word" == \#* ]] && continue
    while IFS= read -r -d '' f; do
      [[ -f "$f" ]] || continue
      grep -Iqi -F -- "$word" "$f" 2>/dev/null && fail "$f [privacy] contains a banned word (see $banned_file)"
    done < <(tracked)
  done < "$banned_file"
else
  banned_skipped="$banned_file"
fi

# 7. Skill shape ------------------------------------------------------------------
if command -v python3 >/dev/null 2>&1; then
  while IFS= read -r line; do fail "$line"; done < <(python3 -I - <<'PY'
import glob, json, re
cat = {}
try:
    for s in json.load(open("skills.json")).get("skills", []):
        cat[s["path"].split("/")[-1]] = s.get("description", "")
except Exception as e:
    print(f"skills.json [catalogue] cannot read descriptions: {e}")
keysets = {}
for path in sorted(glob.glob("skills/*/SKILL.md")):
    name = path.split("/")[1]
    text = open(path, encoding="utf-8").read()
    lines = text.splitlines()
    if len(lines) > 300:
        print(f"{path} [length] {len(lines)} lines, limit 300")
    m = re.match(r"---\n(.*?)\n---\n", text, re.S)
    if not m:
        continue
    front = m.group(1)
    keysets[path] = tuple(sorted(re.findall(r"(?m)^([A-Za-z_-]+):", front)))
    d = re.search(r'(?m)^description:\s*"(.*)"\s*$', front)
    desc = d.group(1) if d else ""
    if len(desc) > 300:
        print(f"{path} [description] {len(desc)} characters, limit 300")
    if name in cat and cat[name] != desc:
        print(f"{path} [description] differs from skills.json")
if keysets:
    common = max(set(keysets.values()), key=list(keysets.values()).count)
    for path, keys in keysets.items():
        if keys != common:
            print(f"{path} [frontmatter] keys {list(keys)} differ from the usual {list(common)}")
PY
)
fi

echo "Checked ${#folders[@]} skills."
if [[ -n "${banned_skipped:-}" ]]; then
  echo "SKIP [privacy] banned-word check not run: no file at $banned_skipped (create it, one word per line, before each push)"
fi
if (( problems == 0 )); then
  echo "RESULT: PASS"
else
  echo "RESULT: FAIL ($problems problems)"
  exit 1
fi
