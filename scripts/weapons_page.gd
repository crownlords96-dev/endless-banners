extends "res://scripts/commander_screen.gd"
## The Weapons page, from Yahya's Gemini mockup (Jan 1 2027), in the style of the Commanders
## page and with its helpers and parts (pg_*): each commander's weapon on the left, the chosen
## one over the podium, and on the right its looks and the weapon effects, as plain rows
## without frames (his change). A tap tries a thing on; EQUIP wears it, and TRAIN makes the
## leader's own weapon stronger. Only 3D weapons are shown (Data.OLD_ARMS).

signal smith
signal store            # the shop page that sells looks and effects
signal season           # the Battle Pass, where the two season looks are won

const TABS_W := ["looks", "effects"]
const ROW := 78.0
const VIEW := 232.0                        # the rows' width
## The word for each weapon, by the end of its file's name ("blade" and the rest: by class).
const KINDS := {"saladin_sword": "Saber", "bali_bey_kilij": "Kilij", "musashi_katana": "Katana", "thutmose_iii_khopesh": "Khopesh",
	"sword": "Sword", "blade": "Sword", "mace": "Mace", "axe": "Axe", "spear": "Spear", "trident": "Trident", "bow": "Bow", "ring": "Chakram"}
const PASS_LOOKS := ["north", "kingsgold"]

var pick := {}          # tab -> the row tried on
var rows: VBoxContainer
var scroll: ScrollContainer
var holder: Node3D = null      # the weapon over the podium
var turn: Node3D = null
var world: SubViewport = null
var spin := 0.0
var halo: TextureRect
var box: SubViewportContainer = null
var trying: Control = null     # the commander striking on the podium (TRY)
var try_b: Button = null
const TRY := preload("res://scripts/weapon_try.gd")

func _build() -> void:
	tab = "looks"
	pod = Vector2(0.4725, 0.84)
	super._build()
	bg.texture = _tex(ART + "pg_armory.jpg")
	var sh := Shader.new()
	sh.code = FORGE
	bg.material = ShaderMaterial.new()
	bg.material.shader = sh
	bg.material.set_shader_parameter("flags", _tex(ART + "pg_armory_flags.png"))
	title_pic.position = Vector2(68, 17)
	title_pic.size = Vector2(160, 40)
	title_pic.texture = _tex(ART + "pg_title_weapons.png")
	halo = _glow_pic(Color("#ffc45a"), 0.55)
	halo.position = Vector2(MID_X - 190, 110)
	halo.size = Vector2(380, 340)
	gc.add_child(halo)
	gc.move_child(halo, 0)

## The banners sway and the forge's light breathes.
const FORGE := "shader_type canvas_item;
uniform sampler2D flags : filter_linear;
void fragment() {
	float f = texture(flags, UV).r * smoothstep(0.0, 0.3, UV.y);
	vec2 o = vec2(sin(TIME * 1.1 + UV.y * 9.0 + step(0.5, UV.x) * 2.0), 0.35 * sin(TIME * 0.9 + UV.x * 30.0)) * 0.0045 * f;
	vec3 c = texture(TEXTURE, UV + o).rgb;
	float fire = smoothstep(0.26, 0.0, distance(UV * vec2(1.78, 1.0), vec2(0.7075 * 1.78, 0.575)));
	float k = sin(TIME * 7.0) * 0.4 + sin(TIME * 11.3 + 1.0) * 0.35 + sin(TIME * 3.1) * 0.25;
	COLOR = vec4(c * (1.0 + fire * 0.18 * k), 1.0);
}"

func refresh() -> void:
	for c in list_box.get_children():      # at once, so the new cards can count themselves
		list_box.remove_child(c)
		c.queue_free()
	super.refresh()
	var all := ids()
	_say_in(head_l, "WEAPONS (%d/%d)" % [all.filter(func(i: String) -> bool: return Cmdrs.owned(i)).size(), all.size()])

# ---------------- what belongs to whom ----------------
static func _arm_file(rig: String) -> String:
	var c := Char3D.for_commander(rig)
	return String(Char3D.def(c).get("attach", {}).get("weapon", {}).get("file", "")) if c != "" else ""

