## Button animation library (autoload "ButtonFx").
## Every BaseButton that enters the tree is hooked automatically and gets the
## default press effect. A button can choose its own effects with metadata:
##   b.set_meta("fx", "coins")      # tap effect (see TAP)
##   b.set_meta("fx_idle", "glow")  # looping effect (see IDLE)
##   b.set_meta("fx_in", "popin")   # entrance effect when it appears (see ENTER)
## or with the helper ButtonFx.style(b, "coins", "glow", "popin").
## Numbers match the button gallery so picks map 1:1.
extends Node

const TAP := {1: "squash", 2: "jelly", 3: "pop", 4: "sink", 5: "shine", 7: "ripple", 8: "shake",
	9: "coins", 10: "stars", 11: "flash", 12: "wiggle", 16: "ring", 17: "stamp", 22: "flip",
	25: "slash", 27: "lift", 30: "roll", 32: "spring", 33: "dip"}
const IDLE := {6: "glow", 13: "beat", 14: "bob", 15: "border", 18: "flicker", 23: "rainbow",
	26: "embers", 28: "sparkle", 31: "breathe"}
const ENTER := {19: "slide", 20: "popin", 21: "drop", 34: "bounce", 35: "rise"}
# Not built in the game: 24 charge-up (would change how Heavy is played) and
# 29 light-follow (needs a pointer hovering, not useful on phones).

var default_tap := "squash"
## While this control (the window overlay) is showing, idle effects of buttons
## hidden behind it are not drawn.
var modal: Control = null
var enabled := true

var layer: CanvasLayer
var ov: Control
var parts: Array = []      # {p, v, c, l, m, s, g}
var draws: Array = []      # short overlay effects {kind, b, t0, d, c}
var idlers: Array = []     # buttons with a looping effect
var t := 0.0
var spawn_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	ov = Control.new()
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.draw.connect(_draw_ov)
	layer.add_child(ov)
	get_tree().node_added.connect(_on_node)

## Choose effects for one button. Empty strings keep the current choice.
func style(b: BaseButton, tap: String = "", idle: String = "", enter: String = "") -> BaseButton:
	if tap != "":
		b.set_meta("fx", tap)
	if idle != "":
		b.set_meta("fx_idle", idle)
		if not idlers.has(b):
			idlers.append(b)
	if enter != "":
		b.set_meta("fx_in", enter)
	return b

func _on_node(n: Node) -> void:
	if not (n is BaseButton) or n.has_meta("fx_hooked"):
		return
	var b: BaseButton = n
	b.set_meta("fx_hooked", true)
	b.resized.connect(func(): b.pivot_offset = b.size * 0.5)
	b.button_down.connect(_down.bind(b))
	b.pressed.connect(_tap.bind(b))
	b.button_up.connect(_up.bind(b))
	b.tree_exiting.connect(func(): idlers.erase(b))
	# 8: a tap on a locked button shakes it ("no")
	b.gui_input.connect(func(ev: InputEvent):
		if b.disabled and enabled and ev is InputEventMouseButton and ev.pressed:
			shake(b))
	# entrance and idle choices are usually set right after creation
	_after_setup.call_deferred(b)

func _after_setup(o: Variant) -> void:
	# buttons are often freed again before the deferred call (menus rebuild)
	if not is_instance_valid(o):
		return
	var b: BaseButton = o
	if not b.is_inside_tree():
		return
	b.pivot_offset = b.size * 0.5
	if not b.has_meta("fx") and b is Button:
		var auto := auto_fx((b as Button).text)
		if auto != "":
			b.set_meta("fx", auto)
	if b.has_meta("fx_idle") and not idlers.has(b):
		idlers.append(b)
	if enabled and b.has_meta("fx_in"):
		enter(b, String(b.get_meta("fx_in")))

## Pick a tap effect from what the button says, so every menu gets fitting
## animations without each screen choosing them.
const AUTO := [
	["CLAIM", "coins"], ["SELL", "coins"], ["BUY", "shine"], ["FORGE", "stamp"],
	["EQUIP", "flash"], ["KEEP", "pop"], ["SOCKET", "stars"], ["COMBINE", "stars"],
	["LEARN", "stars"], ["WATCH AD", "jelly"], ["CHALLENGE", "slash"], ["FIGHT", "slash"],
	["ARENA", "slash"], ["CLOSE", "ripple"], ["BACK", "ripple"], ["RETURN", "ripple"],
	["RESET", "wiggle"], ["COPY", "flash"], ["NEW GAME", "stamp"], ["CONTINUE", "pop"],
	["CARRY", "flash"], ["TRAIN", "stamp"], ["DETAILS", "pop"], ["TAKE", "shine"], ["MASTERED", "stars"],
]

