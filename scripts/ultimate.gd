class_name Ultimate
extends Node2D
## A commander's ULTIMATE (Yahya, Dec 19; original take on a "summon behind the
## hero" skill): the commander's own special skill fires by itself when his
## Strike gems reach the 2 red ones (see EN_RED). A giant spirit object rises from behind his back, strikes the
## foe, a burst hits, then a shield wraps him. The art is Yahya's Gemini
## pictures (tools/cut_ult_art.py -> assets/art/fx/ult/<who>/), moved here in code.
##   World map: the duel PAUSES, the camera closes in, the field dims, cinematic
##   bars and the skill name banner (~3 s).  Arena (online): NO pause, the same
##   art plays faster over the running duel (~1.8 s), the other phone sees it too.
## The shield is a look only; the strike deals the special skill's damage.
## One node per cast, a child of battle; it frees itself when done.

## who (commander rig id) -> look of the ultimate.
##   n     skill name on the banner (English, game rule)
##   dir   art folder: summon.png (upright, hilt down), burst.png + aura.png (8-frame
##         strips), shield.png
##   len   summon height in units of the caster's height
##   voice key of the commander's voice line in voice_edits.gd
const ULTS := {
	"foe_saladin": {"n": "Sword of Hattin", "dir": "res://assets/art/fx/ult/saladin/", "len": 1.4, "voice": "ult"},
}
## Energy ("Strike" gems): a commander with an ultimate gets EN_RED red gems after
## the 5 gold ones. All 7 lit = rage: the ultimate fires by itself and spends
## EN_COST gems (2 red + 2 gold); after each use the gems fill EN_SLOW as fast.
const EN_RED := 2
const EN_COST := 4
const EN_SLOW := 0.9
const ULT_MULT := 2.4      # damage of the strike (x skill bonus, x special skill rank)
const T_PAUSE := 3.0
const SPEED_FLOW := 1.6    # the Arena plays the same beats this much faster

static func has_ult(who: String) -> bool:
	return who != "" and ULTS.has(who) and ResourceLoader.exists(String(ULTS[who]["dir"]) + "summon.png")

static func name_of(who: String) -> String:
	return String(ULTS.get(who, {}).get("n", "Ultimate"))

var b                       # the battle node
var u: Dictionary           # caster
var tg: Dictionary          # target
var pause := true
var who := ""
var k := 0.0                # seconds into the cast (beat time)
var sp := 1.0
var hit_done := false
var shook := false
var tex_summon: Texture2D
var tex_burst: Texture2D
var tex_aura: Texture2D
var tex_shield: Texture2D
var dim: Node2D
var back: Node2D
var front: Node2D
var lay: CanvasLayer
var bars: Control
var banner: Control
var cam0_zoom := Vector2.ONE
var cam0_pos := Vector2.ZERO
# the foe thrown on his back by the blow (Yahya Dec 19)
var kn_on := false
var kn_t := 0.0             # real seconds since the hit
var kn_x0 := 0.0
var kn_dir := 1.0
var kn_base := Vector2.ZERO
var kn_landed := false

func setup(battle, caster: Dictionary, target: Dictionary, freeze: bool) -> void:
	b = battle
	u = caster
	tg = target
	pause = freeze
	who = String(u.get("ult", ""))
	sp = 1.0 if pause else SPEED_FLOW
	var d := String(ULTS[who]["dir"])
	tex_summon = load(d + "summon.png")
	tex_burst = load(d + "burst.png") if ResourceLoader.exists(d + "burst.png") else null
	tex_aura = load(d + "aura.png") if ResourceLoader.exists(d + "aura.png") else null
	tex_shield = load(d + "shield.png") if ResourceLoader.exists(d + "shield.png") else null
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	dim = Node2D.new()
	dim.z_index = 2                 # over the field, under the two fighters (lifted to 3 in the cut)
	dim.draw.connect(_draw_dim)
	add_child(dim)
	back = Node2D.new()             # behind the fighters: aura + the summoned sword
	back.z_index = 2
	back.material = add
	back.draw.connect(_draw_back)
	add_child(back)
	front = Node2D.new()            # over them: burst + shield
	front.z_index = 5
	front.material = add
	front.draw.connect(_draw_front)
	add_child(front)
	if pause:
		b.spr_p.z_index = 3
		b.spr_e.z_index = 3
		b.cam_kick = 0.0
		cam0_zoom = Vector2(b.PS, b.PS) * float(b.open_zoom())   # the duel's own zoom without a skill kick
		cam0_pos = b.cam.position
		lay = CanvasLayer.new()
		lay.layer = 11
		add_child(lay)
		bars = Control.new()
		bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.set_anchors_preset(Control.PRESET_FULL_RECT)
		bars.draw.connect(_draw_bars)
		lay.add_child(bars)
		if not HIDE_UI:
			_make_banner()
	_snd("ult_rise", "power")
	VoiceLines.say(who, String(ULTS[who].get("voice", "ult")), true)

