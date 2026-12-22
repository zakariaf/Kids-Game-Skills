#!/usr/bin/env python3
"""Voice lines from any text-to-speech service: audition, record, process, check, report.

Template, provider-neutral. Fill in `Provider` for the service you use (after reading its terms for
your audience; see references/voice-pipeline.md). Generalised from a pipeline that shipped a game.

  voice_pipeline.py --lines LINES.json --work WORK --out OUT audition
  voice_pipeline.py --lines LINES.json --work WORK --out OUT record  [clip ...]   record and process
  voice_pipeline.py --lines LINES.json --work WORK --out OUT process [clip ...]   process again, no new take
  voice_pipeline.py --lines LINES.json --work WORK --out OUT check   [clip ...]   blind transcription
  voice_pipeline.py --lines LINES.json --work WORK --out OUT report               table + RESULT line

LINES.json (written once per game; same keys in every language):
  {"voice": "OneVoiceForAllLanguages",
   "audition": {"voices": ["V1", "V2", "V3"], "keys": ["hardest_word", "a_place", "goodnight"]},
   "languages": {"en": {"locale": "en-US", "speaker": "Warm, unhurried adult ... "},
                 "de": {"locale": "de-DE", "speaker": "Warme, ruhige Erwachsene ... "}},
   "moods": {"a": "Happy and calm. Falling melody, not a question.", "b": "Softly amazed, slower ...",
             "hello": "...", "goodnight": "Very soft, slow and sleepy, but voiced, not whispered."},
   "lines": {"en": {"red": {"text": "Red!", "takes": ["a", "b"]}, "hello": {"text": "Hello!", "takes": ["hello"]}},
             "de": {"red": {"text": "Rot!", "takes": ["a", "b"]}, "hello": {"text": "Hallo!", "takes": ["hello"]}}},
   "not_exact": ["shared/"]}
A line with two takes writes <lang>/<key>_a and <lang>/<key>_b; with one take <lang>/<key>.
Clips whose name starts with a "not_exact" prefix (giggles, sighs) skip the exact-words rule.

Key: read from the environment variable named by --key-env, inside Provider only; never printed or stored.
Budget: every request counts in WORK/state.json; the script stops at --cap. Raw takes stay in WORK/raw,
earlier takes are kept as .N.old. Needs ffmpeg on PATH. Exit: 0 pass, 1 problems found, 2 usage error.
"""
import argparse, array, concurrent.futures as cf, json, math, os, pathlib, re, shutil, subprocess, sys, threading

TARGET_LUFS = -18.0       # spoken lines, measured on the sound alone
TOLERANCE_LU = 0.3
HEAD_MS, TAIL_S = 50, 0.11


class Provider:
    """Adapter for your speech service. Both methods count one request each through `store.count()`."""

    def __init__(self, key_env):
        self.key_env = key_env

    def key(self):
        k = os.environ.get(self.key_env)
        if not k:
            sys.exit(f"set {self.key_env} in the environment (it is never printed or stored)")
        return k

    def synthesize(self, text, style, voice, locale):
        """Return audio bytes in any format ffmpeg can decode. Send `text` verbatim and `style` as a
        separate instruction or annotation, so the style is never read aloud."""
        raise NotImplementedError("implement Provider.synthesize for your TTS service (read its terms first)")

    def transcribe(self, wav_blobs, prompt):
        """Send several unrelated short clips (24 kHz mono WAV bytes) and the prompt to a model with audio
        input, temperature 0, JSON output; return the parsed list, one object per clip, in order."""
        raise NotImplementedError("implement Provider.transcribe for your listener model, or paste answers into state.json")


ASK = """You hear {n} separate short recordings, numbered in order. They are unrelated. For each, write down exactly
what is audible; do not guess what was intended. Return a JSON list with one object per recording:
"n", "transcript" (verbatim, every word and sound, in the language spoken), "language", "native_accent" (true only if
a native speaker would say it this way), "accent_note", "extra_sounds" (clicks, breaths, music, noise, extra
syllables, or ""), "cut_off" (true/false), "robotic" (true/false), "mood" (a few words),
"quality" (1 to 10, as a line spoken to a small child in a finished app)."""


