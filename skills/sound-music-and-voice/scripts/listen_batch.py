#!/usr/bin/env python3
"""Blind listening batches for an AI listener, planted controls, and the measurements to check its claims.

Template, provider-neutral. Agents cannot hear; a model with audio input can screen sounds, but only inside
a protocol (references/ai-listener-protocol.md). This script prepares the batches, keeps the answer key
local, scores the planted controls and measures what the listener cannot be trusted with.

  listen_batch.py measure SRC_DIR [--ceiling -6]           peak, loudest 400 ms, clicks, 2-6 kHz share, phone loss
  listen_batch.py prepare SRC_DIR --work WORK [--batch 4]  neutral numbers, shuffled, controls planted, phone copies
  listen_batch.py pairs OLD_DIR NEW_DIR --work WORK         old-vs-new pairs, each in both orders
  listen_batch.py ask --work WORK [--cap 90]                send the blind batches through Provider, store answers
  listen_batch.py score --work WORK                         map answers back, check the controls, write report.md

SRC_DIR holds .wav/.caf/.m4a/.aif files. Only neutral numbers and neutral questions leave the machine; the
key (number -> file) stays in WORK/key.json. Answers may also be pasted by hand into WORK/answers.json as
{"<batch id>": [ {"n": 1, ...}, ... ]}. Pairs (pairs.json) carry the PAIR prompt; fill {purpose} from your
sound table and send each pair as two clips, A then B. Needs ffmpeg. Exit: 0 pass, 1 problems found, 2 usage error.
"""
import argparse, array, json, math, os, pathlib, random, shutil, subprocess, sys

EXT = {".wav", ".caf", ".m4a", ".aif", ".aiff", ".mp3"}

BLIND = """You hear {n} separate short sounds from a game for small children, numbered in order. They are unrelated.
For each, return a JSON object: "n", "description" (what it sounds like, plainly), "pleasant" (0-10 for a small
child), "problems" (any of: click, crackle, hiss, distortion, harsh, shrill, scary, ghostly, too loud, cut off;
or ""), "notes". Return a JSON list, one object per sound, in order."""

INFORMED = """Sound {i} is meant to be: {purpose}. Does it fit that purpose for a small child? Return JSON:
"fits" (0-10), "why", "change" (one concrete change, or "")."""

PAIR = """You hear two versions, A then B, of one game sound meant to be: {purpose}. Which fits better for a small
child? Return JSON: "better" ("A" or "B"), "margin" (slight/clear/large), "why"."""


class Provider:
    """Adapter for a model with audio input. Read the key from the environment here only; never print it."""

    def __init__(self, key_env):
        self.key_env = key_env

    def ask(self, wav_blobs, prompt):
        """Send the clips (24 kHz mono WAV bytes, in order) and the prompt; temperature 0; return parsed JSON."""
        raise NotImplementedError("implement Provider.ask for your listener model, or paste answers into answers.json")


def ffmpeg(*args, data=None):
    p = subprocess.run(["ffmpeg", "-hide_banner", "-nostdin", "-y", *args], input=data, capture_output=True)
    if p.returncode:
        raise RuntimeError(p.stderr.decode()[-400:])
    return p


def samples(path, filt=None):
    """Mono 48 kHz float samples, optionally through an ffmpeg filter (e.g. highpass=f=400)."""
    args = ["-i", str(path)] + (["-af", filt] if filt else []) + ["-ac", "1", "-ar", "48000", "-f", "f32le", "-"]
    return array.array("f", ffmpeg(*args).stdout)


def loudest_400ms(x):
    """Loudest 400 ms in LUFS (BS.1770 K-weighting at 48 kHz, mono counted on both speakers)."""
    a1 = a2 = b1 = b2 = 0.0
    hop, power, acc, k = 4800, [], 0.0, 0
    for v in x:
        w1 = v + 1.69065929318241 * a1 - 0.73248077421585 * a2
        shelf = 1.53512485958697 * w1 - 2.69169618940638 * a1 + 1.19839281085285 * a2
        a2, a1 = a1, w1
        w2 = shelf + 1.99004745483398 * b1 - 0.99007225036621 * b2
        y = w2 - 2 * b1 + b2
        b2, b1 = b1, w2
        acc += y * y * 2 / hop
        k += 1
        if k == hop:
            power.append(acc); acc, k = 0.0, 0
    power.append(acc)
    blocks = [sum(power[i:i + 4]) / 4 for i in range(max(1, len(power) - 3))]
    return -0.691 + 10 * math.log10(max(max(blocks), 1e-12))


def click_score(x):
    """Largest second difference (a sudden bend) over the file's own 99th percentile one. A clean sound
    scores under about 4; a one-sample click scored about 76 in tests. Measure clicks: listeners miss them."""
    d = sorted(abs(x[i + 1] - 2 * x[i] + x[i - 1]) for i in range(1, len(x) - 1))
    if not d:
        return 0.0
    return d[-1] / (d[int(len(d) * 0.99)] or 1e-9)


