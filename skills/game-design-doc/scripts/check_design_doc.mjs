#!/usr/bin/env node
// check_design_doc.mjs - checks a game's DESIGN.md against the game-design-doc anatomy.
// Zero dependencies, Node 18+.
// Usage: node check_design_doc.mjs <path/to/DESIGN.md> [--draft]
//   --draft  unfilled <placeholders> are reported as WARN instead of FAIL.
// Exit: 0 pass, 1 problems found, 2 usage error.

import { readFileSync, existsSync } from "node:fs";
import { basename } from "node:path";

const args = process.argv.slice(2);
if (args.includes("--help") || args.includes("-h")) {
  console.log(`Usage: node check_design_doc.mjs <DESIGN.md> [--draft]

Checks:
  status     an "Honest status" line near the top
  sections   header, Part A (A0-A7 by name), seams, open points, Part B (B0-B5 by name), Part C
  decision   A0 has a score table of at least three looks and a graft table
  places     the places section states ambient motion with numbers
  contract   a per-file table with Responsibility, Public surface and May call (or Calls)
  owners     every file and folder in the B1 tree is named in the streams section
  gates      the streams section describes a hero gate and an unseen-moments gate
  checks     Part C items are numbered 1..n without gaps; each names a test, a shot or a number
  seams      every out-of-scope seam row carries the neutral line
  scope      no business rule written as a design rule outside Owner decisions
  placeholder unfilled <placeholders> outside code (WARN with --draft)

Last line: RESULT: PASS or RESULT: FAIL (<n> problems). Exit 0, 1, or 2 on usage error.`);
  process.exit(0);
}
const draft = args.includes("--draft");
const target = args.find((a) => !a.startsWith("--"));
if (!target) {
  console.error("usage: node check_design_doc.mjs <DESIGN.md> [--draft]");
  process.exit(2);
}
if (!existsSync(target)) {
  console.error(`not found: ${target}`);
  process.exit(2);
}

const file = basename(target);
const lines = readFileSync(target, "utf8").split(/\r?\n/);
let problems = 0;
const fail = (line, rule, msg, fix) => {
  problems++;
  console.log(`FAIL ${file}:${line} [${rule}] ${msg} Fix: ${fix}`);
};
const isPlaceholder = (s) => /[<>*]/.test(s);
const warn = (line, rule, msg) => console.log(`WARN ${file}:${line} [${rule}] ${msg}`);