## Whose 3D weapon he holds: a leader without a model of his own fights as Saladin, and one
## whose weapon is part of his body (Attila) shows a bow like his.
static func arm_rig(id: String) -> String:
	var rig := rig_of(id)
	if id != Cmdrs.main_id() or _arm_file(rig) != "":
		return rig
	return "foe_saladin" if Char3D.for_commander(rig) == "" else "foe_yi_seong_gye"

func _arm_rig(id: String) -> String:
	return arm_rig(id)

## Only who has a 3D weapon.
func ids() -> Array:
	return super.ids().filter(func(i: String) -> bool: return weapon_file(i) != "")

static func weapon_file(id: String) -> String:
	return _arm_file(arm_rig(id))

static func kind_of(id: String) -> String:
	var f := weapon_file(id).get_file().get_basename()
	if KINDS.has(f):
		return KINDS[f]
	var end := f.get_slice("_", f.get_slice_count("_") - 1)
	if KINDS.has(end):
		return KINDS[end]
	return String({"shooters": "Bow", "spears": "Spear"}.get(cmdr_cls(id), "Sword"))

static func _own_s(nm: String, what: String) -> String:
	return nm + ("' " if nm.to_lower().ends_with("s") else "'s ") + what

## The looks that fit this commander's weapon: the season's two, then his class's finish.
static func looks_of(id: String) -> Array:
	var out := [""]
	for pass_first in [true, false]:
		for k: String in Treasury.WSKINS:
			var c := String(Treasury.WSKINS[k]["cls"])
			if (k in PASS_LOOKS) == pass_first and (c == "all" or c == cmdr_cls(id)):
				out.append(k)
	return out

## The shop names a finish after a class's old weapon ("Gravebloom Lance"); here it dresses his own.
static func look_name(k: String) -> String:
	var n := String(Treasury.WSKINS[k]["n"])
	for w in [" Blade", " Glaive", " Bow", " Lance", " Hammer"]:
		n = n.trim_suffix(w)
	return n

static func has_look(k: String) -> bool:
	return k == "" or Treasury.owns("wsk_" + k)

static func has_fx(k: String) -> bool:
	return k == "" or Treasury.owns("wfx_" + k)

# ---------------- left list ----------------
## One weapon of the list, without a frame (Yahya, Jan 1): over a soft light, a strong golden
## one for the weapon shown now, a cold one and a padlock for a commander not won yet.
func _card(id: String) -> Control:
	var owned := Cmdrs.owned(id)
	var on := id == sel
	var card := Control.new()
	card.custom_minimum_size = Vector2(97, 106)
	var h := _glow_pic(Color("#ffb648") if on else (Color("#a8702a") if owned else Color("#5f6d80")), 0.95 if on else 0.7)
	h.position = Vector2(-4, -4) if on else Vector2(4, 4)
	h.size = Vector2(105, 100) if on else Vector2(89, 84)
	card.add_child(h)
	var w := _weapon_pic(id, Treasury.look_of(id))
	w.position = Vector2(8, 4)
	w.size = Vector2(81, 81)
	if not owned:
		w.modulate = Color(0.5, 0.52, 0.58)
	card.add_child(w)
	if not owned:
		_img(card, "pg_lock.png", Rect2(67, 50, 23, 34))
	elif id == Cmdrs.main_id():
		_img(card, "pg_check.png", Rect2(66, 58, 26, 23))
	_put(card, cmdr_name(id).to_upper(), Rect2(1, 86, 95, 17), 12, Color("#ffe29a") if on else (INK if owned else Color("#a9a5a2")))
	if list_box.get_child_count() >= 2:
		var lt := _line(97)
		lt.position = Vector2(0, -3)
		card.add_child(lt)
	_tap(card, func():
		sel = id
		pick.clear()
		Sfx.play("click")
		refresh())
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	return card

static func _ramp(points: Array, cols: Array) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(points)
	g.colors = PackedColorArray(cols)
	return g