def measure(src, ceiling):
    files = sorted(f for f in pathlib.Path(src).iterdir() if f.suffix.lower() in EXT)
    print("| File | Peak dBFS | Loudest 400 ms LUFS | Click score | 2-6 kHz share dB | Loss at 400 Hz HP dB |")
    print("|---|---|---|---|---|---|")
    problems = 0
    for f in files:
        x = samples(f)
        if not x:
            print(f"| {f.name} | empty | | | | |"); problems += 1; continue
        top = 20 * math.log10(max(max(map(abs, x)), 1e-9))
        loud = loudest_400ms(x)
        harsh = 10 * math.log10(max(sum(v * v for v in samples(f, "highpass=f=2000,lowpass=f=6000")), 1e-12) / max(sum(v * v for v in x), 1e-12))
        phone = loud - loudest_400ms(samples(f, "highpass=f=400,highpass=f=400"))
        clicks = click_score(x)
        bad = []
        if top > ceiling: bad.append("peak")
        if clicks > 10: bad.append("click?")
        if phone > 8: bad.append("vanishes on a phone")
        problems += 1 if bad else 0
        print(f"| {f.name}{' (!) ' + ', '.join(bad) if bad else ''} | {top:.1f} | {loud:.1f} | {clicks:.1f} | {harsh:.1f} | {phone:.1f} |")
    print("Thresholds are starting points: tune them per palette and say which you used.")
    return problems


def wav(path, filt=None):
    args = ["-i", str(path)] + (["-af", filt] if filt else []) + ["-ac", "1", "-ar", "24000", "-f", "wav", "-"]
    return ffmpeg(*args).stdout


# Planted damage. A listener that misses the clipped or noisy copy is not trusted for this run.
# Clicks are planted too, but listeners missed them in the worked example: clicks are judged by measurement.
CONTROLS = ("clipped", "noisy", "clicks")


def planted(path, kind):
    if kind == "clipped":
        return wav(path, "volume=24dB,aformat=sample_fmts=s16,volume=-6dB")
    x = samples(path)
    rnd = random.Random(7)
    if kind == "noisy":
        x = array.array("f", (v + 0.03 * (rnd.random() * 2 - 1) for v in x))
    else:
        for at in (0.25, 0.5, 0.75):
            i = int(len(x) * at)
            if i < len(x): x[i] = 0.9
    return ffmpeg("-f", "f32le", "-ar", "48000", "-ac", "1", "-i", "-", "-ar", "24000", "-f", "wav", "-", data=x.tobytes()).stdout


def prepare(src, work, batch, seed):
    files = sorted(f for f in pathlib.Path(src).iterdir() if f.suffix.lower() in EXT)
    if not files:
        return None
    items = [{"source": f.name, "variant": "as made", "blob": wav(f)} for f in files]
    items += [{"source": f.name, "variant": "phone (400 Hz high-pass)", "blob": wav(f, "highpass=f=400,highpass=f=400")} for f in files]
    for kind, f in zip(CONTROLS, random.Random(seed).sample(files, min(3, len(files)))):
        items.append({"source": f.name, "variant": f"control: {kind}", "blob": planted(f, kind)})
    random.Random(seed).shuffle(items)
    (work / "clips").mkdir(parents=True, exist_ok=True)
    key = {}
    for n, it in enumerate(items, 1):
        name = f"{n:03d}.wav"
        (work / "clips" / name).write_bytes(it["blob"])
        key[name] = {"source": it["source"], "variant": it["variant"]}
    # Stride so two variants of one source rarely meet in a batch (they would give each other away).
    names, groups = list(key), max(1, math.ceil(len(key) / batch))
    batches = {f"b{i:02d}": names[i::groups] for i in range(groups)}
    (work / "key.json").write_text(json.dumps(key, indent=1))
    (work / "batches.json").write_text(json.dumps({"prompt": BLIND, "batches": batches}, indent=1))
    return len(items), len(batches)


def pairs(old, new, work):
    common = sorted({f.name for f in pathlib.Path(old).iterdir()} & {f.name for f in pathlib.Path(new).iterdir()})
    (work / "pairs").mkdir(parents=True, exist_ok=True)
    key, batches = {}, {}
    for n, name in enumerate(common, 1):
        for order, (a, b) in (("old-new", (old, new)), ("new-old", (new, old))):
            pid = f"p{n:03d}_{'x' if order == 'old-new' else 'y'}"
            for side, d in (("A", a), ("B", b)):
                (work / "pairs" / f"{pid}{side}.wav").write_bytes(wav(pathlib.Path(d) / name))
            key[pid] = {"source": name, "A": "old" if order == "old-new" else "new"}
            batches[pid] = [f"{pid}A.wav", f"{pid}B.wav"]
    (work / "pairs_key.json").write_text(json.dumps(key, indent=1))
    (work / "pairs.json").write_text(json.dumps({"prompt": PAIR, "batches": batches}, indent=1))
    return len(common)


