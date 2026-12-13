#!/usr/bin/env python3
"""Sir Alden's voice lines: checks that every lesson line has a recording.

Lines are spoken by Higgsfield seed_audio, preset voice "Gideon"
(voice_id 1ad38ba4-9cc4-4f2f-9fde-b0fefdf67ae5), one request per line, from the "say"
text in tools/alden_lines.json (button names in Title case so they are read as words).
Each recording is trimmed, loudness-normalised (-16 LUFS) and saved as
assets/voice/alden/<key>.ogg, mono 24 kHz Vorbis q3:
  ffmpeg -i in.wav -af "silenceremove=start_periods=1:start_threshold=-50dB,areverse,
    silenceremove=start_periods=1:start_threshold=-50dB,areverse,loudnorm=I=-16:TP=-1.5:LRA=11"
    -ac 1 -ar 24000 -c:a libvorbis -q:a 3 assets/voice/alden/<key>.ogg
<key> = first 10 hex digits of the MD5 of the line as the game shows it (tutorial.gd _voice),
or the explicit vo key for lines that hold a name ("welcome", "stick").
Lines built with % or + (numbers, gifts) are listed by hand in alden_lines.json.

Run:  python3 tools/alden_voice.py      lists any literal _say line without a recording.
After changing a line, record it again and add it to alden_lines.json.
"""
import glob, hashlib, json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
missing = []
for f in sorted(glob.glob(os.path.join(ROOT, "scripts", "*tutorial.gd"))):
    for m in re.finditer(r'_say\("((?:[^"\\]|\\.)*)"\s*,\s*(true|false)(\)|,\s*"[^"]*"\))', open(f).read()):
        t = m.group(1).encode().decode("unicode_escape")
        key = hashlib.md5(t.encode()).hexdigest()[:10]
        if not os.path.exists(os.path.join(ROOT, "assets", "voice", "alden", key + ".ogg")):
            missing.append((os.path.basename(f), t))
for line in json.load(open(os.path.join(ROOT, "tools", "alden_lines.json"))):
    if not os.path.exists(os.path.join(ROOT, "assets", "voice", "alden", line["key"] + ".ogg")):
        missing.append(("alden_lines.json", line["text"]))
for f, t in missing:
    print("missing", f, t)
print("all lines voiced" if not missing else "%d lines without a recording" % len(missing))
sys.exit(1 if missing else 0)