## Beat times (seconds at pause speed); the Arena divides them by SPEED_FLOW.
## Dec 19 (Yahya's try): in the paused cut the skill-name banner is left out and
## the touch buttons + the tip ticker fade away, so only the fighters and the art show.
const HIDE_UI := true
const B_AURA := 0.05
const B_RISE := [0.25, 0.8]
const B_WIND := [0.8, 1.0]
const B_SWING := [1.0, 1.2]
const B_HIT := 1.17
const B_FADE := [1.25, 1.6]
const B_SHIELD := [1.45, 1.8]
const B_SHIELD_OUT := [2.45, 2.8]

func _seg(a: float, z: float) -> float:
	return clampf((k - a) / (z - a), 0.0, 1.0)

func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)

func _process(delta: float) -> void:
	if b == null or not is_instance_valid(b):
		queue_free()
		return
	k += minf(delta, 0.05) * sp
	if not hit_done and k >= B_HIT:
		hit_done = true
		b._ult_hit(u, tg)
		_snd("ult_boom", "quake")
		_knock_start()
	if not shook and k >= B_SHIELD[0]:
		shook = true
		_snd("ult_shield", "shield")
	_mimic()
	_knock_tick()
	if pause:
		_tick_dust()
		_cam()
		b.queue_redraw()   # the painted backdrop's depth layers follow the camera too
		bars.queue_redraw()
		_banner_tick()
		if HIDE_UI:
			_ui_alpha(1.0 - _ease(_seg(0.0, 0.2)) + _ease(_seg(T_PAUSE - 0.2, T_PAUSE)))
	dim.queue_redraw()
	back.queue_redraw()
	front.queue_redraw()
	if k >= T_PAUSE:
		if pause:
			if HIDE_UI:
				_ui_alpha(1.0)
			b.spr_p.z_index = 2
			b.spr_e.z_index = 2
			_cam_back()
			b.cam.offset = Vector2.ZERO
		_knock_end()
		u["glow_t"] = float(b.t)   # the golden edge stays on him a while (battle draws it)
		b._ult_end(self)
		queue_free()

# ---------------- the caster's frame ----------------
func _feet(w: Dictionary) -> Vector2:
	var p3: Vector3 = b._upos(w)
	return Vector2(p3.x, p3.y)

func _h(w: Dictionary) -> float:
	var p3: Vector3 = b._upos(w)
	return Puppet.ART_H * p3.z * (1.2 if bool(w.get("boss", false)) else 1.0)

## The camera exactly as the duel will set it on its next frame (no jump when the cut ends).
func _cam_back() -> void:
	var oz := float(b.open_zoom())
	var focus: Vector2 = b.cam_focus
	if oz < 1.0 and not b.p.is_empty():
		focus = Vector2((float(b.p["x"]) + float(b.e["x"])) * 0.5, 0.0)
	var base := Vector2(b.scroll, 0.0)
	b.cam.zoom = Vector2(b.PS, b.PS) * oz
	b.cam.position = base + (focus - base) * (1.0 - 1.0 / oz)
	b.cam.position.y -= roundf(float(b.cam_rise))

## Camera in the paused cut: closes in between the two fighters, a kick on the hit.
func _cam() -> void:
	var zin := _ease(_seg(0.0, 0.35)) * (1.0 - _ease(_seg(2.55, 2.95)))
	var f1 := _feet(u)
	var f2 := _feet(tg)
	# the thrown foe stays in the shot: the close-up eases off as he flies away
	var far := clampf((absf(f2.x - f1.x) - _h(u) * 1.5) / (_h(u) * 1.6), 0.0, 1.0)
	var z := 1.0 + 0.22 * zin * (1.0 - far)
	var focus := Vector2((f1.x + f2.x) * 0.5, f1.y - _h(u) * 1.35)
	# the duel's own pan keeps up with the thrown foe, so nothing jumps when the cut ends
	b._scroll_tick(minf(get_process_delta_time(), 0.05), false)
	var base := Vector2(b.scroll, 0.0)
	b.cam.zoom = cam0_zoom * z
	b.cam.position = base + (focus - base) * (1.0 - 1.0 / z)
	var sh := maxf(0.0, 1.0 - (k - B_HIT) / 0.35) if k >= B_HIT else 0.0
	b.cam.offset = Vector2(sin(k * 90.0) * 6.0 * sh, cos(k * 70.0) * 4.0 * sh).round()