func auto_fx(text: String) -> String:
	var u := text.to_upper()
	for a in AUTO:
		if u.begins_with(a[0]) or u.contains(" " + a[0]):
			return a[1]
	return ""

# ---------------- helpers ----------------
func _rect(c: Control) -> Rect2:
	var tr := c.get_global_transform_with_canvas()
	return Rect2(tr.origin, c.size * tr.get_scale())

func _tw(b: Control) -> Tween:
	if b.has_meta("fx_tw"):
		var old: Tween = b.get_meta("fx_tw")
		if old and old.is_valid():
			old.kill()
	var tw := b.create_tween()
	b.set_meta("fx_tw", tw)
	return tw

func _scale_keys(b: Control, keys: Array, total: float) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := _tw(b)
	var step := total / keys.size()
	for k in keys:
		tw.tween_property(b, "scale", k, step).set_trans(Tween.TRANS_SINE)
	tw.tween_property(b, "scale", Vector2.ONE, step)

func burst(b: Control, cols: Array, n: int, kind: String = "star") -> void:
	var r := _rect(b)
	var c := r.get_center()
	for i in n:
		var a := TAU * i / n + randf() * 0.5
		var v := randf_range(2.2, 4.0)
		parts.append({"p": c, "v": Vector2(cos(a), sin(a)) * v, "c": cols[i % cols.size()],
			"l": 1.0, "m": randf_range(0.6, 0.9), "s": 5.0 if kind == "coin" else 4.0,
			"g": 0.18 if kind == "coin" else 0.04, "k": kind})

# ---------------- press / tap ----------------
func _down(b: BaseButton) -> void:
	if not enabled or b.disabled:
		return
	var fx := String(b.get_meta("fx", default_tap))
	if fx == "none":
		return
	if fx == "sink":
		_tw(b).tween_property(b, "scale", Vector2(1.0, 0.92), 0.06)
	elif fx == "dip":
		_tw(b).tween_property(b, "scale", Vector2(0.97, 0.95), 0.06)
	elif fx == "lift":
		_tw(b).tween_property(b, "scale", Vector2(1.06, 1.06), 0.12)
	else:
		_tw(b).tween_property(b, "scale", Vector2(0.9, 0.86), 0.06)

func _up(b: BaseButton) -> void:
	if not b.is_hovered() or b.disabled:
		_tw(b).tween_property(b, "scale", Vector2.ONE, 0.12)

func _tap(b: BaseButton) -> void:
	if not enabled:
		return
	tap(b, String(b.get_meta("fx", default_tap)))