## A soft round light.
func _glow_pic(c: Color, a: float) -> TextureRect:
	var g := GradientTexture2D.new()
	g.gradient = _ramp([0.0, 0.45, 1.0], [Color(c, a), Color(c, a * 0.45), Color(c, 0.0)])
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 128
	g.height = 128
	var t := _pic(g, Vector2.ZERO)
	t.stretch_mode = TextureRect.STRETCH_SCALE
	return t

## A thin golden line, fading at both ends.
func _line(w: float) -> TextureRect:
	var gold := Color(0.77, 0.54, 0.24)
	var g := GradientTexture2D.new()
	g.gradient = _ramp([0.0, 0.3, 0.7, 1.0], [Color(gold, 0), Color(gold, 0.9), Color(gold, 0.9), Color(gold, 0)])
	g.width = 128
	g.height = 1
	var t := _pic(g, Vector2.ZERO)
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.size = Vector2(w, 1.2)
	return t

# ---------------- centre ----------------
func _sign(big: String, small: String) -> void:
	var x := MID_X
	_plate(centre, Rect2(x - 31, 67, 62, 43), "pg_class.png", 43.0 / 128.0, [60, 0, 60, 0])
	_put(centre, small.to_upper(), Rect2(x - 25, 79, 50, 28), 11)
	_plate(centre, Rect2(x - 92, 22, 184, 51), "pg_name.png", 51.0 / 150.0, [60, 0, 60, 0])
	_put(centre, big.to_upper(), Rect2(x - 73, 35, 146, 33), 17, GOLD)

func _fill_stage() -> void:
	for c in stage.get_children() + centre.get_children():
		c.queue_free()
	holder = null
	turn = null
	world = null
	var light := Color("#ffc45a")
	_sign(_own_s(cmdr_name(sel), kind_of(sel)), kind_of(sel))
	var look := String(pick.get("looks", Treasury.look_of(sel)))
	if WeaponLook3D.has(look):
		light = WeaponLook3D.colors(look)["light"]
	var fx := String(pick.get("effects", Treasury.fx_id()))
	if tab == "effects" and fx != "":
		light = Treasury.fx_pal(fx)[1]
		var sw: Control = FX.new()
		sw.setup(fx)
		sw.big = true
		sw.position = Vector2(8, 10)
		sw.size = Vector2(300, 300)
		stage.add_child(sw)
	halo.modulate = light
	box = SubViewportContainer.new()
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.size = Vector2(316, 356)
	stage.add_child(box)
	world = _room()
	box.add_child(world)
	holder = Node3D.new()
	world.add_child(holder)
	turn = Node3D.new()
	holder.add_child(turn)
	var s := _hang(sel, look, holder, turn)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(0.01, s.y * 1.02)
	cam.position = Vector3(0, 0, s.y * 2.0 + 1.0)
	cam.near = 0.01
	cam.far = s.y * 4.0 + 4.0
	world.add_child(cam)
	_process(0.0)
	try_b = _plate_btn(Rect2(MID_X - 42, 474, 84, 30), "TRY", "pg_btn_s.png", "pg_btn_s_p.png", 36, _try, 15)
	try_b.name = "Try"
	centre.add_child(try_b)

# ---------------- TRY: he strikes with it ----------------
const NEAR := 1.5              # how much closer the hall comes
var near := 0.0                # 0 = the page, 1 = the trial
var near_tw: Tween = null

## Everything of the page goes away; only the hall, the commander, the dummy and CANCEL.
func _try() -> void:
	if trying != null:
		return
	Sfx.play("draw")
	for g: Control in [gl, gc, gr]:
		g.visible = false
	trying = Control.new()
	trying.set_anchors_preset(Control.PRESET_FULL_RECT)
	trying.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(trying)
	var t: SubViewportContainer = TRY.new()
	t.name = "Show"
	trying.add_child(t)
	t.setup(Char3D.for_commander(arm_rig(sel)), String(pick.get("looks", Treasury.look_of(sel))),
		String(pick.get("effects", Treasury.fx_id())), _room())
	var b := _plate_btn(Rect2(-60, -48, 120, 36), "CANCEL", "pg_btn_s.png", "pg_btn_s_p.png", 36, _try_end, 16)
	b.name = "Cancel"
	var foot := Control.new()
	foot.name = "Foot"
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(b)
	trying.add_child(foot)
	_come(1.0)

