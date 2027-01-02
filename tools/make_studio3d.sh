#!/usr/bin/env bash
# Builds a small stand-alone Godot project that holds only the 3D Tools (3D battle
# test + 3D Studio), so its web page opens fast on the iPad (the whole game's web
# build is hundreds of MB). Yahya, Dec 20 2026.
#   bash tools/make_studio3d.sh <out dir>
# then: godot --headless --path <out dir> --import
#       godot --headless --path <out dir> --export-release "Web" <site>/studio3d/index.html
# The page saves with the same EditIO files and the same "Send to Claude" (a pull
# request on GitHub) as the game's editor.
set -euo pipefail
out="${1:?out dir}"
rm -rf "$out"
mkdir -p "$out/scripts" "$out/tools" "$out/assets/art"
cp -r scripts/b3d "$out/scripts/"
for f in edit_io web_tools web_pick sfx occlusion_fader; do
  cp "scripts/$f.gd" "$out/scripts/"
  [ -f "scripts/$f.gd.uid" ] && cp "scripts/$f.gd.uid" "$out/scripts/"
done
cp tools/tools_3d.tscn "$out/tools/"
cp -r assets/3d assets/fonts assets/sfx "$out/assets/"
cp -r assets/art/b3d "$out/assets/art/"
cp assets/icon.png* "$out/assets/"
[ -f build_info.json ] && cp build_info.json "$out/"

# the two things the copied scripts expect from the game, as small stand-ins
cat > "$out/scripts/data.gd" <<'G'
extends Node
## Stand-in for the game's Data autoload in the stand-alone 3D Tools page.
var sound_on := true
var S = null
G
cat > "$out/scripts/rig_tweaks.gd" <<'G'
class_name RigTweaks
## Stand-in: the stand-alone 3D Tools page has no 2D rigs.
const T := {}
G

# project settings: the game's own, with the 3D Tools as the main scene and only
# the autoloads the tools use
python3 - "$out" <<'P'
import re, sys
out = sys.argv[1]
s = open("project.godot").read()
s = s.replace('run/main_scene="res://scenes/main.tscn"', 'run/main_scene="res://tools/tools_3d.tscn"')
auto = '[autoload]\n\nData="*res://scripts/data.gd"\nSfx="*res://scripts/sfx.gd"\nWebTools="*res://scripts/web_tools.gd"\n\n'
s = re.sub(r"\[autoload\]\n.*?(?=\n\[)", auto.rstrip("\n") + "\n", s, flags=re.S)
s = re.sub(r"\[editor_plugins\]\n.*?(?=\n\[)", "", s, flags=re.S)
assert "tools_3d.tscn" in s and "play_games" not in s
open(out + "/project.godot", "w").write(s)
P

cat > "$out/export_presets.cfg" <<'G'
[preset.0]

name="Web"
platform="Web"
runnable=true
dedicated_server=false
custom_features="studio3d"
export_filter="all_resources"
include_filter="build_info.json, assets/3d/studio/*.json, assets/3d/studio/*/*.json"
exclude_filter=""
export_path="index.html"

[preset.0.options]

variant/thread_support=false
html/canvas_resize_policy=2
progressive_web_app/enabled=false
G
echo "3D Tools project written to $out"