# ---------------- drawing ----------------
func _draw_dim() -> void:
	if not pause:
		return
	var a := 0.45 * _ease(_seg(0.0, 0.3)) * (1.0 - _ease(_seg(2.6, 2.95)))
	if a > 0.0:
		dim.draw_rect(Rect2(-4000, -4000, 12000, 12000), Color(0.03, 0.02, 0.05, a))

func _strip(cv: Node2D, tex: Texture2D, n: int, fr: float, pos: Vector2, size: float, a: float, flip := false) -> void:
	if tex == null or fr < 0.0 or fr >= 1.0:
		return
	var i := clampi(int(fr * n), 0, n - 1)
	var cw := float(tex.get_width()) / n
	var src := Rect2(i * cw, 0, cw, tex.get_height())
	var w := size * (-1.0 if flip else 1.0)
	cv.draw_texture_rect_region(tex, Rect2(pos.x - w * 0.5, pos.y - size * 0.5, w, size), src, Color(1, 1, 1, a))

func _draw_back() -> void:
	var f := _feet(u)
	var h := _h(u)
	var face := float(u.get("face", 1.0))
	# aura rising from his back (8 frames over 0.9 s), feet at the cell bottom
	var af := (k - B_AURA) / 0.9
	_strip(back, tex_aura, 8, af, f + Vector2(-face * h * 0.08, -h * 0.55), h * 1.25, 0.9)
	# the summoned sword: rises behind his back, tilts back, swings onto the foe
	var rise := _ease(_seg(B_RISE[0], B_RISE[1]))
	var wind := _ease(_seg(B_WIND[0], B_WIND[1]))
	var swing := _seg(B_SWING[0], B_SWING[1])
	swing = swing * swing   # accelerates into the blow
	var fade := _ease(_seg(B_FADE[0], B_FADE[1]))
	var a := rise * (1.0 - fade)
	if a <= 0.01 or tex_summon == null:
		return
	var L := h * float(ULTS[who].get("len", 2.0)) * (0.55 + 0.45 * rise)
	var dx := _feet(tg).x - f.x
	var hilt := f + Vector2(-face * h * 0.3 + dx * 0.35 * swing, -h * (0.3 + 0.3 * rise) + h * 0.2 * swing)
	var ang := face * (-0.25 * rise - 0.4 * wind + 2.25 * swing)
	var tw := float(tex_summon.get_width()) * L / float(tex_summon.get_height())
	# motion ghosts on the swing
	if swing > 0.0 and swing < 1.0:
		for g in 3:
			var ga := face * (-0.25 - 0.4 + 2.25 * maxf(0.0, swing - 0.12 * (g + 1)))
			back.draw_set_transform_matrix(_sword_xf(hilt, ga, face))
			back.draw_texture_rect(tex_summon, Rect2(-tw * 0.5, -L, tw, L), false, Color(1, 0.85, 0.5, a * 0.28 / (g + 1)))
	back.draw_set_transform_matrix(_sword_xf(hilt, ang, face))
	back.draw_texture_rect(tex_summon, Rect2(-tw * 0.5, -L, tw, L), false, Color(1, 1, 1, a))
	back.draw_set_transform(Vector2.ZERO, 0.0)

## Where the summoned sword is drawn: turned by ang about the hilt, its picture
## mirrored first (in its own frame) so the blade's edge leads the cut (Yahya: the
## art was the wrong way round). Mirroring after the turn would swing it backwards.
func _sword_xf(hilt: Vector2, ang: float, face: float) -> Transform2D:
	return Transform2D(ang, hilt) * Transform2D(0.0, Vector2(-face, 1.0), 0.0, Vector2.ZERO)

func _draw_front() -> void:
	# the burst on the foe's chest
	var ft := _feet(tg)
	var ht := _h(tg)
	_strip(front, tex_burst, 8, (k - B_HIT + 0.04) / 0.55, ft + Vector2(0, -ht * 0.55), ht * 1.5, 1.0)
	# the shield round the caster
	if tex_shield == null:
		return
	var sin_ := _seg(B_SHIELD[0], B_SHIELD[1])
	var sout := _ease(_seg(B_SHIELD_OUT[0], B_SHIELD_OUT[1]))
	var a := _ease(sin_) * (1.0 - sout)
	if a <= 0.01:
		return
	var pop := 1.0 + 0.12 * sin(sin_ * PI) + 0.02 * sin(k * 7.0)
	var f := _feet(u)
	var h := _h(u)
	var sh := h * 1.25 * pop
	var sw := sh * float(tex_shield.get_width()) / float(tex_shield.get_height())
	front.draw_texture_rect(tex_shield, Rect2(f.x - sw * 0.5, f.y - h * 0.52 - sh * 0.5, sw, sh), false, Color(1, 1, 1, a * 0.85))