class Store:
    """WORK/state.json: request count and per-clip results. Thread-safe; written after every change, so runs resume."""

    def __init__(self, path, cap):
        self.path, self.cap, self.lock = path, cap, threading.Lock()
        self.data = json.loads(path.read_text()) if path.exists() else {"requests": 0, "clips": {}}

    def _save(self):
        self.path.write_text(json.dumps(self.data, ensure_ascii=False, indent=1))

    def put(self, clip, **values):
        with self.lock:
            self.data["clips"].setdefault(clip, {}).update(values)
            self._save()

    def count(self):
        with self.lock:
            if self.data["requests"] >= self.cap:
                sys.exit(f"stopped: request cap of {self.cap} reached")
            self.data["requests"] += 1
            self._save()


def load_lines(path):
    spec = json.loads(path.read_text())
    clips = {}
    for lang, lines in spec["lines"].items():
        speaker = spec.get("languages", {}).get(lang, {}).get("speaker", "")
        for key, line in lines.items():
            takes = line.get("takes", ["default"])
            for t in takes:
                name = f"{lang}/{key}_{t}" if len(takes) > 1 else f"{lang}/{key}"
                clips[name] = {"text": line["text"], "style": speaker + spec.get("moods", {}).get(t, ""), "lang": lang}
    return spec, clips


def ffmpeg(*args, data=None):
    p = subprocess.run(["ffmpeg", "-hide_banner", "-nostdin", "-y", *args], input=data, capture_output=True)
    if p.returncode:
        raise RuntimeError(p.stderr.decode()[-600:])
    return p


def decode(path_or_bytes):
    if isinstance(path_or_bytes, bytes):
        return array.array("f", ffmpeg("-i", "-", "-ac", "1", "-ar", "48000", "-f", "f32le", "-", data=path_or_bytes).stdout)
    return array.array("f", ffmpeg("-i", str(path_or_bytes), "-ac", "1", "-ar", "48000", "-f", "f32le", "-").stdout)


def bounds(x, rate=48000, first_phrase=False):
    """Trim by a loudness gate, not a silence threshold: 5 ms steps louder than 34 dB below the loudest step.
    A lone tick followed by 130 ms of nothing is mouth noise and goes; the end allows a longer gap (a late final t)."""
    n = rate // 200
    rms = [math.sqrt(sum(v * v for v in x[i:i + n]) / n) for i in range(0, len(x) - n, n)]
    if not rms or max(rms) == 0:
        return 0, len(x)
    loud = [i for i, v in enumerate(rms) if v > max(rms) * 10 ** (-34 / 20)]
    while len(loud) > 1 and any(b - a > 26 for a, b in zip(loud[:6], loud[1:7])):
        loud.pop(0)
    while len(loud) > 1 and any(b - a > 38 for a, b in zip(loud[-7:-1], loud[-6:])):
        loud.pop()
    if first_phrase:      # up to the first 90 ms pause after half a second (a short giggle)
        cut = next((k + 1 for k, (a, b) in enumerate(zip(loud, loud[1:])) if b - a > 18 and a - loud[0] > 100), None)
        loud = loud[:cut]
    return loud[0] * n, (loud[-1] + 1) * n