func _try_end() -> void:
	if trying == null:
		return
	trying.queue_free()
	trying = null
	for g: Control in [gl, gc, gr]:
		g.visible = true
	_come(0.0)

func _come(to: float) -> void:
	if near_tw != null:
		near_tw.kill()
	near_tw = create_tween()
	near_tw.tween_method(func(v: float):
		near = v
		_fit(), near, to, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fit()

## In the trial the hall comes closer and its podium moves to the middle of the screen.
func _fit() -> void:
	super._fit()
	if near <= 0.0 and trying == null:
		return
	var sz := size if size.x > 0.0 else get_viewport_rect().size
	var s := gc.scale.x
	var at := (gc.position + Vector2(MID_X, FEET_Y) * s).lerp(Vector2(sz.x * 0.5, sz.y * 0.82), near)
	bg.size *= lerpf(1.0, NEAR, near)
	bg.position = at - bg.size * pod
	if trying != null:
		var t: SubViewportContainer = trying.get_node("Show")
		t.size = sz
		t.layout(at, s)
		var foot: Control = trying.get_node("Foot")
		foot.scale = Vector2(s, s)
		foot.position = Vector2(sz.x * 0.5, sz.y)

# ---------------- the moment it is equipped ----------------
const SHINE := "shader_type canvas_item;
uniform float k = 0.0;
uniform vec3 col = vec3(1.0, 0.85, 0.55);
void fragment() {
	// a band of light runs up the weapon, after one white-hot blink
	float band = smoothstep(0.13, 0.0, abs((1.0 - UV.y) * 0.8 + UV.x * 0.2 - k * 1.5 + 0.25));
	float blink = pow(max(0.0, 1.0 - k * 3.0), 2.0);
	COLOR.rgb += (col * band * 1.3 + vec3(blink * 0.75)) * COLOR.a;
}"

## The iron rings, sparks fly from it and a light runs up the blade.
func _forged() -> void:
	if box == null or not is_instance_valid(box):
		return
	Sfx.play("block")
	WeaponLook3D.flare(holder, 1.2)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SHINE
	m.set_shader_parameter("col", Vector3(halo.modulate.r, halo.modulate.g, halo.modulate.b).lerp(Vector3.ONE, 0.35))
	box.material = m
	box.pivot_offset = box.size * 0.5
	box.scale = Vector2.ONE * 1.1
	var b := box
	var tw := b.create_tween()
	tw.tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float): m.set_shader_parameter("k", v), 0.0, 1.0, 0.75)
	tw.parallel().tween_callback(func(): Sfx.play("draw")).set_delay(0.16)
	tw.tween_callback(func(): b.material = null)
	var p := CPUParticles2D.new()
	p.position = Vector2(158, 190)
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 34
	p.lifetime = 0.7
	p.spread = 180.0
	p.initial_velocity_min = 90.0
	p.initial_velocity_max = 300.0
	p.gravity = Vector2(0, 520)
	p.particle_flag_align_y = true
	var g := GradientTexture2D.new()
	g.width = 3
	g.height = 12
	p.texture = g
	g.gradient = _ramp([0.0, 1.0], [Color.WHITE, Color.WHITE])
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.1
	p.color_ramp = _ramp([0.0, 0.35, 1.0], [Color("#fff6d8"), Color("#ffb648"), Color(1.0, 0.35, 0.08, 0.0)])
	p.material = CanvasItemMaterial.new()
	p.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	stage.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

const FX := preload("res://scripts/slash_pic.gd")
const TILT := -0.42

func _process(dt: float) -> void:
	spin += dt
	var bob := sin(spin * 1.3) * 4.0
	if turn == null or not is_instance_valid(turn):
		return
	# it leans like in the mockup and swings slowly round its own length
	turn.transform.basis = Basis(Vector3.BACK, TILT) * Basis(Vector3.UP, sin(spin * 0.7) * 0.5)
	(world.get_parent() as Control).position.y = bob
	WeaponLook3D.tick(holder, holder, dt)

