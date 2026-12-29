#!/usr/bin/env python3
"""What every hero commander has in the game and what he still lacks, as JSON.

Run from the repository root: python3 tools/char_status.py
Everything is read from the game's own files, so the answer is never a guess."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SLOTS = ["idle", "walk", "run", "strike", "strike2", "heavy", "skill1", "guard", "hit", "death", "jump", "victory"]
# commanders that still play another commander's animations (tools/b3d_rig_from.py)
SHARED = {"philip_ii": "saladin", "yi_seong_gye": "attila"}


def text(p):
	return (ROOT / p).read_text(encoding="utf-8")


def block(src, start):
	"""The {...} that opens at or after start (strings skipped)."""
	i = src.index("{", start)
	depth, q, j = 0, False, i
	while True:
		c = src[j]
		if q:
			if c == "\\":
				j += 1
			elif c == '"':
				q = False
		elif c == '"':
			q = True
		elif c == "{":
			depth += 1
		elif c == "}":
			depth -= 1
			if depth == 0:
				return src[i:j + 1]
		j += 1


def const(src, name):
	m = re.search(r"const %s\s*:?=" % name, src)
	return block(src, m.end()) if m else "{}"


def entry(src, key):
	m = re.search(r'"%s":\s*\{' % re.escape(key), src)
	return block(src, m.start()) if m else ""


def pics(folder, pattern):
	return len(list((ROOT / folder).glob(pattern)))


def main():
	tweaks = text("scripts/rig_tweaks.gd")
	builtin = const(text("scripts/b3d/char3d.gd"), "BUILTIN")
	battle = text("scripts/b3d/battle3d.gd")
	ults, emoji = const(battle, "ULTS"), const(battle, "EMOJI")
	voices, passives = text("scripts/voice_edits.gd"), const(text("scripts/passives.gd"), "PAS")
	models = re.findall(r'"id": "(\w+)", "name"', builtin)
	out = []
	for m in re.finditer(r'\n\t"(\w+)": \{', tweaks):
		who = m.group(1)
		g = re.search(r'\n\t\t"_game": \{', block(tweaks, m.start()))
		if not g:
			continue
		game = json.loads(entry(block(tweaks, m.start()), "_game"))
		if game.get("role") != "hero" or "civ" not in game:
			continue
		short = re.sub(r"^(foe|for)_", "", who)
		model = next((x for x in models if x in who), "")
		body = entry(builtin, model) if model else ""
		clips = [s for s in SLOTS if '"%s"' % s in (entry(body, "map") if body else "")]
		v = entry(voices, who)
		lines = json.loads(entry(v, "lines")) if v else {}
		stick = re.search(r'"%s": \[([^\]]*)\]' % model, emoji) if model else None
		stick = stick or re.search(r'"%s": \[([^\]]*)\]' % short, emoji)
		out.append({
			"id": who, "name": game.get("n") or short.replace("_", " ").title(), "civ": game["civ"], "cls": game["cls"],
			"card": pics("assets/art/display", who + "_card.png") > 0,
			"portrait": pics("assets/portraits/custom", "c_%s*.png" % short) > 0,
			"bust": pics("assets/art/tavern", "head_%s.png" % short) > 0,
			"model": bool(body),
			"weapon": bool(body) and (bool(entry(body, "weapon")) or model == "attila"),  # Attila's bow is part of his body
			"clips": len(clips), "missing_clips": [s for s in SLOTS if s not in clips], "clips_from": SHARED.get(model, ""),
			"trail": '"trail"' in body, "ult": bool(model) and '"%s"' % model in ults,
			"voice": sum(1 for x in lines.values() if x.get("f") and (ROOT / x["f"].replace("res://", "")).exists()),
			"phrases": sum(1 for x in lines.values() if x.get("t")),
			"stickers": len(re.findall(r'"\w+"', stick.group(1))) if stick else 0,
			"passives": '"%s"' % who in passives,
			"passive_icons": pics("assets/art/commanders", "pas_%s_?.png" % who),
			"gear_icons": pics("assets/art/commanders", "icon_%s_*.png" % who),
		})
	print(json.dumps(out, ensure_ascii=False, indent="\t"))


if __name__ == "__main__":
	main()