// ---- structure: headings and code fences ------------------------------------
const inCode = new Array(lines.length).fill(false);
{
  let open = false;
  lines.forEach((l, i) => {
    if (/^\s*(```|~~~)/.test(l)) { inCode[i] = true; open = !open; return; }
    inCode[i] = open;
  });
}
const headings = [];
lines.forEach((l, i) => {
  if (inCode[i]) return;
  const m = /^(#{1,6})\s+(.*)$/.exec(l);
  if (m) headings.push({ i, level: m[1].length, text: m[2].trim() });
});
const findHeading = (re, from = 0, to = lines.length) =>
  headings.find((h) => h.i >= from && h.i < to && re.test(h.text));
// section body: from heading to the next heading of the same or higher level
const sectionEnd = (h) => {
  const next = headings.find((x) => x.i > h.i && x.level <= h.level);
  return next ? next.i : lines.length;
};
const slice = (a, b) => lines.slice(a, b).join("\n");

const partB = findHeading(/^part\s*b\b/i);
const partC = findHeading(/^part\s*c\b/i);
const aEnd = partB ? partB.i : partC ? partC.i : lines.length;
const bStart = partB ? partB.i : -1;
const bEnd = partC ? partC.i : lines.length;

// ---- status ----------------------------------------------------------------
{
  const idx = lines.findIndex((l) => /honest status/i.test(l));
  if (idx < 0) fail(1, "status", "no 'Honest status' found.", "add a line near the top saying what has run, where, and what is only a budget.");
  else if (idx > 80) fail(idx + 1, "status", "'Honest status' is buried below line 80.", "move it into the header so every reader sees it.");
}

// ---- required sections ------------------------------------------------------
const required = [
  ["header", /owner decisions/i, 0, aEnd, "Owner decisions"],
  ["header", /games made/i, 0, aEnd, "Games made"],
  ["header", /styles avoided/i, 0, aEnd, "Styles avoided"],
  ["A0", /\bdecision\b/i, 0, aEnd, "A0 Decision"],
  ["A1", /first.*minutes/i, 0, aEnd, "A1 First minutes"],
  ["A2", /child rules/i, 0, aEnd, "A2 Child rules as constants"],
  ["A3", /art bible/i, 0, aEnd, "A3 Art bible"],
  ["A4", /interaction|outcome/i, 0, aEnd, "A4 Interaction: outcome tables and beats"],
  ["A5", /places|scenes|levels/i, 0, aEnd, "A5 Places and scenes"],
  ["A6", /sound|voice/i, 0, aEnd, "A6 Sound and voice"],
  ["A7", /performance/i, 0, aEnd, "A7 Performance budget"],
  ["seams", /out[- ]of[- ]scope/i, 0, lines.length, "Out-of-scope seams"],
  ["open", /open points/i, 0, lines.length, "Open points"],
];
const found = {};
for (const [key, re, a, b, name] of required) {
  let h = findHeading(re, a, b);
  if (!h && key === "open") {
    const i = lines.findIndex((l, k) => !inCode[k] && /^\*\*[^*]*open points/i.test(l.trim()));
    if (i >= 0) h = { i, level: 6, text: lines[i] };
  }
  if (!h) fail(1, "sections", `missing section '${name}'.`, `add a heading containing '${name}' (see templates/DESIGN.md).`);
  else found[name] = h;
}
if (!partB) fail(1, "sections", "missing 'Part B' heading (file contract).", "add '# Part B. File contract'.");
if (!partC) fail(1, "sections", "missing 'Part C' heading (acceptance checks).", "add '# Part C. Acceptance checks'.");
const bSections = [
  [/rules for everyone/i, "B0 Rules for everyone"],
  [/tree/i, "B1 Tree"],
  [/vocabulary/i, "B2 Shared vocabulary"],
  [/stream|who builds/i, "B5 Streams and gates"],
];
if (partB) {
  for (const [re, name] of bSections) {
    const h = findHeading(re, bStart, bEnd);
    if (!h) fail(partB.i + 1, "sections", `Part B has no '${name}' section.`, `add a heading containing '${name.replace(/^B\d /, "")}'.`);
    else found[name] = h;
  }
}

// ---- A0 decision tables -----------------------------------------------------
const tableRows = (a, b) => {
  // returns arrays of tables: each { header, rows[], line }
  const tables = [];
  let cur = null;
  for (let i = a; i < b; i++) {
    const l = lines[i];
    if (!inCode[i] && /^\s*\|.*\|\s*$/.test(l)) {
      if (!cur) { cur = { header: l, rows: [], line: i + 1 }; tables.push(cur); }
      else if (!/^\s*\|[\s:|-]+\|\s*$/.test(l)) cur.rows.push({ text: l, line: i + 1 });
    } else cur = null;
  }
  return tables;
};
if (found["A0 Decision"]) {
  const h = found["A0 Decision"];
  const end = sectionEnd(h);
  const tables = tableRows(h.i, end);
  const score = tables.find((t) => /total|score|\/\s*60/i.test(t.header));
  if (!score) fail(h.i + 1, "decision", "A0 has no score table (a header with Total or Score).", "add Look | criteria 0-10 | Total /60 for every look explored.");
  else if (score.rows.length < 3) fail(score.line, "decision", `A0 score table lists ${score.rows.length} look(s).`, "explore and score at least three looks rendered on the same scenes.");
  if (!/graft/i.test(slice(h.i, end))) fail(h.i + 1, "decision", "A0 has no graft table.", "add From | What | Why for features kept from the losing looks.");
}

// ---- places: ambient motion with numbers -------------------------------------
if (found["A5 Places and scenes"]) {
  const h = found["A5 Places and scenes"];
  const body = slice(h.i, sectionEnd(h));
  const alive = body.split("\n").find((l) => /alive without touch|ambient/i.test(l));
  if (!alive) fail(h.i + 1, "places", "no 'Alive without touch' (ambient motion) row.", "add a row with every ambient motion and its period for each place (references/places-spec.md).");
  else if (!(draft && isPlaceholder(alive)) && !/\d\s*(ms|s\b|pt|%|°|deg)/.test(alive)) fail(h.i + 1, "places", "ambient motion has no periods or amplitudes.", "write numbers: 'turns once per 120 s', 'sways 2 deg over 9 s'.");
}

// ---- contract: per-file table ------------------------------------------------
if (partB) {
  const tables = tableRows(bStart, bEnd);
  const per = tables.find((t) => /responsibility/i.test(t.header) && /public surface/i.test(t.header) && /may call|calls/i.test(t.header));
  if (!per) fail(partB.i + 1, "contract", "no per-file table with Responsibility, Public surface and May call.", "add File | Responsibility | Public surface | May call per module (references/file-contract.md).");
}

// ---- owners: every tree entry named in the streams section ----------------------
if (found["B1 Tree"] && found["B5 Streams and gates"]) {
  const t = found["B1 Tree"];
  const s = found["B5 Streams and gates"];
  const streamText = slice(s.i, partC ? Math.max(sectionEnd(s), s.i) : lines.length);
  const tEnd = sectionEnd(t);
  const stack = []; // { indent, name }
  let rootSeen = false;
  let checked = 0;
  for (let i = t.i + 1; i < tEnd; i++) {
    if (!inCode[i] || /^\s*(```|~~~)/.test(lines[i])) continue;
    const raw = lines[i].replace(/\t/g, "  ");
    if (!raw.trim()) continue;
    const indent = raw.length - raw.trimStart().length;
    const tokens = [];
    for (const tok of raw.trim().split(/\s+/)) {
      if (/\/$/.test(tok) || /\.[A-Za-z0-9]+$/.test(tok) || tok.includes("/") || /^[A-Z][A-Za-z]+file$/.test(tok)) tokens.push(tok);
      else break;
    }
    if (!tokens.length) continue;
    while (stack.length && stack[stack.length - 1].indent >= indent) stack.pop();
    if (!rootSeen) { rootSeen = true; stack.push({ indent, name: null }); continue; } // repository root
    const ancestors = stack.map((x) => x.name).filter(Boolean);
    for (const tok of tokens) {
      if (/^DESIGN\.md$/i.test(tok)) continue;
      const segs = tok.split("/").filter((x) => x && !isPlaceholder(x));
      if (!segs.length) {
        if (!draft) { problems++; console.log(`FAIL ${file}:${i + 1} [placeholder] tree entry '${tok}' is a placeholder. Fix: write the real name.`); }
        continue;
      }
      const names = [...segs, ...ancestors];
      const owned = names.some((n) => {
        const bare = n.replace(/\/$/, "");
        const stem = bare.replace(/\.[A-Za-z0-9]+$/, "");
        return streamText.includes(bare) || (stem.length > 2 && new RegExp(`\\b${stem.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")}\\b`).test(streamText));
      });
      checked++;
      if (!owned) fail(i + 1, "owners", `tree entry '${tok}' is not named in the streams section.`, "put it, or its folder, in exactly one stream's 'Files owned' cell.");
    }
    if (tokens.length === 1 && /\/$/.test(tokens[0])) stack.push({ indent, name: tokens[0].replace(/\/$/, "").split("/").pop() });
  }
  if (!checked && !draft) fail(t.i + 1, "owners", "the tree has no entries inside a code block.", "write the full tree, one file per line, in a fenced block.");
}

// ---- gates ---------------------------------------------------------------------
if (partB) {
  const b = slice(bStart, bEnd);
  if (!/hero|gate\s*g?1\b/i.test(b)) fail(bStart + 1, "gates", "no hero gate in Part B.", "describe the hero gate: streams first, shot vs target still, criteria, fallback if it fails twice.");
  if (!/unseen|gate\s*g?2\b/i.test(b)) fail(bStart + 1, "gates", "no unseen-moments gate in Part B.", "add a gate where frames of moments with no target still are judged against the stills.");
}

// ---- Part C: numbered checks with proof ---------------------------------------------
if (partC) {
  const openH = findHeading(/open points/i, partC.i, lines.length);
  const cEnd = openH ? openH.i : lines.length;
  const items = [];
  for (let i = partC.i + 1; i < cEnd; i++) {
    if (inCode[i]) continue;
    if (/^\*\*open points/i.test(lines[i].trim())) break;
    const m = /^(\d+)\.\s+(.*)$/.exec(lines[i]);
    if (!m) { if (items.length && /^\s{2,}\S/.test(lines[i])) items[items.length - 1].text += " " + lines[i].trim(); continue; }
    items.push({ n: Number(m[1]), text: m[2], line: i + 1 });
  }
  if (!items.length) fail(partC.i + 1, "checks", "Part C has no numbered checks.", "write checks as '1. ...', each a number, a test or a named shot.");
  const seen = new Set();
  items.forEach((it, k) => {
    if (seen.has(it.n)) fail(it.line, "checks", `check ${it.n} is numbered twice.`, "number checks once across Part C; append new ones at the end.");
    else if (it.n !== k + 1 && !seen.has(it.n)) fail(it.line, "checks", `check ${it.n} breaks the sequence (expected ${k + 1}).`, "number 1..n without gaps; never renumber old checks, append.");
    seen.add(it.n);
    const t = it.text;
    if (isPlaceholder(t.replace(/`[^`]*`/g, "")) && draft) return;
    const test = /\b[A-Z]\w*Tests?\b|\btests?\b|\bgrep\b|`[^`]*test[^`]*`/i.test(t);
    const shot = /(\b|_)(shot|shots|strip|film|frames?)\b/i.test(t);
    const repro = /byte-for-byte|same bytes|deterministic/i.test(t);
    const number = /\d/.test(t) && /(at least|at most|under|over|within|less than|more than|no more|no larger|no step|equals?|between|[<>]=?|≤|≥|\d\s*(ms|s|pt|px|cm|mm|%|dB|dBFS|LUFS|MB|KB|fps|Hz|screens?|files)\b)/i.test(t);
    const byEye = /by eye/i.test(t) && /frames?/i.test(t);
    if (!(test || shot || number || byEye || repro)) fail(it.line, "checks", `check ${it.n} names no test, shot or measured number.`, "say which test proves it, which named shot shows it (with contents), or the threshold and how it is measured.");
  });
}

// ---- seams ----------------------------------------------------------------------
if (found["Out-of-scope seams"]) {
  const h = found["Out-of-scope seams"];
  const end = sectionEnd(h);
  const tables = tableRows(h.i, end);
  const body = slice(h.i, end);
  if (!tables.length && !/\bnone\b/i.test(body)) fail(h.i + 1, "seams", "seams section has no table and does not say 'None'.", "add Seam | Where it touches play | What this design provides | Status, or write 'None'.");
  for (const t of tables) for (const r of t.rows) {
    if (draft && isPlaceholder(r.text.split("|")[1] || "")) continue;
    if (!/out of scope here; use your own skill for it/i.test(r.text)) fail(r.line, "seams", "seam row lacks the neutral line.", "end the row with 'Out of scope here; use your own skill for it.'");
  }
}

// ---- scope: business written as a design rule outside Owner decisions ------------------
{
  const od = found["Owner decisions"];
  const odEnd = od ? sectionEnd(od) : -1;
  const bad = /\b(must|shall|always) (be|stay|remain) (offline|free|ad[- ]free)\b|\bnever (add|use|show|include) (any )?(payments?|purchases?|subscriptions?|ads|adverts|accounts?|log-?ins?|sign-?ins?|analytics)\b|\b(must|should) (not )?(add|have|include) (payments?|purchases?|subscriptions?|ads|accounts?|log-?ins?|analytics)\b/i;
  lines.forEach((l, i) => {
    if (inCode[i] || (od && i >= od.i && i < odEnd)) return;
    if (bad.test(l)) fail(i + 1, "scope", "a business or infrastructure choice is written as a design rule.", "record it under Owner decisions as this game's choice, or mark the seam with the neutral line.");
  });
}

// ---- placeholders ---------------------------------------------------------------------
{
  let count = 0;
  lines.forEach((l, i) => {
    if (inCode[i]) return;
    const stripped = l.replace(/`[^`]*`/g, "");
    const m = stripped.match(/<(?:[a-z0-9][^<>\n]*|[A-Z][^<>\n]*\s[^<>\n]*)>/g);
    if (!m) return;
    count += m.length;
    if (draft) return;
    fail(i + 1, "placeholder", `unfilled placeholder ${m[0]}.`, "replace it with the real value, or run with --draft while writing.");
  });
  if (draft && count) warn(0, "placeholder", `${count} unfilled placeholder(s) left (draft mode).`);
}

console.log(problems ? `RESULT: FAIL (${problems} problems)` : "RESULT: PASS");
process.exit(problems ? 1 : 0);