# ---------------- right panel ----------------
func _fill_right() -> void:
	var keep := scroll.scroll_vertical if is_instance_valid(scroll) and String(scroll.get_meta("tab")) == tab else 0
	for c in right.get_children() + tab_box.get_children():
		c.get_parent().remove_child(c)     # at once: the lesson finds the rows by name
		c.queue_free()
	var x := 668.0
	for t: String in TABS_W:
		var on := t == tab
		var r := Rect2(x, 90, 140, 34) if on else Rect2(x, 97, 130, 26)
		x += r.size.x
		tab_box.add_child(_plate_btn(r, t.to_upper(), "pg_tab_on.png" if on else "pg_tab.png", "pg_tab_on.png", 40, func():
			show_tab(t), 14, Color("#fff3cf") if on else DIM))
	scroll = ScrollContainer.new()
	scroll.set_meta("tab", tab)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.position = Vector2(22, 26)
	scroll.size = Vector2(VIEW, 316)
	right.add_child(scroll)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	scroll.add_child(rows)
	match tab:
		"effects": _fill_effects()
		_: _fill_looks()
	scroll.set_deferred("scroll_vertical", keep)
	right.add_child(_plate_btn(Rect2(168, 349, 84, 32), "SMITH", "pg_btn_s.png", "pg_btn_s_p.png", 36, func(): smith.emit(), 14))

func show_tab(t: String) -> void:
	tab = t
	_fill_stage()
	_fill_right()

## The big button, lower left. dim = it only says how things stand.
func _act(t: String, cb: Callable, dim := false) -> void:
	var b := _plate_btn(Rect2(24, 349, 136, 32), t, "pg_btn_s.png" if dim else "pg_btn.png", "pg_btn_s_p.png" if dim else "pg_btn_p.png",
		36 if dim else 50, cb if not dim else func(): pass, 16, DIM if dim else Color("#fff3cf"))
	b.name = "Act"
	b.disabled = dim
	right.add_child(b)

## One row, no frame: the picture over a soft light, its name, a line under it, and the tick
## or the padlock. The one tried on glows.
func _row(key: String, pic: Control, light: Color, nm: String, under: String, on: bool, worn: bool, locked: bool, cb: Callable) -> Control:
	var r := Control.new()
	r.name = "Row_" + key
	r.custom_minimum_size = Vector2(VIEW, ROW)
	if on:
		var g := _glow_pic(Color("#ffb648"), 0.5)
		g.position = Vector2(-14, 0)
		g.size = Vector2(VIEW + 10, ROW - 2)
		r.add_child(g)
	var h := _glow_pic(light, 0.8)
	h.position = Vector2(2, 3)
	h.size = Vector2(72, 72)
	r.add_child(h)
	pic.position = Vector2(4, 5)
	pic.size = Vector2(68, 68)
	if locked:
		pic.modulate = Color(0.72, 0.74, 0.8)
	r.add_child(pic)
	var side_w := 32.0 if worn or locked else 4.0
	var l := _put(r, nm.to_upper(), Rect2(82, 16 if under != "" else 24, VIEW - 86 - side_w, 28), 15,
		Color("#a9a5a2") if locked else (Color("#ffe29a") if on else INK), HORIZONTAL_ALIGNMENT_LEFT)
	l.name = "Name"
	# a long name takes two lines instead of shrinking away
	var two := l.get_theme_font_size("font_size") < 13
	if two:
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_constant_override("line_spacing", -4)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.position.y = 8 if under != "" else 20
		l.size = Vector2(VIEW - 86 - side_w, 36)
	if under != "":
		_put(r, under, Rect2(82, 45 if two else 39, VIEW - 86 - side_w, 20), 13, DIM, HORIZONTAL_ALIGNMENT_LEFT)
	if worn:
		_img(r, "pg_check.png", Rect2(VIEW - 32, 25, 28, 25))
	elif locked:
		_img(r, "pg_lock.png", Rect2(VIEW - 29, 21, 22, 33))
	var lt := _line(VIEW - 16)
	lt.position = Vector2(8, 0)
	if rows.get_child_count() > 0:
		r.add_child(lt)
	else:
		lt.free()
	_tap(r, func():
		Sfx.play("click")
		pick[tab] = key
		cb.call())
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	rows.add_child(r)
	return r

