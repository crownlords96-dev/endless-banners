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
cp assets/art/boot_baybars.png* "$out/assets/art/" 2>/dev/null || true   # the start picture
[ -f build_info.json ] && cp build_info.json "$out/"

# what the copied scripts expect from the rest of the game, as small stand-ins: the page
# has no save, no account, no store and no server. When scripts/b3d starts to use another
# game class, add its stand-in here (the build's "3D Tools page scripts" check names it).
cat > "$out/scripts/data.gd" <<'G'
extends Node
## Stand-in for the game's Data autoload in the stand-alone 3D Tools page.
var sound_on := true
var S = null
var fx_lite := -1
var fx_auto := false
func fx_lite_on() -> bool:
	return fx_auto if fx_lite == -1 else fx_lite == 1
func save_game() -> void:
	pass
G
cat > "$out/scripts/online.gd" <<'G'
extends Node
## Stand-in for the game's Online autoload: the 3D Tools page never goes online.
signal match_go
signal net(d: Dictionary)
signal match_end(d: Dictionary)
signal team_go
signal team_net(d: Dictionary)
signal team_end(d: Dictionary)
var going := false
var team_going := false
func send(_d: Dictionary) -> void: pass
func ready_to_fight() -> void: pass
func team_ready() -> void: pass
func team_state(_place: int, _st: Dictionary) -> void: pass
func team_act(_place: int, _a: String, _extra := {}) -> void: pass
func team_fell(_place: int) -> void: pass
func team_time(_hp: Array) -> void: pass
func send_state(_st: Dictionary) -> void: pass
func send_act(_a: String, _extra := {}) -> void: pass
func send_ko(_loser: String, _r: int) -> void: pass
G
cat > "$out/scripts/meta.gd" <<'G'
extends Node
## Stand-in for the game's Meta autoload: nothing is counted here.
func track(_id: String, _n := 1) -> void: pass
G
cat > "$out/scripts/commanders.gd" <<'G'
extends Node
## Stand-in for the game's Cmdrs autoload: no owned commanders, no talents.
func main_id() -> String: return ""
func tal_lvl(_id: String, _tid: String) -> int: return 0
G
cat > "$out/scripts/voice_lines.gd" <<'G'
class_name VoiceLines
## Stand-in: the page has no voice files.
static func edits() -> Dictionary: return {}
static func who() -> String: return ""
static func say(_w: String, _key: String, _always: bool) -> bool: return false
G
cat > "$out/scripts/passives.gd" <<'G'
class_name Passives
## Stand-in: no passives in the page.
const KINDS := {}
G
cat > "$out/scripts/archery.gd" <<'G'
class_name Archery
## Stand-in: only the length of a round on the range.
const TIME := 60.0
G
cat > "$out/scripts/battle_pass.gd" <<'G'
class_name BattlePass
## Stand-in: no season runs in the page, so nobody is masked or renamed.
static var test_day := -1
static var test_season := 0
static func real(_id: String) -> Dictionary: return {}
static func secret(_id: String) -> String: return ""
static func masked(_id: String) -> bool: return false
static func hair_stage(_id: String) -> int: return 0
static func mask_cracks(_id: String) -> int: return 0
G
cat > "$out/scripts/treasury.gd" <<'G'
class_name Treasury
## Stand-in: nothing from the store is owned in the page.
const WSKINS := {}
const EFFECTS := {}
static func owns(_pid: String) -> bool: return false
static func skin_of(_cls: String) -> String: return ""
static func fx_pal(_id: String) -> Array: return [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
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
auto = ('[autoload]\n\nData="*res://scripts/data.gd"\nSfx="*res://scripts/sfx.gd"\nMeta="*res://scripts/meta.gd"\n'
        'Online="*res://scripts/online.gd"\nCmdrs="*res://scripts/commanders.gd"\nWebTools="*res://scripts/web_tools.gd"\n\n')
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