func _draw_bars() -> void:
	var vs := get_viewport().get_visible_rect().size
	var bh := vs.y * 0.09 * _ease(_seg(0.0, 0.3)) * (1.0 - _ease(_seg(2.6, 2.95)))
	if bh >= 1.0:
		bars.draw_rect(Rect2(0, 0, vs.x, bh), Color.BLACK)
		bars.draw_rect(Rect2(0, vs.y - bh, vs.x, bh), Color.BLACK)

# ---------------- banner (skill name, paused cut only) ----------------
func _make_banner() -> void:
	var vs := get_viewport().get_visible_rect().size
	banner = Control.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lay.add_child(banner)
	var w := minf(vs.x * 0.42, 360.0)
	var path := "res://assets/art/ui/ult_banner.png"
	var tr := TextureRect.new()
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(path):
		var t2: Texture2D = load(path)
		tr.texture = t2
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.size = Vector2(w, w * float(t2.get_height()) / float(t2.get_width()))
	banner.add_child(tr)
	var lb := Label.new()
	lb.text = name_of(who).to_upper()
	if b.font != null:
		lb.add_theme_font_override("font", b.font)
	lb.add_theme_font_size_override("font_size", int(clampf(w * 0.065, 13.0, 24.0)))
	lb.add_theme_color_override("font_color", Color("#ffe08a"))
	lb.add_theme_color_override("font_outline_color", Color("#3a1606"))
	lb.add_theme_constant_override("outline_size", 6)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.size = Vector2(w, tr.size.y * 0.62)
	lb.position = Vector2(0, tr.size.y * 0.1)
	banner.add_child(lb)
	banner.size = tr.size
	banner.pivot_offset = tr.size * 0.5
	banner.position = Vector2((vs.x - w) * 0.5, vs.y * 0.72 - tr.size.y * 0.5)
	banner.modulate.a = 0.0

func _banner_tick() -> void:
	if banner == null:
		return
	var a := _ease(_seg(0.15, 0.4)) * (1.0 - _ease(_seg(2.35, 2.6)))
	banner.modulate.a = a
	banner.scale = Vector2.ONE * (1.25 - 0.25 * _ease(_seg(0.15, 0.4)))

## A sound of the ultimate, or a stand-in until the Higgsfield take is in assets/sfx.
func _snd(name: String, alt: String) -> void:
	Sfx.play(name if Sfx.bank.has(name) else alt)

## The battle's touch buttons and the duel tip ticker, see-through by a (paused cut only).
func _ui_alpha(a: float) -> void:
	a = clampf(a, 0.0, 1.0)
	if b.pad != null:
		b.pad.modulate.a = a
	var m = get_tree().current_scene
	if m != null and "tick_box" in m and m.tick_box != null and is_instance_valid(m.tick_box):
		m.tick_box.modulate.a = a

## Dec 19 (Yahya): the commander's own body follows the golden sword: he lifts his
## blade while it rises behind him, holds it back on the wind, and cuts down with the
## swing, then eases back. Drawn over battle's own pose (this node runs after it,
## and in the paused cut battle does not pose at all).
func _mimic() -> void:
	if int(u.get("hp", 0)) <= 0:
		return
	var s = b.spr_p if String(u.get("side", "p")) == "p" else b.spr_e
	if s == null or not s.has_method("pose"):
		return
	if k < B_RISE[0] or k > B_FADE[1]:
		return
	var a := 0.0
	if k < B_WIND[1]:
		a = 0.34 * _ease(_seg(B_RISE[0], B_WIND[1]))       # up with the rising sword
	elif k < B_SWING[1] + 0.05:
		a = 0.34 + 0.56 * _ease(_seg(B_SWING[0], B_SWING[1] + 0.05))   # the cut
	else:
		a = 0.9 + 0.1 * _seg(B_SWING[1] + 0.05, B_FADE[1])  # the follow-through settles
	s.pose("attack", a, float(b.t))