func _again() -> void:
	_fill_stage()
	_fill_right()

func _fill_looks() -> void:
	var worn := Treasury.look_of(sel)
	var on := String(pick.get("looks", worn))
	for k: String in looks_of(sel):
		var c: Color = Color("#c98a34") if k == "" else WeaponLook3D.colors(k)["light"]
		var mine := has_look(k)
		_row(k, _weapon_pic(sel, k), c, "Original" if k == "" else look_name(k),
			_strength() if k == worn and sel == Cmdrs.main_id() else "" if mine else ("Battle Pass" if k in PASS_LOOKS else "Shop"), k == on, k == worn, not mine, _again)
	if not Cmdrs.owned(sel):
		_act("LOCKED", Callable(), true)
	elif on == worn and sel == Cmdrs.main_id() and Data.sig_id() != "":
		_fill_train()
	elif on == worn:
		_act("EQUIPPED", Callable(), true)
	elif not has_look(on):
		_act("GET IT", func(): (season if on in PASS_LOOKS else store).emit())
	else:
		_act("EQUIP", func():
			Treasury.set_look(sel, on)
			refresh()
			_forged())

func _fill_effects() -> void:
	var worn := Treasury.fx_id()
	var on := String(pick.get("effects", worn))
	var all: Array = Treasury.EFFECTS.keys()
	all = all.filter(has_fx) + all.filter(func(k: String) -> bool: return not has_fx(k))
	for k: String in [""] + all:
		var mine := has_fx(k)
		var p: Control
		if k == "":
			p = _weapon_pic(sel, Treasury.look_of(sel))
		else:
			p = FX.new()
			p.setup(k)
		_row(k, p, Color("#c98a34") if k == "" else Treasury.fx_pal(k)[1], "No effect" if k == "" else String(Treasury.EFFECTS[k]["n"]),
			"" if mine else "Shop", k == on, k == worn, not mine, _again)
	if on == worn:
		_act("EQUIPPED", Callable(), true)
	elif not has_fx(on):
		_act("GET IT", func(): store.emit())
	else:
		_act("EQUIP", func():
			Treasury.set_fx(on)
			refresh()
			_forged())

## The leader's weapon and its strength: the numbers of the signature weapon he carries unseen.
func _strength() -> String:
	var w := Data.sig()
	return "" if w.is_empty() else "Mastery %d  ·  Power %d" % [Data.mastery(Data.sig_id()), power_of.call(w)]

func _fill_train() -> void:
	var k := Data.sig_id()
	if Data.mastery(k) >= Data.MASTERY_MAX:
		_act("MASTERED", Callable(), true)
		return
	var mc := Data.mastery_cost(k)
	_act("TRAIN %s" % _num(mc), func():
		if int(Data.S["gold"]) < mc:
			_say("Not enough gold")
		elif Data.arm_upgrade(k):
			_done("gold")
			_forged())

var power_of: Callable = func(_w: Dictionary) -> int: return 0

func _done(snd: String) -> void:
	Sfx.play(snd)
	refresh()

## Dev: everything owned and one thing tried on and worn (cmdr_demo=foe_saladin:looks:_demo).
func _demo(id: String) -> void:
	for k in ["wsk_north", "wsk_kingsgold", "wfx_aurora", "wfx_solar"]:
		if not Data.S.has("owned"):
			Data.S["owned"] = []
		Data.S["owned"].append(k)
	pick = {"looks": "kingsgold", "effects": "aurora"}
	Treasury.set_look(id, "north")
	refresh()

## Dev: the same, then TRY and EQUIP one after the other (cmdr_demo=foe_saladin:looks:_demo_try).
func _demo_try(id: String) -> void:
	_demo(id)
	for f: Callable in [_try, _forged]:
		await get_tree().create_timer(0.8).timeout
		f.call()
		if trying != null:
			await get_tree().create_timer(7.5).timeout
			_try_end()