## Play a tap effect by name (or call shake(b) for a refused action).
func tap(b: Control, fx: String) -> void:
	match fx:
		"squash":
			_scale_keys(b, [Vector2(0.88, 0.84), Vector2(1.06, 1.06)], 0.24)
		"jelly":
			_scale_keys(b, [Vector2(1.25, 0.75), Vector2(0.8, 1.2), Vector2(1.12, 0.9), Vector2(0.96, 1.04)], 0.5)
		"pop":
			_scale_keys(b, [Vector2(1.22, 1.22), Vector2(0.95, 0.95)], 0.28)
		"sink":
			_scale_keys(b, [Vector2(1.0, 0.92)], 0.16)
		"shine":
			_scale_keys(b, [Vector2(0.95, 0.95)], 0.12)
			draws.append({"k": "shine", "b": b, "t0": t, "d": 0.5})
		"ripple":
			_scale_keys(b, [Vector2(0.96, 0.96)], 0.12)
			draws.append({"k": "ripple", "b": b, "t0": t, "d": 0.5})
		"shake":
			shake(b)
		"coins":
			_scale_keys(b, [Vector2(0.88, 0.84), Vector2(1.06, 1.06)], 0.24)
			burst(b, [Color("#ffd23f"), Color("#ffb000"), Color("#fff1a8")], 16, "coin")
		"stars":
			_scale_keys(b, [Vector2(1.22, 1.22), Vector2(0.95, 0.95)], 0.28)
			burst(b, [Color("#c4b5fd"), Color("#ffd23f"), Color.WHITE, Color("#7dd3fc")], 18)
		"flash":
			var tw := b.create_tween()
			tw.tween_property(b, "modulate", Color(2.6, 2.6, 2.6), 0.08)
			tw.tween_property(b, "modulate", Color.WHITE, 0.18)
		"wiggle":
			var tw2 := _tw(b)
			for d in [-8, 8, -6, 6, 0]:
				tw2.tween_property(b, "rotation_degrees", d, 0.08)
		"ring":
			_scale_keys(b, [Vector2(0.88, 0.84), Vector2(1.06, 1.06)], 0.24)
			draws.append({"k": "ring", "b": b, "t0": t, "d": 0.45})
		"stamp":
			b.scale = Vector2(1.35, 1.35)
			b.rotation_degrees = -4
			var tw3 := _tw(b)
			tw3.set_parallel(true)
			tw3.tween_property(b, "scale", Vector2(0.94, 0.94), 0.2).set_ease(Tween.EASE_IN)
			tw3.tween_property(b, "rotation_degrees", 0.0, 0.2)
			tw3.chain().tween_property(b, "scale", Vector2.ONE, 0.1)
			tw3.tween_callback(func(): burst(b, [Color("#8a7a64"), Color("#b9a98f")], 12, "dust"))
		"flip":
			var tw4 := _tw(b)
			tw4.tween_property(b, "scale", Vector2(1, 0), 0.14)
			tw4.tween_property(b, "scale", Vector2.ONE, 0.14)
		"slash":
			shake(b)
			draws.append({"k": "slash", "b": b, "t0": t, "d": 0.28})
		"lift":
			_scale_keys(b, [Vector2(1.08, 1.08)], 0.4)
		"spring":
			# 32: springy squash, overshoot and settle
			_scale_keys(b, [Vector2(1.14, 0.84), Vector2(0.92, 1.1), Vector2(1.05, 0.96), Vector2(0.99, 1.01)], 0.42)
		"dip":
			# 33: light press dip, nothing else
			_scale_keys(b, [Vector2(0.97, 0.95)], 0.14)
		"roll":
			_scale_keys(b, [Vector2(1.22, 1.22), Vector2(0.95, 0.95)], 0.28)
			burst(b, [Color("#ffd23f")], 8, "coin")

func shake(b: Control) -> void:
	var x0 := b.position.x
	var tw := _tw(b)
	for d in [-10, 10, -8, 8, -4, 4, 0]:
		tw.tween_property(b, "position:x", x0 + d, 0.05)

