#!/usr/bin/env python3
"""Makes the browser build lighter, without changing any picture of the repository.

Godot keeps an imported .jpg without loss, so a 1 MB photo becomes an 8 MB texture in the
pack. For the browser build alone this switches the .jpg textures to lossy WebP at a high
quality: the source is already a lossy .jpg, so the eye sees no difference. Pictures with
sharp edges or transparency (.png) stay without loss, and so do the phone builds: the CI runs
this only after they are made, on its own copy of the files.

    python3 -I tools/web_lighter.py <project folder> [quality, 0.92]
"""
import os
import sys

root = sys.argv[1]
quality = float(sys.argv[2]) if len(sys.argv) > 2 else 0.92
n = 0
for folder, dirs, files in os.walk(root):
    dirs[:] = [d for d in dirs if d not in (".git", ".godot", "build", "website")]
    for name in files:
        if not name.lower().endswith((".jpg.import", ".jpeg.import")):
            continue
        path = os.path.join(folder, name)
        text = open(path, encoding="utf-8").read()
        new = text.replace("compress/mode=0\n", "compress/mode=1\n").replace(
            "compress/lossy_quality=0.7\n", "compress/lossy_quality=%s\n" % quality)
        if new != text:
            open(path, "w", encoding="utf-8").write(new)
            n += 1
assert n, "no .jpg texture was found in " + root
print("web_lighter: %d pictures at quality %s" % (n, quality))