def ask(work, cap, key_env):
    state_path = work / "state.json"
    state = json.loads(state_path.read_text()) if state_path.exists() else {"requests": 0}
    answers_path = work / "answers.json"
    answers = json.loads(answers_path.read_text()) if answers_path.exists() else {}
    spec = json.loads((work / "batches.json").read_text())
    provider = Provider(key_env)
    for bid, names in spec["batches"].items():
        if bid in answers:
            continue                          # resumable: answered batches are not sent again
        if state["requests"] >= cap:
            print(f"stopped: request cap of {cap} reached"); break
        state["requests"] += 1
        state_path.write_text(json.dumps(state))
        answers[bid] = provider.ask([(work / "clips" / n).read_bytes() for n in names], spec["prompt"].format(n=len(names)))
        answers_path.write_text(json.dumps(answers, indent=1))
    return state["requests"]


def score(work):
    key = json.loads((work / "key.json").read_text())
    spec = json.loads((work / "batches.json").read_text())
    answers = json.loads((work / "answers.json").read_text()) if (work / "answers.json").exists() else {}
    rows, problems = ["| Clip | Source | Variant | Pleasant | Problems heard | Description |", "|---|---|---|---|---|---|"], 0
    for bid, names in spec["batches"].items():
        for name, ans in zip(names, answers.get(bid, [])):
            k = key[name]
            heard = str(ans.get("problems", "")).lower()
            flag = ""
            if k["variant"] == "control: clipped" and not any(w in heard for w in ("distort", "clip", "crackle", "harsh")):
                flag, problems = " (!) control missed", problems + 1
            if k["variant"] == "control: noisy" and not any(w in heard for w in ("hiss", "noise", "crackle")):
                flag, problems = " (!) control missed", problems + 1
            if k["variant"] == "control: clicks" and "click" not in heard:
                flag = " (clicks missed: expected; judge clicks by measurement)"
            rows.append(f"| {name}{flag} | {k['source']} | {k['variant']} | {ans.get('pleasant')} | {ans.get('problems')} | {ans.get('description')} |")
    unanswered = [b for b in spec["batches"] if b not in answers]
    rows += ["", f"Batches unanswered: {', '.join(unanswered) or 'none'}.",
             "Blind scores are rough; pair tests and measurement decide. No person has listened."]
    (work / "report.md").write_text("\n".join(rows) + "\n")
    print("\n".join(rows))
    return problems + len(unanswered)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("command", choices=["measure", "prepare", "pairs", "ask", "score"])
    p.add_argument("dirs", nargs="*", type=pathlib.Path)
    p.add_argument("--work", type=pathlib.Path)
    p.add_argument("--batch", type=int, default=4, help="3-6 per request; smaller for important sounds")
    p.add_argument("--seed", type=int, default=1)
    p.add_argument("--ceiling", type=float, default=-6.0)
    p.add_argument("--cap", type=int, default=90)
    p.add_argument("--key-env", default="LISTENER_API_KEY")
    a = p.parse_args()

    def usage(msg):
        print(msg); print("RESULT: FAIL (1 problems)"); sys.exit(2)

    if shutil.which("ffmpeg") is None:
        usage("ffmpeg is not on PATH")
    need_dirs = {"measure": 1, "prepare": 1, "pairs": 2, "ask": 0, "score": 0}[a.command]
    if len(a.dirs) != need_dirs or any(not d.is_dir() for d in a.dirs):
        usage(f"{a.command} needs {need_dirs} existing folder(s)")
    if a.command != "measure" and a.work is None:
        usage("--work is required")
    if a.work:
        a.work.mkdir(parents=True, exist_ok=True)

    problems = 0
    if a.command == "measure":
        problems = measure(a.dirs[0], a.ceiling)
    elif a.command == "prepare":
        made = prepare(a.dirs[0], a.work, a.batch, a.seed)
        if made is None:
            usage("no audio files found")
        print(f"{made[0]} clips in {made[1]} batches; key kept in {a.work / 'key.json'} (never send it)")
    elif a.command == "pairs":
        print(f"{pairs(a.dirs[0], a.dirs[1], a.work)} sounds, each paired in both orders")
    elif a.command == "ask":
        try:
            print(f"requests used: {ask(a.work, a.cap, a.key_env)} of {a.cap}")
        except NotImplementedError as e:
            usage(str(e))
    elif a.command == "score":
        problems = score(a.work)
    print("RESULT: PASS" if problems == 0 else f"RESULT: FAIL ({problems} problems)")
    sys.exit(0 if problems == 0 else 1)


if __name__ == "__main__":
    main()