## 30: count a button's number up (the gold pill when gold comes in).
func roll_button(b: Button, from: int, to: int, fmt: Callable) -> void:
	tap(b, "roll")
	var tw := b.create_tween()
	tw.tween_method(func(v: float): b.text = fmt.call(int(v)), float(from), float(to), 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

## Count a label's number up to `to` (gold, power).
func roll_label(l: Label, from: int, to: int, prefix: String = "") -> void:
	var tw := l.create_tween()
	tw.tween_method(func(v: float): l.text = prefix + str(int(v)), float(from), float(to), 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

# ---------------- entrance ----------------
func enter(b: Control, fx: String, delay: float = 0.0) -> void:
	b.pivot_offset = b.size * 0.5
	var tw := _tw(b)
	if delay > 0.0:
		tw.tween_interval(delay)
	match fx:
		"popin":
			b.scale = Vector2.ZERO
			tw.tween_property(b, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"slide":
			b.modulate.a = 0.0
			var x0 := b.position.x
			b.position.x = x0 - 240
			tw.set_parallel(true)
			tw.tween_property(b, "position:x", x0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(b, "modulate:a", 1.0, 0.25)
		"slide_r":
			b.modulate.a = 0.0
			var xr := b.position.x
			b.position.x = xr + 240
			tw.set_parallel(true)
			tw.tween_property(b, "position:x", xr, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(b, "modulate:a", 1.0, 0.25)
		"bounce":
			# 34: small bounce-in when the window opens
			b.scale = Vector2(0.6, 0.6)
			b.modulate.a = 0.0
			tw.set_parallel(true)
			tw.tween_property(b, "modulate:a", 1.0, 0.15)
			tw.tween_property(b, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		"rise":
			# 35: soft fade-in while floating up a little (no fall)
			var yr := b.position.y
			b.position.y = yr + 16
			b.modulate.a = 0.0
			tw.set_parallel(true)
			tw.tween_property(b, "position:y", yr, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(b, "modulate:a", 1.0, 0.3)
		"drop":
			var y0 := b.position.y
			b.position.y = y0 - 140
			tw.tween_property(b, "position:y", y0, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

## Entrance for every button under `root`, one after another.
func enter_all(root: Node, fx: String, step: float = 0.05) -> void:
	var i := 0
	for n in root.find_children("*", "BaseButton", true, false):
		# a button's own entrance (fx_in) wins over the window's
		enter(n as Control, String(n.get_meta("fx_in", fx)), i * step)
		i += 1

# ---------------- loop ----------------
func _process(delta: float) -> void:
	t += delta
	spawn_t += delta
	var spawn := spawn_t > 0.26
	if spawn:
		spawn_t = 0.0
	for b in idlers.duplicate():
		if not is_instance_valid(b):
			idlers.erase(b)
			continue
		var c: Control = b
		if not c.is_visible_in_tree() or _covered(c):
			continue
		match String(c.get_meta("fx_idle", "")):
			"beat":
				var k := fmod(t, 1.3) / 1.3
				var s := 1.0 + (0.08 * sin(k * TAU * 2.5) if k < 0.4 else 0.0)
				if not _busy(c):
					c.scale = Vector2(s, s)
			"breathe":
				# 31: slow breathing 1.0..1.04 and a soft shine sweep every 2.5 s
				if not _busy(c):
					var s3 := 1.02 + 0.02 * sin(t * TAU / 2.2)
					c.scale = Vector2(s3, s3)
				var last := float(c.get_meta("fx_shine_t", -9.0))
				if t - last >= 2.5:
					c.set_meta("fx_shine_t", t)
					draws.append({"k": "soft_shine", "b": c, "t0": t, "d": 0.9})
			"bob":
				if not _busy(c):
					var s2 := 1.0 + 0.035 * sin(t * 3.5)
					c.scale = Vector2(s2, s2)
			"flicker":
				var f := fmod(t, 3.0)
				c.self_modulate.a = 0.4 if (f > 0.6 and f < 0.66) or (f > 0.7 and f < 0.74) or (f > 1.7 and f < 1.76) else 1.0
			"embers":
				if spawn and randf() < 0.9:
					var r := _rect(c)
					var col: Color = [Color("#ff8a3d"), Color("#ffd23f"), Color("#ff4b2b")].pick_random()
					parts.append({"p": Vector2(r.position.x + randf() * r.size.x, r.position.y + r.size.y * 0.6),
						"v": Vector2(randf_range(-0.3, 0.3), -1.0), "c": col, "l": 1.0, "m": 1.4, "s": 3.0, "g": 0.0, "k": "ember"})
			"sparkle":
				if spawn:
					var r2 := _rect(c)
					parts.append({"p": r2.position + Vector2(randf() * r2.size.x, randf() * r2.size.y),
						"v": Vector2.ZERO, "c": Color.WHITE, "l": 1.0, "m": 0.8, "s": 6.0, "g": 0.0, "k": "twinkle"})
	for p in parts:
		p["p"] = p["p"] + p["v"]
		p["v"] = p["v"] * 0.96 + Vector2(0, p["g"])
		p["l"] = p["l"] - delta / p["m"]
	parts = parts.filter(func(p): return p["l"] > 0.0)
	draws = draws.filter(func(d): return t - d["t0"] < d["d"] and is_instance_valid(d["b"]))
	ov.queue_redraw()

func _covered(c: Control) -> bool:
	return modal != null and is_instance_valid(modal) and modal.is_visible_in_tree() and not modal.is_ancestor_of(c)

func _busy(c: Control) -> bool:
	if not c.has_meta("fx_tw"):
		return false
	var tw: Tween = c.get_meta("fx_tw")
	return tw != null and tw.is_valid() and tw.is_running()

func _draw_ov() -> void:
	# looping outlines
	for b in idlers:
		if not is_instance_valid(b) or not (b as Control).is_visible_in_tree() or _covered(b):
			continue
		var c: Control = b
		# no outline while the button is still fading/bouncing in
		if c.modulate.a < 0.95 or c.scale.x < 0.95:
			continue
		var r := _rect(c).grow(3)
		match String(c.get_meta("fx_idle", "")):
			"glow":
				var a := 0.35 + 0.3 * sin(t * 4.0)
				ov.draw_style_box(_outline(Color(1, 0.85, 0.3, a), 2, 12.0 + 8.0 * a), r)
			"rainbow":
				var col := Color.from_hsv(fmod(t * 0.4, 1.0), 0.8, 1.0)
				ov.draw_style_box(_outline(col, 3, 6.0), r)
			"border":
				var per := 2.0 * (r.size.x + r.size.y)
				var d := fmod(t * 260.0, per)
				for j in 10:
					ov.draw_rect(Rect2(_perim(r, fmod(d - j * 4.0 + per, per)) - Vector2(2, 2), Vector2(4, 4)), Color(1, 1, 1, 1.0 - j / 10.0))
	# short effects
	for d in draws:
		var k: float = (t - d["t0"]) / d["d"]
		var r2 := _rect(d["b"])
		match d["k"]:
			"shine":
				var x := r2.position.x - 20 + (r2.size.x + 40) * k
				ov.draw_colored_polygon(PackedVector2Array([Vector2(x, r2.position.y), Vector2(x + 16, r2.position.y),
					Vector2(x + 4, r2.end.y), Vector2(x - 12, r2.end.y)]), Color(1, 1, 1, 0.45))
			"soft_shine":
				# 31: a wide soft band, clipped to the button so nothing spills out
				var xs := r2.position.x - 30 + (r2.size.x + 60) * k
				var rb := r2.grow(-3)
				var box := PackedVector2Array([rb.position, Vector2(rb.end.x, rb.position.y), rb.end, Vector2(rb.position.x, rb.end.y)])
				for band in [[26.0, 0.12], [12.0, 0.22]]:
					var w: float = band[0]
					var poly := PackedVector2Array([Vector2(xs - w * 0.5 + 8, r2.position.y), Vector2(xs + w * 0.5 + 8, r2.position.y),
						Vector2(xs + w * 0.5 - 8, r2.end.y), Vector2(xs - w * 0.5 - 8, r2.end.y)])
					for cp in Geometry2D.intersect_polygons(poly, box):
						ov.draw_colored_polygon(cp, Color(1, 1, 1, band[1]))
			"ripple":
				ov.draw_circle(r2.get_center(), r2.size.x * 0.7 * k, Color(1, 1, 1, 0.35 * (1.0 - k)))
			"ring":
				var g := r2.grow(r2.size.y * 0.7 * k)
				ov.draw_style_box(_outline(Color(0.3, 0.9, 0.75, 1.0 - k), 3, 0.0), g)
			"slash":
				var a2 := r2.position + Vector2(-10, r2.size.y * 0.85)
				var b2 := r2.end + Vector2(10, -r2.size.y * 0.85)
				var s0 := clampf(k * 2.0 - 1.0, 0.0, 1.0)
				var s1 := clampf(k * 2.0, 0.0, 1.0)
				ov.draw_line(a2.lerp(b2, s0), a2.lerp(b2, s1), Color.WHITE, 4.0)
	# particles
	for p in parts:
		var col2: Color = p["c"]
		col2.a = clampf(p["l"], 0.0, 1.0)
		var s: float = p["s"]
		if p["k"] == "twinkle":
			var q: float = sin(p["l"] * PI) * s
			ov.draw_rect(Rect2(p["p"] - Vector2(q * 0.5, 0.5), Vector2(q, 1)), col2)
			ov.draw_rect(Rect2(p["p"] - Vector2(0.5, q * 0.5), Vector2(1, q)), col2)
		else:
			ov.draw_rect(Rect2(p["p"] - Vector2(s, s) * 0.5, Vector2(s, s)), col2)

var _ob := StyleBoxFlat.new()

func _outline(col: Color, w: int, glow: float) -> StyleBoxFlat:
	_ob.draw_center = false
	_ob.set_corner_radius_all(16)
	_ob.set_border_width_all(w)
	_ob.border_color = col
	_ob.shadow_color = Color(col, col.a * 0.6)
	_ob.shadow_size = int(glow)
	return _ob

func _perim(r: Rect2, d: float) -> Vector2:
	if d < r.size.x:
		return r.position + Vector2(d, 0)
	d -= r.size.x
	if d < r.size.y:
		return Vector2(r.end.x, r.position.y + d)
	d -= r.size.y
	if d < r.size.x:
		return Vector2(r.end.x - d, r.end.y)
	d -= r.size.x
	return Vector2(r.position.x, r.end.y - d)
