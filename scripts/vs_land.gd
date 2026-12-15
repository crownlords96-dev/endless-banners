class_name VsLand
extends Control
## The landscape Arena VS screen (Yahya, Dec 15): drawn in code until his new
## landscape art arrives. Hero on the left over steel blue, champion on the
## right over crimson, a gold seam between them and a big VS in the middle.
## Each side shows the fighter's picture, name, class, a Power meter and a
## Level meter. The meters compare the two fighters: the stronger side fills
## the bar, the other side fills its share of it.
## Tap to skip. Emits done when it has faded out.

signal done

const BG := "res://assets/art/ui/vs_land_bg.jpg"   # Yahya's Gemini VS art, 1280x720
## places on that art, in 1920x1080 picture pixels (the art was made at that size)
const ART := Vector2(1920, 1080)
const PLATE := [Rect2(492, 834, 330, 58), Rect2(1097, 834, 330, 58)]
const BARS := [[Rect2(549, 941, 259, 22), Rect2(549, 995, 259, 22)], [Rect2(1154, 941, 259, 22), Rect2(1154, 995, 259, 22)]]
const EMBLEM := Rect2(755, 330, 410, 420)
const LEN := 3.0          # seconds on screen before the fade
const BLUE := Color("#1d3a66")
const BLUE_D := Color("#0d1a33")
const RED := Color("#6e1a1a")
const RED_D := Color("#2e0a0a")
const GOLD := Color("#ffd24a")
const GOLD_D := Color("#8a5a12")
const INK := Color("#1a0d05")

var font: Font
var _halves: Array[Control] = []
var _left := true
var _ended := false
var _vs: Label
var _flash: ColorRect

