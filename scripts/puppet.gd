## Cut-out "puppet" for the unit sprites: 40x24 game pixels, drawn from
## HD textures with RES texture pixels per game pixel (see Hd).
## The sprite is split into parts (back leg, front leg, body, weapon arm, head)
## that move on whole pixels, so the art stays crisp, and the weapon arm
## swings around its shoulder. Animations are computed from time, so the
## caller just says which one to show and how far along it is.
class_name Puppet
extends Node2D

const RES := Hd.SCALE

# name -> [region, pivot] in game pixels; drawn in this order (back to front)
const PARTS := [
	["leg_b", Rect2(0, 20, 15, 4), Vector2(12, 20)],
	["leg_f", Rect2(15, 20, 25, 4), Vector2(17, 20)],
	["body", Rect2(0, 14, 21, 6), Vector2(15, 20)],
	["weapon", Rect2(21, 14, 19, 6), Vector2(21, 17)],
	["head", Rect2(0, 0, 40, 14), Vector2(15, 14)],
]

var parts := {}
var flipped := false
var anim := "idle"

## Drawn (high-resolution) unit art: one picture, feet at the bottom centre,
## animated as a whole (lean, lunge, bob, fall) instead of cut-out parts.
const ART_H := 36.0 # game pixels tall (the old pixel sprites were 24)
var art := Sprite2D.new()
var art_on := false
var art_k := 1.0
## Cut-out rig (scripts/rig.gd) used instead of the single picture when the
## art has one: arms and legs bend at the joints.
var rig: Rig
var rig_id := ""
var rig_src: Texture2D
var rig_wpn: Texture2D

func _init() -> void:
	for d in PARTS:
		var s := Sprite2D.new()
		s.centered = false
		s.region_enabled = true
		var rg: Rect2 = d[1]
		var pv: Vector2 = d[2]
		rg = Rect2(rg.position * RES, rg.size * RES)
		pv *= RES
		s.region_rect = rg
		s.offset = rg.position - pv
		s.position = pv
		add_child(s)
		parts[d[0]] = s
	art.centered = false
	art.visible = false
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(art)

func set_texture(tex: Texture2D) -> void:
	if tex == null:
		return
	var is_art := tex.get_height() >= 128
	var rid := String(tex.get_meta("art_id", "")) if tex.has_meta("art_id") else ""
	if is_art and rid != "" and Rig.has_rig(rid):
		if rig == null:
			rig = Rig.new()
			add_child(rig)
		var rtex: Texture2D = tex.get_meta("rig_tex") if tex.has_meta("rig_tex") else null
		var wtex: Texture2D = tex.get_meta("rig_weapon") if tex.has_meta("rig_weapon") else null
		if rig_id != rid or rig_src != rtex or rig_wpn != wtex:
			rig_id = rid
			rig_src = rtex
			rig_wpn = wtex
			rig.build(rid, rtex)
			if wtex != null:
				rig.set_weapon(wtex)
		rig.visible = true
		art.visible = false
		art_on = true
		for s in parts.values():
			(s as Sprite2D).visible = false
		pose(anim, 0.0, 0.0)
		return
	if rig != null and rig.visible:
		rig.visible = false
		rig_id = ""
		art_on = not is_art
	if is_art:
		if art.texture != tex:
			art.texture = tex
			art.offset = Vector2(-tex.get_width() * 0.5, -tex.get_height())
			art_k = ART_H * RES / float(tex.get_height())
	else:
		for s in parts.values():
			(s as Sprite2D).texture = tex
	if is_art != art_on:
		art_on = is_art
		art.visible = art_on
		for s in parts.values():
			(s as Sprite2D).visible = not art_on
		pose(anim, 0.0, 0.0)

## Place the puppet so the body's left edge (column 8 of the sprite, or the
## mirrored edge when flipped) lands at x = body_left, top row at y = top.
func place(body_left: float, top: float, sc: float, flip: bool) -> void:
	flipped = flip
	if flip:
		scale = Vector2(-sc, sc) / RES
		position = Vector2(body_left + 22.0 * sc, top)
	else:
		scale = Vector2(sc, sc) / RES
		position = Vector2(body_left - 8.0 * sc, top)

func _part(part: String, dx: float, dy: float, rot: float = 0.0) -> void:
	var s: Sprite2D = parts[part]
	var base: Vector2 = s.region_rect.position - s.offset
	# offsets are in game pixels; the HD texture lets them move in half steps
	s.position = base + Vector2(roundf(dx * RES), roundf(dy * RES))
	s.rotation = rot