# ---------------- the foe flies and lands on his back (Yahya Dec 19) ----------------
const KN_D := 3.4           # thrown, lying, getting up (Ultimate.kn_k maps it onto the rig's knockdown)
const KN_FLY := 0.8         # he is in the air this long, then lands (the rig's key 0.34)
const KN_PUSH := 1.9       # thrown back this many body heights (about 2 m, Yahya)
const KN_ARC := 0.35       # thrown this many body heights up

func _tg_spr():
	return b.spr_p if String(tg.get("side", "e")) == "p" else b.spr_e

func _knock_start() -> void:
	if int(tg.get("hp", 0)) <= 0:
		return
	kn_on = true
	kn_t = 0.0
	tg["mv"] = {}   # the blow's own small slide back would pull him to where he stood
	kn_x0 = float(tg["x"])
	kn_dir = signf(float(tg["x"]) - float(u["x"]))
	if kn_dir == 0.0:
		kn_dir = float(u.get("face", 1.0))
	var s = _tg_spr()
	kn_base = s.position
	tg["kd"] = float(b.t)
	tg["kd_d"] = KN_D
	tg["kd_ult"] = true
	b.call("_ult_down", tg, KN_D)
	b._dust(tg, kn_dir, 14)

func _knock_tick() -> void:
	if not kn_on:
		return
	var s = _tg_spr()
	if s == null:
		return
	var dt := minf(get_process_delta_time(), 0.05)
	kn_t += dt
	var fl := clampf(kn_t / KN_FLY, 0.0, 1.0)
	var h := _h(tg)
	var push := kn_dir * KN_PUSH * h * (1.0 - pow(1.0 - fl, 2.0))
	var arc := sin(PI * fl) * KN_ARC * h
	var room := clampf(kn_x0 + push, 10.0, float(b.AW) - 10.0)
	tg["x"] = room
	if pause:
		# the duel stands still: this cut poses and places him itself
		b.call("_knock_still", s, true)
		s.pose("knock", kn_k(kn_t), float(b.t))
		s.position = kn_base + Vector2(room - kn_x0, -arc).round()
	else:
		s.position.y -= round(arc)
	if not kn_landed and fl >= 1.0:
		kn_landed = true
		b._dust(tg, kn_dir, 22)
		b._dust(tg, -kn_dir, 10)
		b._skid(tg, kn_dir)
		if not pause:
			b.shake = maxf(float(b.shake), 5.0)
		Sfx.play("fall")

## The battle's dust specks move only in its own _process, which the paused cut stops.
func _tick_dust() -> void:
	for sp in b.sparks:
		sp["p"] = sp["p"] + sp["v"]
		sp["v"] = sp["v"] + Vector2(0, 0.15)
		sp["l"] -= 1
	b.sparks = b.sparks.filter(func(x): return x["l"] > 0)
	# the hit's blood and sparks sheets play on too (they count on the duel's clock)
	var dt := minf(get_process_delta_time(), 0.05)
	for x in b.anims:
		x["t0"] = float(x["t0"]) - dt
	for x in b.gfx:
		x["t0"] = float(x["t0"]) - dt
	var bt := float(b.t)
	b.gfx = b.gfx.filter(func(x): return bt - float(x["t0"]) < 6.0 / float(x["fps"]))
	b.anims = b.anims.filter(func(x): return bt - float(x["t0"]) < float(b._fx_sheet(x["id"])["n"]) / float(b._fx_sheet(x["id"])["fps"]))
	b.gfx_front.queue_redraw()

func _knock_end() -> void:
	if pause:
		# the duel's clock stood still through the cut: the blow's flash, rattle and
		# screen shake were already played here, they must not fire again afterwards
		b.shake = 0.0
		b.cam_kick = 0.0
		tg["flash"] = float(b.t) - 10.0
		tg["hh"] = float(b.t) - 10.0
	if kn_on and pause:
		# the duel's clock stood still: the knockdown carries on from where the cut left it
		tg["kd"] = float(b.t) - kn_t
		b.call("_ult_down", tg, KN_D - kn_t)

## The rig's knockdown (0..1) at r seconds after the blow: the flight to the
## ground as the rig times it, a longer lie on his back, then a full get-up.
static func kn_k(r: float) -> float:
	if r < KN_FLY:
		return 0.34 * r / KN_FLY
	if r < KN_D - 0.9:
		return 0.34 + 0.4 * (r - KN_FLY) / (KN_D - 0.9 - KN_FLY)
	return minf(1.0, 0.74 + 0.26 * (r - (KN_D - 0.9)) / 0.9)