def loudness(x):
    """Integrated loudness of a short sound. Clips are shorter than the meter's window, so repeat to 6 s first."""
    x = x * (6 * 48000 // max(1, len(x)) + 1)
    err = ffmpeg("-f", "f32le", "-ar", "48000", "-ac", "1", "-i", "-", "-af", "ebur128", "-f", "null", "-", data=x.tobytes()).stderr.decode()
    return float(re.findall(r"I:\s+(-?[\d.]+) LUFS", err)[-1])


def process(store, clip, raw, out, not_exact):
    x = decode(raw)
    a, b = bounds(x, first_phrase=any(clip.startswith(p) for p in not_exact))
    clipped = sum(abs(v) > 0.999 for v in x)
    x = x[max(0, a - 480):b + 1920]              # 10 ms before, 40 ms after; keep soft consonants whole
    for i in range(min(480, len(x))):
        x[i] *= i / 480
    for i in range(min(1920, len(x))):
        x[-1 - i] *= i / 1920
    gain = TARGET_LUFS - loudness(x)
    final = out / f"{clip}.m4a"
    final.parent.mkdir(parents=True, exist_ok=True)
    for _ in range(3):                           # the limiter and the encoder move the level: measure the encoded file
        chain = (f"volume={gain}dB,aresample=192000,alimiter=limit=0.67:level=false:attack=3:release=60,aresample=48000,"
                 f"adelay={HEAD_MS},apad=pad_dur={TAIL_S}")
        ffmpeg("-f", "f32le", "-ar", "48000", "-ac", "1", "-i", "-", "-af", chain, "-c:a", "aac", "-b:a", "96k",
               "-ar", "48000", "-ac", "1", "-map_metadata", "-1", "-movflags", "+faststart", str(final), data=x.tobytes())
        y = decode(final)
        s, e = bounds(y)
        level = loudness(y[s:e])
        if abs(level - TARGET_LUFS) < TOLERANCE_LU:
            break
        gain += TARGET_LUFS - level
    store.put(clip, seconds=round(len(y) / 48000, 2), head_ms=round(s / 48), tail_ms=round((len(y) - e) / 48),
              lufs=round(level, 1), peak_db=round(20 * math.log10(max(max(map(abs, y)), 1e-9)), 1),
              raw_clipped=clipped, heard=None)


def words(s):
    return re.sub(r"[^\w]+", " ", s.lower().replace("\u2019", "'").replace("'", "")).split()


def verdict(clip, line, heard, not_exact):
    """Pass rule: exact words (after normalising), not cut off, not robotic, native accent, no extra sounds."""
    if not heard:
        return ["not checked"]
    problems = []
    if not any(clip.startswith(p) for p in not_exact) and words(heard.get("transcript", "")) != words(line["text"]):
        problems.append(f"heard '{heard.get('transcript')}'")
    for flag in ("cut_off", "robotic"):
        if heard.get(flag):
            problems.append(flag)
    if not heard.get("native_accent"):
        problems.append("accent: " + str(heard.get("accent_note", "")))
    if heard.get("extra_sounds") and not any(clip.startswith(p) for p in not_exact):
        problems.append("extra: " + str(heard["extra_sounds"]))
    return problems


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--lines", type=pathlib.Path, required=True)
    p.add_argument("--work", type=pathlib.Path, required=True)
    p.add_argument("--out", type=pathlib.Path, required=True, help="the game's voice folder: OUT/<lang>/<clip>.m4a")
    p.add_argument("--key-env", default="VOICE_API_KEY")
    p.add_argument("--cap", type=int, default=150, help="hard limit on requests, counted across runs")
    p.add_argument("--threads", type=int, default=4)
    p.add_argument("command", choices=["audition", "record", "process", "check", "report"])
    p.add_argument("clip", nargs="*")
    a = p.parse_args()
    if not a.lines.exists():
        print(f"no lines file at {a.lines}"); print("RESULT: FAIL (1 problems)"); sys.exit(2)
    if shutil.which("ffmpeg") is None:
        print("ffmpeg is not on PATH"); print("RESULT: FAIL (1 problems)"); sys.exit(2)
    a.work.mkdir(parents=True, exist_ok=True)
    spec, lines = load_lines(a.lines)
    store, provider = Store(a.work / "state.json", a.cap), Provider(a.key_env)
    not_exact = spec.get("not_exact", [])
    names = a.clip or list(lines)
    unknown = [c for c in names if c not in lines]
    if unknown:
        print("unknown clips:", ", ".join(unknown)); print(f"RESULT: FAIL ({len(unknown)} problems)"); sys.exit(2)
    raw = lambda c: a.work / "raw" / f"{c}.audio"

    def each(job, items):
        failed = 0
        with cf.ThreadPoolExecutor(a.threads) as ex:
            for item, f in [(i, ex.submit(job, i)) for i in items]:
                try:
                    f.result()
                except Exception as e:            # one failure never kills the batch
                    failed += 1
                    print("FAILED", item, e)
        return failed

    def say(text, style, voice, lang, path):
        store.count()
        audio = provider.synthesize(text, style, voice, spec["languages"].get(lang, {}).get("locale"))
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(audio)

    failed = 0
    if a.command == "audition":
        # The same few lines per voice and language; include the words most likely to be misheard.
        aud = spec["audition"]
        jobs = [(c, v) for c in lines for v in aud["voices"] if any(c.split("/", 1)[1].startswith(k) for k in aud["keys"])]
        failed = each(lambda j: say(lines[j[0]]["text"], lines[j[0]]["style"], j[1], lines[j[0]]["lang"],
                                    a.work / "audition" / f"{j[0].replace('/', '_')}_{j[1]}.audio"), jobs)
        print(f"auditions in {a.work / 'audition'}; judge them blind with a listener, then set 'voice' in the lines file")
    elif a.command in ("record", "process"):
        def job(c):
            if a.command == "record":
                if raw(c).exists():
                    n = len(list(raw(c).parent.glob(raw(c).stem + ".*")))
                    raw(c).rename(raw(c).with_suffix(f".{n}.old"))
                say(lines[c]["text"], lines[c]["style"], spec["voice"], lines[c]["lang"], raw(c))
                store.put(c, takes=store.data["clips"].get(c, {}).get("takes", 0) + 1)
            process(store, c, raw(c), a.out, not_exact)
        failed = each(job, names)
    elif a.command == "check":
        # Stride through the list so two takes of one line never share a request (they would give each other away).
        step = max(1, math.ceil(len(names) / 5))

        def job(group):
            blobs = [ffmpeg("-i", str(a.out / f"{c}.m4a"), "-ar", "24000", "-ac", "1", "-f", "wav", "-").stdout for c in group]
            store.count()
            for c, h in zip(group, provider.transcribe(blobs, ASK.format(n=len(group))), strict=True):
                store.put(c, heard=h)
        failed = each(job, [names[i::step] for i in range(step)])

    problems = failed
    if a.command in ("check", "report"):
        rows = ["| Clip | Line | s | Head ms | Tail ms | LUFS | Peak dBFS | Takes | Heard | Mood | Quality | Problems |",
                "|" + "---|" * 12]
        for c in names:
            d = store.data["clips"].get(c, {})
            h = d.get("heard") or {}
            bad = verdict(c, lines[c], d.get("heard"), not_exact)
            if not (a.out / f"{c}.m4a").exists():
                bad.append("file missing")
            if d.get("peak_db") is not None and d["peak_db"] > -2:
                bad.append(f"peak {d['peak_db']} dBFS")
            if d.get("lufs") is not None and abs(d["lufs"] - TARGET_LUFS) > 1:
                bad.append(f"loudness {d['lufs']} LUFS")
            problems += 1 if bad else 0
            rows.append(f"| {c}{' (!)' if bad else ''} | {lines[c]['text']} | {d.get('seconds')} | {d.get('head_ms')} | {d.get('tail_ms')} "
                        f"| {d.get('lufs')} | {d.get('peak_db')} | {d.get('takes')} | {h.get('transcript')} | {h.get('mood')} "
                        f"| {h.get('quality')} | {'; '.join(bad)} |")
        rows += ["", f"Requests used: {store.data['requests']} of {a.cap}.",
                 "Checked by a listener model and by measurement. No person has listened to these clips."]
        (a.work / "report.md").write_text("\n".join(rows) + "\n")
        print("\n".join(rows))
    print(f"RESULT: PASS ({len(names)} clips)" if problems == 0 else f"RESULT: FAIL ({problems} problems)")
    sys.exit(0 if problems == 0 else 1)


if __name__ == "__main__":
    main()