## anim: idle | attack | hit | walk | cheer | die. k = 0..1 progress for
## one-shot animations, time = seconds for looping ones.
func pose(a: String, k: float, time: float) -> void:
	if not has_rig():
		# the knockdown and the parry are drawn by rigs only
		if a == "knock":
			a = "hit"
			k = minf(1.0, k * 3.0)
		elif a == "parry":
			a = "idle"
		elif a == "slide":
			a = "walk"
	anim = a
	if art_on:
		_art_pose(a, k, time)
		return
	var head := Vector2.ZERO
	var body := Vector2.ZERO
	var wpn := Vector2.ZERO
	var rot := 0.0
	var lb := Vector2.ZERO
	var lf := Vector2.ZERO
	match a:
		"idle":
			var b := 1.0 if fmod(time, 1.4) > 0.7 else 0.0
			head.y = b
			wpn.y = 1.0 if fmod(time + 0.35, 1.4) > 0.7 else 0.0
			rot = sin(time * 2.2) * 0.05
		"attack":
			# wind up (raise the weapon back), then strike through
			if k < 0.35:
				var q := k / 0.35
				rot = -0.9 * q
				head.x = -1.0 * q
				body.x = -1.0 * q
			else:
				var q2 := minf(1.0, (k - 0.35) / 0.3)
				rot = lerpf(-0.9, 0.55, q2)
				head.x = 2.0 * q2
				body.x = 1.0 * q2
				wpn.x = 2.0 * q2
				if k > 0.8:
					var back := (k - 0.8) / 0.2
					rot = lerpf(0.55, 0.0, back)
					head.x = 2.0 * (1.0 - back)
					body.x = 1.0 - back
					wpn.x = 2.0 * (1.0 - back)
		"hit":
			var s := Rig.impact(k)
			head.x = -roundf(2.0 * s)
			body.x = -roundf(1.0 * s)
			wpn.x = -roundf(1.0 * s)
			rot = -0.35 * s
		"walk":
			var ph := sin(time * 14.0)
			lb.y = -1.0 if ph > 0.0 else 0.0
			lf.y = -1.0 if ph <= 0.0 else 0.0
			lb.x = 1.0 if ph > 0.0 else 0.0
			lf.x = -1.0 if ph <= 0.0 else 0.0
			head.y = 1.0 if absf(ph) < 0.5 else 0.0
			rot = ph * 0.15
		"cheer":
			var j := absf(sin(time * 6.0))
			var up := -roundf(j * 3.0)
			head.y = up
			body.y = up
			wpn.y = up
			lb.y = up
			lf.y = up
			rot = -1.3 + sin(time * 12.0) * 0.15
		"die":
			head.y = roundf(k * 3.0)
			head.x = -roundf(k * 2.0)
			rot = 0.9 * k
			wpn.y = roundf(k * 2.0)
	_part("head", head.x, head.y)
	_part("body", body.x, body.y)
	_part("weapon", wpn.x, wpn.y, rot)
	_part("leg_b", lb.x, lb.y)
	_part("leg_f", lf.x, lf.y)

## Whole-body animation for drawn art. Offsets in game pixels, pivot at the feet.
func _art_pose(a: String, k: float, time: float) -> void:
	if rig != null and rig.visible:
		var rk := ART_H * RES / rig.height
		rig.position = Vector2(15.0, 24.0) * RES
		var sq := Rig.squash(k) if a == "hit" else Vector2.ONE
		rig.scale = Vector2(rk * sq.x, rk * sq.y)
		rig.rotation = 0.0
		rig.pose(a, k, time)
		return

	var off := Vector2.ZERO
	var rot := 0.0
	var sy := 1.0
	match a:
		"idle":
			var br := sin(time * 2.6)
			sy = 1.0 + 0.014 * br
			rot = 0.01 * sin(time * 1.3)
		"attack":
			if k < 0.35:
				var q := k / 0.35
				rot = -0.1 * q
				off.x = -1.5 * q
				sy = 1.0 - 0.03 * q
			else:
				var q2 := minf(1.0, (k - 0.35) / 0.3)
				rot = lerpf(-0.1, 0.14, q2)
				off.x = lerpf(-1.5, 5.0, q2)
				if k > 0.8:
					var back := (k - 0.8) / 0.2
					rot = lerpf(0.14, 0.0, back)
					off.x = lerpf(5.0, 0.0, back)
		"hit":
			var s := Rig.impact(k)
			off.x = -3.0 * s
			rot = -0.12 * s
			sy = Rig.squash(k).y
		"walk":
			var ph := sin(time * 14.0)
			off.y = -absf(ph) * 1.2
			rot = ph * 0.04
		"cheer":
			var j := absf(sin(time * 6.0))
			off.y = -j * 4.0
			sy = 1.0 + 0.04 * j
			rot = sin(time * 6.0) * 0.03
		"die":
			rot = -1.45 * k
			off.y = k * 2.0
	art.position = Vector2(15.0, 24.0) * RES + off * RES
	art.rotation = rot
	# squash conserves mass: as wide as it got shorter
	art.scale = Vector2(art_k / sy if a == "hit" else art_k, art_k * sy)

## Special skill moves (spin, rise, thrust, slam, cast), k = 0..1. Drawn
## pictures fall back to the plain attack.
func move_pose(m: String, k: float, time: float) -> void:
	anim = "attack"
	if rig != null and rig.visible:
		var rk := ART_H * RES / rig.height
		rig.position = Vector2(15.0, 24.0) * RES
		rig.rotation = 0.0
		# a spin turns the body round: squash through the side view
		var sx := cos(k * TAU) if m == "spin" else 1.0
		rig.scale = Vector2(rk * (sx if absf(sx) > 0.15 else signf(sx + 0.0001) * 0.15), rk)
		rig.move_pose(m, k, time)
		return
	pose("attack", k, time)


## True when this unit is drawn by a bone rig (falls, parry, dropped weapons).
func has_rig() -> bool:
	return art_on and rig != null and rig.visible