## f_p / f_e: {"name", "cls", "tex", "lvl", "power"} for the hero and the champion.
func setup(f_p: Dictionary, f_e: Dictionary, fnt: Font) -> void:
	font = fnt
	var vs := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = vs
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(_on_input)
	if ResourceLoader.exists(BG):
		_setup_art(vs, f_p, f_e)
		return
	var bg := ColorRect.new()
	bg.color = Color("#07090e")
	bg.size = vs
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var top_p := maxf(1.0, float(f_p.get("power", 1)))
	var top_e := maxf(1.0, float(f_e.get("power", 1)))
	var pw := maxf(top_p, top_e)
	var lv := maxf(1.0, maxf(float(f_p.get("lvl", 1)), float(f_e.get("lvl", 1))))
	for side in [0, 1]:
		var f: Dictionary = f_p if side == 0 else f_e
		var half := _half(vs, side == 1, f, float(f.get("power", 0)) / pw, float(f.get("lvl", 1)) / lv)
		_halves.append(half)
		add_child(half)
	# the gold seam down the middle, a little slanted
	var seam := _Seam.new()
	seam.size = vs
	seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seam.modulate.a = 0.0
	add_child(seam)
	_vs = Label.new()
	_vs.text = "VS"
	_vs.add_theme_font_override("font", font)
	_vs.add_theme_font_size_override("font_size", int(vs.y * 0.24))
	_vs.add_theme_color_override("font_color", GOLD)
	_vs.add_theme_color_override("font_outline_color", INK)
	_vs.add_theme_constant_override("outline_size", 14)
	_vs.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_vs.add_theme_constant_override("shadow_offset_y", 6)
	_vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_vs.size = Vector2(vs.x * 0.3, vs.y * 0.34)
	_vs.position = Vector2(vs.x * 0.35, vs.y * 0.18)
	_vs.pivot_offset = _vs.size * 0.5
	_vs.modulate.a = 0.0
	_vs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_vs)
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.95, 0.75, 0.0)
	_flash.size = vs
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	# the timeline: halves slam in, flash, VS pops, meters fill, hold, fade
	var tw := create_tween()
	tw.set_parallel(true)
	for i in _halves.size():
		var h := _halves[i]
		h.position.x = -vs.x * 0.6 if i == 0 else vs.x * 0.6
		tw.tween_property(h, "position:x", 0.0, 0.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		Sfx.play("crit")
		_flash.color.a = 0.8
		_shake(10.0))
	tw.chain().set_parallel(true)
	tw.tween_property(_flash, "color:a", 0.0, 0.35)
	tw.tween_property(seam, "modulate:a", 1.0, 0.15)
	_vs.scale = Vector2(2.6, 2.6)
	tw.tween_property(_vs, "scale", Vector2.ONE, 0.3).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_vs, "modulate:a", 1.0, 0.12).set_delay(0.08)
	for h in _halves:
		for bar in h.get_meta("bars", []):
			var b: ColorRect = bar
			var full := b.size.x
			var edge := b.position.x + full   # right-side bars keep their right edge
			var from_right: bool = b.has_meta("right")
			b.size.x = 0.0
			if from_right:
				b.position.x = edge
			tw.tween_method(func(k: float):
				b.size.x = full * k
				if from_right:
					b.position.x = edge - full * k, 0.0, 1.0, 0.6).set_delay(0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var card: Control = h.get_meta("card")
		tw.tween_property(card, "modulate:a", 1.0, 0.25).set_delay(0.2)
	tw.chain().tween_property(_vs, "scale", Vector2(1.08, 1.08), 0.18)
	tw.chain().tween_property(_vs, "scale", Vector2.ONE, 0.22)
	tw.chain().tween_interval(LEN - 1.2)
	tw.chain().tween_callback(_finish)

## Yahya's art: the picture fills the height, a dimmed stretched copy fills the
## sides; names on the plates, Power and Level filling the two gold meters.
func _setup_art(vs: Vector2, f_p: Dictionary, f_e: Dictionary) -> void:
	var tex: Texture2D = load(BG)
	var k := vs.y / ART.y
	var off := Vector2((vs.x - ART.x * k) * 0.5, 0)
	var A := func(r: Rect2) -> Rect2:
		return Rect2(off + r.position * k, r.size * k)
	var back := _pic(tex, Rect2(Vector2.ZERO, vs))
	back.modulate = Color(0.8, 0.8, 0.82)
	var stage := Control.new()   # everything that zooms in together
	stage.size = vs
	stage.pivot_offset = vs * 0.5
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stage)
	back.reparent(stage)
	_pic(tex, A.call(Rect2(Vector2.ZERO, ART))).reparent(stage)
	# the fighters stand at the outer sides, in front of the art, behind the plates
	var figs: Array[Control] = []
	for side in [0, 1]:
		var f: Dictionary = f_p if side == 0 else f_e
		var t: Texture2D = f.get("tex")
		var r := TextureRect.new()
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if t != null:
			r.texture = t
			r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			r.stretch_mode = TextureRect.STRETCH_SCALE
			var left_edge := off.x + 440.0 * k   # the hero's plate starts here
			var asp := float(t.get_width()) / float(t.get_height())
			# narrow (16:9) screens: a little smaller so the fighter stays whole
			var ph := minf(vs.y * 0.9, (left_edge + 120.0) / asp)
			var pw := ph * asp
			r.size = Vector2(pw, ph)
			r.flip_h = side == 1
			var cx := maxf(pw * 0.5 - 6.0, minf(vs.x * 0.15, left_edge - pw * 0.38))
			if side == 1:
				cx = vs.x - cx
			r.position = Vector2(cx - pw * 0.5, vs.y - ph)
		add_child(r)
		figs.append(r)
	# names, classes and the two meters on each side
	var pwm := maxf(1.0, maxf(float(f_p.get("power", 1)), float(f_e.get("power", 1))))
	var lvm := maxf(1.0, maxf(float(f_p.get("lvl", 1)), float(f_e.get("lvl", 1))))
	var layer := Control.new()
	layer.size = vs
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.modulate.a = 0.0
	var fills: Array = []
	for side in [0, 1]:
		var f: Dictionary = f_p if side == 0 else f_e
		var pr: Rect2 = A.call(PLATE[side])
		var nfs := int(clampf(pr.size.y * 0.62, 14.0, 30.0))
		var nm := String(f.get("name", ""))
		while nfs > 12 and font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > pr.size.x - 12.0:
			nfs -= 1
		var nl := _label(nm, nfs, Color("#fff1cf"), HORIZONTAL_ALIGNMENT_CENTER)
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		nl.position = pr.position
		nl.size = pr.size
		layer.add_child(nl)
		var cfs := int(clampf(pr.size.y * 0.5, 13.0, 22.0))
		var cl := _label(String(f.get("cls_name", "")).to_upper(), cfs, Color("#cfe6ff") if side == 0 else Color("#ffd9c0"), HORIZONTAL_ALIGNMENT_CENTER)
		cl.position = Vector2(pr.position.x, pr.position.y - pr.size.y * 1.15)
		cl.size = Vector2(pr.size.x, pr.size.y * 0.7)
		layer.add_child(cl)
		var rows := [[float(f.get("power", 0)) / pwm, "POWER %d" % int(f.get("power", 0)), Color("#f2b03a"), Color("#ffe08a")],
			[float(f.get("lvl", 1)) / lvm, "LEVEL %d" % int(f.get("lvl", 1)), Color("#4fb3ff"), Color("#bfe6ff")]]
		for i in 2:
			var br: Rect2 = A.call(BARS[side][i])
			var row: Array = rows[i]
			var full := br.size.x * clampf(float(row[0]), 0.06, 1.0)
			var fill := ColorRect.new()
			fill.color = row[2]
			fill.size = Vector2(0.0, br.size.y)
			fill.position = br.position if side == 0 else Vector2(br.end.x, br.position.y)
			fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stage.add_child(fill)
			var shine := ColorRect.new()
			shine.color = row[3]
			shine.size = Vector2(0.0, maxf(2.0, br.size.y * 0.25))
			shine.position = fill.position
			shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stage.add_child(shine)
			fills.append([fill, shine, full, side == 1, br])
			var vl := _label(String(row[1]), int(clampf(br.size.y * 1.15, 12.0, 18.0)), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
			vl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			vl.position = br.position + Vector2(0, -4)
			vl.size = br.size + Vector2(0, 8)
			layer.add_child(vl)
	add_child(layer)
	# the emblem again, on top, so it can pop
	var at := AtlasTexture.new()
	at.atlas = tex
	var tk := float(tex.get_width()) / ART.x
	at.region = Rect2(EMBLEM.position * tk, EMBLEM.size * tk)
	var em := _pic(at, A.call(EMBLEM))
	em.pivot_offset = em.size * 0.5
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.95, 0.75, 0.0)
	_flash.size = vs
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	# the timeline: art zooms in, flash, fighters slide in, emblem pops, meters fill, hold, fade
	var tw := create_tween()
	tw.set_parallel(true)
	stage.scale = Vector2(1.15, 1.15)
	stage.modulate.a = 0.0
	em.modulate.a = 0.0
	tw.tween_property(stage, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tw.tween_property(stage, "modulate:a", 1.0, 0.18)
	tw.chain().tween_callback(func():
		Sfx.play("crit")
		_flash.color.a = 0.8
		_shake(10.0))
	tw.chain().set_parallel(true)
	tw.tween_property(_flash, "color:a", 0.0, 0.35)
	for i in figs.size():
		var fg := figs[i]
		var x0 := fg.position.x
		fg.position.x += -vs.x * 0.3 if i == 0 else vs.x * 0.3
		fg.modulate.a = 0.0
		tw.tween_property(fg, "position:x", x0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(fg, "modulate:a", 1.0, 0.15)
	em.scale = Vector2(1.8, 1.8)
	tw.tween_property(em, "modulate:a", 1.0, 0.1)
	tw.tween_property(em, "scale", Vector2.ONE, 0.3).set_delay(0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(layer, "modulate:a", 1.0, 0.25).set_delay(0.2)
	for fl in fills:
		var fill: ColorRect = fl[0]
		var shine: ColorRect = fl[1]
		var full: float = fl[2]
		var right: bool = fl[3]
		var br: Rect2 = fl[4]
		tw.tween_method(func(q: float):
			var wq := full * q
			fill.size.x = wq
			shine.size.x = wq
			if right:
				fill.position.x = br.end.x - wq
				shine.position.x = fill.position.x, 0.0, 1.0, 0.6).set_delay(0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(em, "scale", Vector2(1.06, 1.06), 0.18)
	tw.chain().tween_property(em, "scale", Vector2.ONE, 0.22)
	tw.chain().tween_interval(LEN - 1.2)
	tw.chain().tween_callback(_finish)

func _pic(t: Texture2D, r: Rect2) -> TextureRect:
	var p := TextureRect.new()
	p.texture = t
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_SCALE
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	return p

func _on_input(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
		_finish()

func _finish() -> void:
	if _ended:
		return
	_ended = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func():
		done.emit()
		queue_free())

## One side: colour panel, the fighter's picture, the info card.
func _half(vs: Vector2, right: bool, f: Dictionary, pw_k: float, lv_k: float) -> Control:
	var h := Control.new()
	h.size = vs
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := _Panel.new()
	panel.right = right
	panel.size = vs
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(panel)
	# the fighter, standing at the outer side, feet on the bottom edge
	var tex: Texture2D = f.get("tex")
	if tex != null:
		var r := TextureRect.new()
		r.texture = tex
		r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var ph := vs.y * 0.92
		var pwid := ph * float(tex.get_width()) / float(tex.get_height())
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_SCALE
		r.size = Vector2(pwid, ph)
		r.flip_h = right
		var cx := vs.x * (0.82 if right else 0.18)
		r.position = Vector2(cx - pwid * 0.5, vs.y - ph + vs.y * 0.02)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(r)
	# the card: name, class, Power and Level meters, on the inner side
	var cw := vs.x * 0.17
	var card := Control.new()
	card.size = Vector2(cw, vs.y * 0.4)
	card.position = Vector2(vs.x * 0.71 - cw if right else vs.x * 0.29, vs.y * 0.6)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.modulate.a = 0.0
	h.add_child(card)
	h.set_meta("card", card)
	var al := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	var fs := int(clampf(vs.y * 0.055, 20.0, 34.0))
	# long names shrink to fit the card instead of being cut
	var nfs := fs
	while nfs > 14 and font.get_string_size(String(f.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x > cw:
		nfs -= 1
	var nm := _label(String(f.get("name", "")), nfs, Color("#fff1cf"), al)
	nm.size = Vector2(cw, fs * 1.3)
	nm.clip_text = true
	card.add_child(nm)
	var cl := _label(String(f.get("cls_name", "")).to_upper(), int(fs * 0.55), Color("#cfe6ff") if not right else Color("#ffd9c0"), al)
	cl.position.y = fs * 1.25
	cl.size = Vector2(cw, fs * 0.8)
	card.add_child(cl)
	var bars: Array = []
	var y := fs * 2.25
	for row in [["POWER", str(int(f.get("power", 0))), pw_k, Color("#f2b03a"), Color("#ffe08a")],
			["LEVEL", str(int(f.get("lvl", 1))), lv_k, Color("#4fb3ff"), Color("#bfe6ff")]]:
		# "POWER  534" / "LEVEL  Lv 12": the tag dim, the number bright
		var tag := _label("", int(fs * 0.62), Color.WHITE, al)
		tag.text = "%s  %s" % [row[0], row[1]] if not right else "%s  %s" % [row[1], row[0]]
		tag.position.y = y
		tag.size = Vector2(cw, fs * 0.8)
		card.add_child(tag)
		y += fs * 0.78
		var bh := maxf(8.0, fs * 0.36)
		var frame := ColorRect.new()
		frame.color = GOLD_D
		frame.size = Vector2(cw, bh + 4)
		frame.position = Vector2(0, y)
		card.add_child(frame)
		var well := ColorRect.new()
		well.color = Color("#120c08")
		well.size = Vector2(cw - 4, bh)
		well.position = Vector2(2, 2)
		frame.add_child(well)
		var bw := (cw - 4) * clampf(float(row[2]), 0.06, 1.0)
		var fill := ColorRect.new()
		fill.color = row[3]
		fill.size = Vector2(bw, bh)
		# the champion's bar fills from the right, towards the middle
		fill.position = Vector2((cw - 4) - bw if right else 0.0, 0)
		well.add_child(fill)
		var shine := ColorRect.new()
		shine.color = row[4]
		shine.size = Vector2(bw, maxf(2.0, bh * 0.3))
		shine.position = fill.position
		well.add_child(shine)
		if right:
			fill.set_meta("right", true)
			shine.set_meta("right", true)
		bars.append(fill)
		bars.append(shine)
		y += bh + fs * 0.55
	h.set_meta("bars", bars)
	return h

func _label(txt: String, fs: int, col: Color, al: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", maxi(4, int(fs * 0.25)))
	l.horizontal_alignment = al
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _shake(amt: float) -> void:
	var tw := create_tween()
	for i in 6:
		var a := amt * (1.0 - i / 6.0)
		tw.tween_property(self, "position", Vector2(randf_range(-a, a), randf_range(-a, a)), 0.03)
	tw.tween_property(self, "position", Vector2.ZERO, 0.03)

## A colour half cut by the slanted seam, with soft light rays.
class _Panel extends Control:
	var right := false
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var top := w * 0.53
		var bot := w * 0.47
		var a := PackedVector2Array([Vector2(top, 0), Vector2(w, 0), Vector2(w, h), Vector2(bot, h)]) if right \
			else PackedVector2Array([Vector2(0, 0), Vector2(top, 0), Vector2(bot, h), Vector2(0, h)])
		var c0: Color = RED if right else BLUE
		var c1: Color = RED_D if right else BLUE_D
		var cols := PackedColorArray([c0, c1, c1, c0]) if right else PackedColorArray([c1, c0, c0, c1])
		draw_polygon(a, cols)
		# light rays fanning from behind the fighter
		var o := Vector2(w * (0.82 if right else 0.18), h * 0.45)
		for i in 7:
			var ang := -PI * 0.5 + (i - 3) * 0.32
			var d := Vector2(cos(ang), sin(ang))
			var s := Vector2(-d.y, d.x) * 0.06
			draw_colored_polygon(PackedVector2Array([o, o + (d + s) * w, o + (d - s) * w]), Color(1, 1, 1, 0.045))
		# a dark floor band under the feet
		draw_rect(Rect2(0, h * 0.94, w, h * 0.06), Color(0, 0, 0, 0.35))

class _Seam extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var a := Vector2(w * 0.53, 0)
		var b := Vector2(w * 0.47, h)
		draw_line(a, b, GOLD_D, 10.0)
		draw_line(a, b, GOLD, 5.0)
		draw_line(a + Vector2(-1, 0), b + Vector2(-1, 0), Color("#fff6c8"), 1.5)
