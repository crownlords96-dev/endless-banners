## Rig Editor: open tools/rig_editor.tscn in Godot and press F6 (Run Current Scene).
## Pick a character, click a body part (or pick it in the list), drag it with
## the mouse or nudge it with the arrow keys (Shift = bigger steps), watch the
## walk live, then press Save. Nudges go to scripts/rig_tweaks.gd and are used
## everywhere the rig is drawn (village, battles, store) from the next run.
extends Node2D

const ANIMS := ["idle", "walk", "attack", "hit", "cheer", "win_knight", "win_infantry", "win_spears", "win_shooters", "win_armored",
	"charge", "leap", "rush", "whirl", "twirl", "twirl_win", "thrust", "flame", "rise", "slam", "cast", "spin", "parry", "drink"]
## names shown in the Animation list (the saved key stays the same)
const ANIM_LABEL := {"parry": "guard (parry / shield)", "drink": "drink (potion)"}
## skill moves and victories are drawn by Rig.move_pose (spear-only ones fall
## back to a general move on other weapons)
const MOVES := ["win_knight", "win_infantry", "win_spears", "win_shooters", "win_armored",
	"charge", "leap", "rush", "whirl", "twirl", "twirl_win", "thrust", "flame", "rise", "slam", "cast", "spin", "drink"]
const WIN := Vector2(1180, 940)
const VIEW_SCALE := 1.8
const RIG_AT := Vector2(600, 900)

var rig: Rig
var rid := ""
## whose Rig Editor settings are edited: rid, or the hurt character "<rid>_hurt"
## while "Edit hurt look" is ticked (its own poses, places, pivots and layers)
var tid := ""
var anim := "walk"
var playing := false
var frame := 0
var t := 0.0
var sel := ""
var dragging := false
var tw := {}      # rig id -> part -> [dx, dy] (atlas pixels)
var base := {}    # part -> Vector2, "at" straight from RigData
var tint := {}    # part -> modulate before highlighting
var dirty := false

var rig_pick := OptionButton.new()
var hurt_box := CheckBox.new()
const UP_TEXT := "Save all + upload to GitHub"
var up_btn := Button.new()
var up_thread: Thread
var up_t := 0.0
var up_pr := ""  # the pull request link of the last upload
var role_pick := OptionButton.new()
var cls_pick := OptionButton.new()
var civ_pick := OptionButton.new()
var piv_box := CheckBox.new()
var piv := Node2D.new()  # pivot dots drawn over the character
var anim_pick := OptionButton.new()
var part_list := ItemList.new()
var info := Label.new()
var play_btn := Button.new()
var only_anim := CheckBox.new()
var frame_lbl := Label.new()
var save_btn := Button.new()
var rpanel: PanelContainer
## the side panels scroll (Yahya, Dec 17: the left list ran off the bottom of the window)
var lpanel: PanelContainer
var lscroll := ScrollContainer.new()
var rscroll := ScrollContainer.new()
var ground := Line2D.new()
var cam_zoom := 1.0
var cam_pan := Vector2.ZERO
var panning := false

func _ready() -> void:
	tw = EditIO.tweaks().duplicate(true)
	# a wide window: tools left, the character in the middle, layers and save right
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if not EditIO.web():  # in the browser the page sets the size
		get_window().size = Vector2i(WIN.x, WIN.y)
		get_window().move_to_center()
	var bg := ColorRect.new()
	bg.color = Color("#3a3f4a")
	bg.size = Vector2(4000, 4000)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	ground.width = 3.0
	ground.default_color = Color(0.85, 0.75, 0.45, 0.8)
	add_child(ground)
	get_viewport().size_changed.connect(_fit)
	var ui := CanvasLayer.new()
	add_child(ui)
	var panel := PanelContainer.new()
	lpanel = panel
	panel.position = Vector2(8, 8)
	ui.add_child(panel)
	lscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lscroll.custom_minimum_size = Vector2(216, WIN.y - 16)
	panel.add_child(lscroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(200, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lscroll.add_child(box)
	if EditIO.web():  # the iPad: back to the game (it reads what was saved here)
		var back := Button.new()
		back.text = "< Back to game"
		back.custom_minimum_size.y = 40
		back.pressed.connect(func(): WebTools.back_to_game())
		box.add_child(back)
	_lbl(box, "Character")
	var ids: Array = RigData.RIGS.keys()
	ids.sort()
	for id in ids:
		if String(RigData.RIGS[id].get("view", "side")) == "side":
			rig_pick.add_item(String(id))
	rig_pick.item_selected.connect(func(i):
		if _blocked():
			_pick_text(rig_pick, rid)
		else:
			_load(rig_pick.get_item_text(i)))
	box.add_child(rig_pick)
	var newc := Button.new()
	newc.text = "New character..."
	newc.pressed.connect(func():
		if not _blocked():
			ui.add_child(preload("res://tools/new_char.gd").new()))
	box.add_child(newc)
	var fxb := Button.new()
	fxb.text = "Effects editor..."
	fxb.pressed.connect(func():
		if not _blocked():
			get_tree().change_scene_to_file("res://tools/fx_editor.tscn"))
	box.add_child(fxb)
	var hurtc := Button.new()
	hurtc.text = "Hurt look..."
	hurtc.pressed.connect(func():
		if not _blocked():
			var nc = preload("res://tools/new_char.gd").new()
			nc.hurt_for = rid
			ui.add_child(nc))
	box.add_child(hurtc)
	hurt_box.text = "Edit hurt look (own poses)"
	hurt_box.tooltip_text = "The hurt character is separate: its walk, attack, idle, jump and part places are edited here without moving the healthy one."
	hurt_box.toggled.connect(func(on):
		if _blocked():
			hurt_box.set_pressed_no_signal(not on)
			return
		_load_keep(sel))
	box.add_child(hurt_box)
	var prow := HBoxContainer.new()
	box.add_child(prow)
	_lbl(prow, "Pivot:")
	for pair in [["<", Vector2(-1, 0)], [">", Vector2(1, 0)], ["^", Vector2(0, -1)], ["v", Vector2(0, 1)], ["0", Vector2.ZERO]]:
		var b := Button.new()
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var dv: Vector2 = pair[1]
		b.pressed.connect(func(): _move_pivot(dv))
		prow.add_child(b)
	piv_box.text = "Show pivot points"
	piv_box.toggled.connect(func(_on): piv.queue_redraw())
	box.add_child(piv_box)
	piv.z_index = 100
	piv.draw.connect(_draw_pivots)
	add_child(piv)
	var swap := Button.new()
	swap.text = "Swap front/back (selected part)"
	swap.pressed.connect(_swap_pair)
	box.add_child(swap)
	var repl := Button.new()
	repl.text = "Replace part picture..."
	repl.pressed.connect(func():
		if _blocked() or sel == "":
			status_note("Click the part to replace first.")
			return
		var d = EditIO.file_dialog()
		d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		d.access = FileDialog.ACCESS_FILESYSTEM
		d.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"])
		d.use_native_dialog = true
		d.file_selected.connect(func(f): _run_tool("replace_part.py", [rid, sel, f]))
		add_child(d)
		d.popup_centered(Vector2i(900, 600)))
	box.add_child(repl)
	# pictures: the character's display picture, and new profile pictures for players
	var disp := Button.new()
	disp.text = "Display picture..."
	disp.tooltip_text = "The picture shown for this character on its card (civilization and commander pick)."
	disp.pressed.connect(func(): _pick_picture(func(f): _run_tool("add_picture.py", ["display", rid, f])))
	box.add_child(disp)
	var prof := Button.new()
	prof.text = "Add profile picture..."
	prof.tooltip_text = "A new picture players can choose for their profile."
	prof.pressed.connect(func(): _pick_picture(func(f): _run_tool("add_picture.py", ["profile", f])))
	box.add_child(prof)
	# Weapons list: add weapons, set their type and effects (tools/weapon_editor.gd)
	var wpn := Button.new()
	wpn.text = "Weapons list..."
	wpn.pressed.connect(func():
		var we: Window = load("res://tools/weapon_editor.gd").new()
		we.host = self
		add_child(we))
	box.add_child(wpn)
	# Shop page: store cards, prices, GIF cards, new characters, buttons (tools/shop_editor.gd)
	var shp := Button.new()
	shp.text = "Shop page..."
	shp.pressed.connect(func():
		var se: Window = load("res://tools/shop_editor.gd").new()
		se.host = self
		add_child(se))
	box.add_child(shp)
	# Voice lines: MP3s a character says in battle, entry + per move (tools/voice_editor.gd)
	var vo := Button.new()
	vo.text = "Voice lines..."
	vo.pressed.connect(func():
		var ve: Window = load("res://tools/voice_editor.gd").new()
		ve.host = self
		add_child(ve))
	box.add_child(vo)
	# Commander passives: 3 per commander, name / what it does / icon (tools/passive_editor.gd)
	var pas := Button.new()
	pas.text = "Commander passives..."
	pas.pressed.connect(func():
		var pe: Window = load("res://tools/passive_editor.gd").new()
		pe.host = self
		add_child(pe))
	box.add_child(pas)
	# Pages: daily rewards window, level-up page, level bar (tools/page_editor.gd)
	var pgs := Button.new()
	pgs.text = "Pages (daily, level up, level bar)..."
	pgs.pressed.connect(func():
		var pe: Window = load("res://tools/page_editor.gd").new()
		pe.host = self
		add_child(pe))
	box.add_child(pgs)
	# Skill effects: picture strips (fire, sparks...) for each move (tools/skill_fx_editor.gd)
	var sfx := Button.new()
	sfx.text = "Skill effects..."
	sfx.pressed.connect(func():
		var fe: Window = load("res://tools/skill_fx_editor.gd").new()
		fe.host = self
		add_child(fe))
	box.add_child(sfx)
	# Buttons page: main page (lobby) + Settings buttons (tools/ui_editor.gd)
	var uib := Button.new()
	uib.text = "Buttons page..."
	uib.pressed.connect(func():
		var ue: Window = load("res://tools/ui_editor.gd").new()
		ue.host = self
		add_child(ue))
	box.add_child(uib)
	# World map: layered Gemini map, stops, roads, anchor points (tools/map_editor.gd)
	var wm := Button.new()
	wm.text = "World map..."
	wm.pressed.connect(func():
		var me: Window = load("res://tools/map_editor.gd").new()
		me.host = self
		add_child(me))
	box.add_child(wm)
	# Backgrounds: battle / arena backdrops from Gemini layers, effects, points (tools/backdrop_editor.gd)
	var bgs := Button.new()
	bgs.text = "Backgrounds..."
	bgs.pressed.connect(func():
		var be: Window = load("res://tools/backdrop_editor.gd").new()
		be.host = self
		add_child(be))
	box.add_child(bgs)
	_lbl(box, "Animation")
	for a in ANIMS:
		anim_pick.add_item(String(ANIM_LABEL.get(a, a)))
	anim_pick.select(ANIMS.find(anim))
	anim_pick.item_selected.connect(func(i):
		if _blocked():
			_pick_text(anim_pick, String(ANIM_LABEL.get(anim, anim)))
		else:
			anim = ANIMS[i]
			frame = 0
			if anim == "parry":
				_guard_start())
	box.add_child(anim_pick)
	only_anim.text = "Per frame (untick: change all frames)"
	only_anim.button_pressed = true
	only_anim.toggled.connect(func(_on): _info())
	box.add_child(only_anim)
	var frow := HBoxContainer.new()
	box.add_child(frow)
	var prev := Button.new()
	prev.text = "<"
	prev.pressed.connect(func(): _step(-1))
	frow.add_child(prev)
	frame_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	frow.add_child(frame_lbl)
	var nxt := Button.new()
	nxt.text = ">"
	nxt.pressed.connect(func(): _step(1))
	frow.add_child(nxt)
	play_btn.text = "Preview"
	play_btn.pressed.connect(func():
		if not playing and _blocked():
			return
		playing = not playing
		if not playing:
			frame = int(rig.cur_phase * _nf()) % _nf()
		play_btn.text = "Stop" if playing else "Preview"
		_info())
	frow.add_child(play_btn)
	rpanel = PanelContainer.new()
	rpanel.position = Vector2(WIN.x - 238, 8)
	ui.add_child(rpanel)
	rscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	rscroll.custom_minimum_size = Vector2(230, WIN.y - 16)
	rpanel.add_child(rscroll)
	var rbox := VBoxContainer.new()
	rbox.custom_minimum_size = Vector2(218, 0)
	rbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rscroll.add_child(rbox)
	save_btn.text = "Save"
	save_btn.custom_minimum_size = Vector2(0, 44)
	save_btn.pressed.connect(_save)
	rbox.add_child(save_btn)
	up_btn.text = "Send to Claude..." if EditIO.web() else UP_TEXT
	up_btn.pressed.connect(_upload)
	rbox.add_child(up_btn)
	_lbl(rbox, "Layers, front first (click a part, or drag it up / down)")
	part_list.custom_minimum_size = Vector2(0, 420)
	part_list.item_selected.connect(func(i): _select(part_list.get_item_text(i)))
	part_list.gui_input.connect(_list_input)
	rbox.add_child(part_list)
	_lbl(rbox, "In the game")
	var grow := HBoxContainer.new()
	rbox.add_child(grow)
	for r in ["Not in game", "Enemy", "Playable hero"]:
		role_pick.add_item(r)
	role_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	role_pick.item_selected.connect(func(_i): _set_game())
	grow.add_child(role_pick)
	for c in Data.ORDER:
		cls_pick.add_item(c)
	cls_pick.item_selected.connect(func(_i): _set_game())
	grow.add_child(cls_pick)
	var crow := HBoxContainer.new()
	rbox.add_child(crow)
	_lbl(crow, "Civilization:")
	(crow.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_OFF  # a wrapping label in a row shrinks to nothing
	civ_pick.add_item("None")
	for c in civs():
		civ_pick.add_item(String(c.get("n", c["id"])))
	civ_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	civ_pick.item_selected.connect(func(_i): _set_game())
	crow.add_child(civ_pick)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(info)
	var reset := Button.new()
	reset.text = "Reset this part"
	reset.pressed.connect(func(): _aset(sel, null) if only_anim.button_pressed and sel != "" else _nudge_set(Vector2.ZERO))
	box.add_child(reset)
	var row := GridContainer.new()
	row.columns = 2
	rbox.add_child(row)
	for pair in [["To front", "front"], ["To back", "back"], ["Normal", ""], ["Flip", "flip"], ["Hide / show", "hide"]]:
		var b := Button.new()
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var where: String = pair[1]
		b.pressed.connect(func(): _set_layer(where))
		row.add_child(b)
	# Guard: set how each character holds the shield / sword / spear while
	# guarding, frame by frame, so it stays in the hand
	guard_box.visible = false
	rbox.add_child(guard_box)
	_lbl(guard_box, "Guard grip (battle holds frame %d). Move / turn the shield or weapon on each frame." % (guard_hold() + 1))
	var grow2 := GridContainer.new()
	grow2.columns = 2
	guard_box.add_child(grow2)
	for pair in [["Hold frame", "hold"], ["All frames", "all"], ["Reset guard", "reset"]]:
		var b := Button.new()
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var what: String = pair[1]
		b.pressed.connect(func(): _guard_do(what))
		grow2.add_child(b)
	var row2 := HBoxContainer.new()
	box.add_child(row2)
	for pair in [["Turn -5", -5.0], ["Turn -1", -1.0], ["Turn +1", 1.0], ["Turn +5", 5.0]]:
		var b := Button.new()
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var deg: float = pair[1]
		b.pressed.connect(func(): _turn(deg))
		row2.add_child(b)
	var row3 := HBoxContainer.new()
	box.add_child(row3)
	for pair in [["Close hand", -5.0], ["Open hand", 5.0]]:
		var b := Button.new()
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var d: float = pair[1]
		b.pressed.connect(func(): _grip(d))
		row3.add_child(b)
	var row4 := HBoxContainer.new()
	box.add_child(row4)
	for pair in [["Part smaller", -0.05], ["Part bigger", 0.05]]:
		var b := Button.new()
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var d: float = pair[1]
		b.pressed.connect(func(): _zoom_part(d))
		row4.add_child(b)
	var row5 := HBoxContainer.new()
	box.add_child(row5)
	for pair in [["Camera back", -0.15], ["Camera in", 0.15], ["Camera reset", 0.0]]:
		var b := Button.new()
		b.text = pair[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var d: float = pair[1]
		b.pressed.connect(func():
			cam_zoom = 1.0 if d == 0.0 else clampf(cam_zoom + d, 0.4, 4.0)
			if d == 0.0:
				cam_pan = Vector2.ZERO
			_fit())
		row5.add_child(b)
	var reset_all := Button.new()
	reset_all.text = "Reset whole character"
	reset_all.pressed.connect(func():
		tw.erase(tid)
		dirty = true
		_info())
	box.add_child(reset_all)
	_lbl(box, "Drag a part with the mouse. Arrows: 0.5 px, Shift: 2 px. Q / E: turn. < > or , . : frame. Space: preview. Wheel: camera zoom, right-drag: move camera.")
	var start := "ldr_nox" if CHAR2D and RigData.RIGS.has("ldr_nox") else ("foe_saladin" if RigData.RIGS.has("foe_saladin") else String(ids[0]))
	if FileAccess.file_exists("user://start_rig.txt"):
		var want := FileAccess.get_file_as_string("user://start_rig.txt").strip_edges()
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://start_rig.txt"))
		if RigData.RIGS.has(want):
			start = want
			if FileAccess.file_exists("user://start_civ.txt"):
				var civ := FileAccess.get_file_as_string("user://start_civ.txt").strip_edges()
				DirAccess.remove_absolute(ProjectSettings.globalize_path("user://start_civ.txt"))
				if not tw.has(want):
					tw[want] = {}
				var g: Dictionary = tw[want].get("_game", {"role": "off", "cls": "knight"})
				g["civ"] = civ
				tw[want]["_game"] = g
				_save()
			if FileAccess.file_exists("user://start_hurt.txt"):
				DirAccess.remove_absolute(ProjectSettings.globalize_path("user://start_hurt.txt"))
				hurt_box.set_pressed_no_signal(true)
	for i in rig_pick.item_count:
		if rig_pick.get_item_text(i) == start:
			rig_pick.select(i)
	_load(start)
	if not CHAR2D:
		_hide_2d(box, rbox)
	elif EditIO.web() or DisplayServer.is_touchscreen_available():
		_touch_pad(ui)

## Yahya, Dec 21: the characters are 3D now (Character Studio), so everything that
## posed the 2D cut-out character is hidden. What stays: the character's game
## data (role, class, civilization, pictures) and the other pages.
const CHAR2D := false
const KEEP_2D := ["< Back to game", "Effects editor...", "Display picture...", "Add profile picture...",
	"Weapons list...", "Shop page...", "Voice lines...", "Commander passives...",
	"Pages (daily, level up, level bar)...", "Skill effects...", "Buttons page...", "World map...", "Backgrounds..."]

func _hide_2d(box: Control, rbox: Control) -> void:
	for c in box.get_children():
		var keep: bool = c == rig_pick or c == info
		if c is Button and String(c.text) in KEEP_2D:
			keep = true
		if c is Label and String(c.text) == "Character":
			keep = true
		c.visible = keep
	for c in rbox.get_children():
		if c == part_list or c is GridContainer or c == guard_box:
			c.visible = false
		elif c is Label and String(c.text).begins_with("Layers"):
			c.visible = false
	ground.visible = false
	var note := Label.new()
	note.text = "Characters are 3D now: add models and animations in the Character Studio (3D TOOLS page)."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(note)


# ---------------------------------------------------------------- touch (iPad)
## Yahya edits on an iPad with fingers and the pencil (Dec 18): a pad of nudge
## and turn buttons under the character, two fingers pinch to zoom and drag to pan.
var touches := {}       # finger index -> position
var pinch_d := 0.0
var pinch_mid := Vector2.ZERO
var fine := true
var tpad: PanelContainer

func _touch_pad(ui: CanvasLayer) -> void:
	tpad = PanelContainer.new()
	ui.add_child(tpad)
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	tpad.add_child(g)
	var cells := [["turn -5", func(): _turn(-5.0)], ["^", func(): _tnudge(Vector2(0, -1))], ["turn +5", func(): _turn(5.0)],
		["< frame", func(): _step(-1)], ["frame >", func(): _step(1)],
		["<", func(): _tnudge(Vector2(-1, 0))], ["small", Callable()], [">", func(): _tnudge(Vector2(1, 0))],
		["turn -1", func(): _turn(-1.0)], ["turn +1", func(): _turn(1.0)],
		["zoom -", func(): _tzoom(1.0 / 1.2)], ["v", func(): _tnudge(Vector2(0, 1))], ["zoom +", func(): _tzoom(1.2)],
		["Play", func(): play_btn.pressed.emit()], ["Save", _save]]
	for c in cells:
		var b := Button.new()
		b.text = c[0]
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(64, 44)
		b.add_theme_font_size_override("font_size", 17)
		if c[0] == "small":
			# step size of the arrows: small 0.5 px, big 2 px
			b.pressed.connect(func():
				fine = not fine
				b.text = "small" if fine else "BIG")
		else:
			b.pressed.connect(c[1])
		g.add_child(b)
	_place_pad.call_deferred()
	get_viewport().size_changed.connect(_place_pad)

func _place_pad() -> void:
	if tpad == null:
		return
	tpad.reset_size()
	var vs := get_viewport().get_visible_rect().size
	tpad.position = Vector2(vs.x * 0.47 - tpad.size.x * 0.5, vs.y - tpad.size.y - 6)

func _tnudge(d: Vector2) -> void:
	if sel == "":
		status_note("Tap a body part first.")
		return
	_nudge_set(_off(sel) + (d * (0.5 if fine else 2.0)).rotated(-_parent_angle(sel)))

func _tzoom(k: float) -> void:
	cam_zoom = clampf(cam_zoom * k, 0.4, 4.0)
	_fit()

## two fingers: pinch to zoom, move together to pan (one finger stays a mouse)
func _touch_input(ev: InputEvent) -> bool:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			touches[ev.index] = ev.position
		else:
			touches.erase(ev.index)
		if touches.size() == 2:
			dragging = false
			var p: Array = touches.values()
			pinch_d = (p[0] as Vector2).distance_to(p[1])
			pinch_mid = ((p[0] as Vector2) + (p[1] as Vector2)) * 0.5
		return touches.size() >= 2
	if ev is InputEventScreenDrag and touches.has(ev.index):
		touches[ev.index] = ev.position
		if touches.size() == 2:
			var p: Array = touches.values()
			var d := (p[0] as Vector2).distance_to(p[1])
			var mid := ((p[0] as Vector2) + (p[1] as Vector2)) * 0.5
			if pinch_d > 10.0:
				cam_zoom = clampf(cam_zoom * d / pinch_d, 0.4, 4.0)
			cam_pan += mid - pinch_mid
			pinch_d = d
			pinch_mid = mid
			_fit()
			return true
	return touches.size() >= 2

## the frame the battle guard rests on (Rig.pose("parry", 0.5))
static func guard_hold() -> int:
	return int(0.5 * Rig.frames_of("parry"))
var guard_box := VBoxContainer.new()

## Guard picked: go to the frame the battle holds and pick the shield
## (or the weapon, for a character without one)
func _guard_start() -> void:
	frame = guard_hold()
	only_anim.button_pressed = true
	if rig != null:
		var n := "shield" if rig.parts.has("shield") else "weapon"
		if rig.parts.has(n):
			_select(n)
	_info()

func _guard_do(what: String) -> void:
	if anim != "parry":
		return
	match what:
		"hold":
			if not _blocked():
				playing = false
				play_btn.text = "Preview"
				frame = guard_hold()
		"all":
			# one key only: the rig gives that same grip on every frame
			if sel == "":
				_info()
				info.text = "Click the shield (or weapon) first.\n" + info.text
				return
			var v := _aget(sel)
			var one: Dictionary = tw.get(tid, {}).get("_key", {}).get(anim, {})
			one.erase(sel)
			_aset(sel, v)
			_info()
			info.text = "%s: this grip is now used on the whole guard.\n" % sel + info.text
			return
		"reset":
			if tw.get(tid, {}).get("_key", {}).has(anim):
				tw[tid]["_key"].erase(anim)
				if tw[tid]["_key"].is_empty():
					tw[tid].erase("_key")
				if tw[tid].has("_key_n"):
					tw[tid]["_key_n"].erase(anim)
					if tw[tid]["_key_n"].is_empty():
						tw[tid].erase("_key_n")
				dirty = true
	_info()

func _lbl(box: Control, s: String) -> void:
	var l := Label.new()
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(l)

func _load(id: String) -> void:
	if rig != null:
		rig.queue_free()
	rid = id
	if not CHAR2D:
		# the 2D characters are gone: only the character's game data is edited here
		rig = null
		tid = id
		_show_game()
		_fit()
		sel = ""
		_info()
		return
	hurt_box.disabled = not Rig.has_hurt(id)
	if hurt_box.disabled:
		hurt_box.set_pressed_no_signal(false)
	tid = Rig.hurt_id(id) if hurt_box.button_pressed else id
	if tid != id and not tw.has(tid):
		_make_hurt(id)
	rig = Rig.new()
	add_child(rig)
	Rig.no_layers = true
	Rig.editor_tw = tw
	rig.build(id)
	if tid != id:
		rig.set_hurt(true)
	rig.apply_layers(tw.get(tid, {}).get("_layer", {}), true)
	_show_game()
	_fit()
	base.clear()
	tint.clear()
	part_list.clear()
	for p in RigData.RIGS[id]["parts"]:
		var n := String(p["n"])
		base[n] = Vector2(p["at"][0], p["at"][1])
		tint[n] = (rig.parts[n]["spr"] as Sprite2D).modulate
	_fill_list()
	sel = ""
	_info()

## The hurt character starts as a copy of the healthy one (poses, places,
## pivots, layers; the old hurt-only places are added in), then is edited apart.
func _make_hurt(id: String) -> void:
	var h: Dictionary = (tw.get(id, {}) as Dictionary).duplicate(true)
	h.erase("_game")
	var old: Dictionary = h.get("_hurt_at", {})
	h.erase("_hurt_at")
	for n in old:
		var a: Array = h.get(n, [0.0, 0.0])
		h[n] = [snappedf(float(a[0]) + float(old[n][0]), 0.1), snappedf(float(a[1]) + float(old[n][1]), 0.1)]
	tw[Rig.hurt_id(id)] = h
	dirty = true

## no moving to another frame, animation or character with unsaved changes
func _blocked() -> bool:
	if not dirty:
		return false
	info.text = "Press Save first (right panel) before moving on."
	var tween := create_tween()
	save_btn.modulate = Color(1.6, 1.3, 0.4)
	tween.tween_property(save_btn, "modulate", Color.WHITE, 0.8)
	return true

func _pick_text(ob: OptionButton, txt: String) -> void:
	for i in ob.item_count:
		if ob.get_item_text(i) == txt:
			ob.select(i)

func _step(d: int) -> void:
	if _blocked():
		return
	playing = false
	play_btn.text = "Preview"
	frame = posmod(frame + d, _nf())
	_info()

## How many frames this animation has: its time in battle x 60 game frames a
## second (Rig.frames_of), worked out for the character on screen
func _nf() -> int:
	return rig.key_frames(anim) if rig != null else Rig.frames_of(anim)

## Keys saved on another frame count (the old fixed 12, or before a move's
## timing changed) move to the same moments on this animation's own frames.
## Keys that fall between two frames keep their exact moment, so the game
## looks the same.
func _regrid() -> void:
	var all: Dictionary = tw.get(tid, {}).get("_key", {})
	if not all.has(anim):
		return
	var kn: Dictionary = tw[tid].get("_key_n", {})
	var old := int(kn.get(anim, Rig.OLD_KEY_FRAMES))
	var nf := _nf()
	if old == nf:
		return
	var one: Dictionary = all[anim]
	for n in one:
		var moved := {}
		for f in one[n]:
			var x := float(f) * nf / old
			var key := str(roundi(x)) if absf(x - roundf(x)) < 0.02 else str(snappedf(x, 0.01))
			moved[key] = one[n][f]
		one[n] = moved
	kn[anim] = nf
	tw[tid]["_key_n"] = kn

func _keys(n: String) -> Dictionary:
	return tw.get(tid, {}).get("_key", {}).get(anim, {}).get(n, {})

## [dx, dy, turn] of the selected part on this frame: its own key, or what
## the frames around it give
func _aget(n: String) -> Array:
	_regrid()
	var k := _keys(n)
	if k.has(str(frame)):
		return (k[str(frame)] as Array).duplicate()
	if rig == null:
		return [0.0, 0.0, 0.0]
	rig.cur_anim = anim
	rig.cur_phase = float(frame) / _nf()
	var v: Array = rig._anim_tw(n)
	return v.duplicate() if v.size() == 3 else [0.0, 0.0, 0.0]

## v = null removes this frame's key
func _aset(n: String, v) -> void:
	if not tw.has(tid):
		tw[tid] = {}
	_regrid()
	var all: Dictionary = tw[tid].get("_key", {})
	var one: Dictionary = all.get(anim, {})
	var k: Dictionary = one.get(n, {})
	if v == null:
		k.erase(str(frame))
	else:
		k[str(frame)] = [snappedf(v[0], 0.1), snappedf(v[1], 0.1), snappedf(v[2], 0.1)]
	if k.is_empty():
		one.erase(n)
	else:
		one[n] = k
	var kn: Dictionary = tw[tid].get("_key_n", {})
	if one.is_empty():
		all.erase(anim)
		kn.erase(anim)
	else:
		all[anim] = one
		kn[anim] = _nf()
	if all.is_empty():
		tw[tid].erase("_key")
	else:
		tw[tid]["_key"] = all
	if kn.is_empty():
		tw[tid].erase("_key_n")
	else:
		tw[tid]["_key_n"] = kn
	dirty = true
	_info()

## size and place the character for the window it is in, feet on the ground line
func _part_zoom(n: String) -> float:
	return float(tw.get(tid, {}).get("_scale", {}).get(n, 1.0))

func _zoom_part(d: float) -> void:
	if sel == "":
		return
	if not tw.has(tid):
		tw[tid] = {}
	var z: Dictionary = tw[tid].get("_scale", {})
	var v := clampf(_part_zoom(sel) + d, 0.3, 3.0)
	if absf(v - 1.0) < 0.001:
		z.erase(sel)
	else:
		z[sel] = snappedf(v, 0.01)
	if z.is_empty():
		tw[tid].erase("_scale")
	else:
		tw[tid]["_scale"] = z
	dirty = true
	_info()

func _fit() -> void:
	var vs := get_viewport().get_visible_rect().size
	# side panels as tall as the window, scrolling when their contents are longer
	lscroll.custom_minimum_size.y = maxf(vs.y - 30, 200)
	rscroll.custom_minimum_size.y = maxf(vs.y - 30, 200)
	if lpanel != null:
		lpanel.reset_size()
	if rpanel != null:
		rpanel.reset_size()
		rpanel.position = Vector2(vs.x - rpanel.size.x - 4, 8)
	if rig == null:
		return
	var gy := vs.y * 0.88
	var sc := vs.y * 0.7 / maxf(rig.height, 1.0) * cam_zoom
	rig.scale = Vector2(sc, sc)
	gy += cam_pan.y
	rig.position = Vector2(vs.x * 0.47 + cam_pan.x, gy)
	ground.points = PackedVector2Array([Vector2(230, gy), Vector2(vs.x - 250, gy)])

func _off(n: String) -> Vector2:
	var a: Array = tw.get(tid, {}).get(n, [])
	return Vector2(a[0], a[1]) if a.size() == 2 else Vector2.ZERO

func _nudge_set(v: Vector2) -> void:
	if sel == "":
		return
	if only_anim.button_pressed:
		var a := _aget(sel)
		var d := v - _off(sel)   # callers pass the global value plus a step
		_aset(sel, [a[0] + d.x, a[1] + d.y, a[2]])
		return
	if not tw.has(tid):
		tw[tid] = {}
	if v.length() < 0.01:
		tw[tid].erase(sel)
	else:
		tw[tid][sel] = [snappedf(v.x, 0.1), snappedf(v.y, 0.1)]
	dirty = true
	_info()

## tilt the selected part on its joint: for a weapon, - raises the tip and
## drops the butt, + lowers the tip (degrees, kept in the save)
func _rot(n: String) -> float:
	return float(tw.get(tid, {}).get("_rot", {}).get(n, 0.0))

func _turn(deg: float) -> void:
	if sel == "":
		return
	if only_anim.button_pressed:
		var a := _aget(sel)
		_aset(sel, [a[0], a[1], a[2] + deg])
		return
	if not tw.has(tid):
		tw[tid] = {}
	var r: Dictionary = tw[tid].get("_rot", {})
	var v := _rot(sel) + deg
	if absf(v) < 0.01:
		r.erase(sel)
	else:
		r[sel] = v
	if r.is_empty():
		tw[tid].erase("_rot")
	else:
		tw[tid]["_rot"] = r
	dirty = true
	_info()

## open / close the fingers of the selected forearm (farm_f / farm_b)
func _grip_of(n: String) -> float:
	return float(tw.get(tid, {}).get("_grip", {}).get(n, 0.0))

func _grip(d: float) -> void:
	if not sel.begins_with("farm"):
		info.text = "Pick a forearm (farm_f or farm_b) to open or close its hand"
		return
	if not tw.has(tid):
		tw[tid] = {}
	var g: Dictionary = tw[tid].get("_grip", {})
	var v := clampf(_grip_of(sel) + d, -40.0, 40.0)
	if absf(v) < 0.01:
		g.erase(sel)
	else:
		g[sel] = v
	if g.is_empty():
		tw[tid].erase("_grip")
	else:
		tw[tid]["_grip"] = g
	dirty = true
	_info()

## the list in layer order, front first; drag a row up or down to reorder
func _fill_list() -> void:
	part_list.clear()
	var names: Array = rig.parts.keys()
	names.sort_custom(func(a, b): return (rig.parts[a]["spr"] as Node).get_index() > (rig.parts[b]["spr"] as Node).get_index())
	for n in names:
		part_list.add_item(n)
	if sel != "":
		for i in part_list.item_count:
			if part_list.get_item_text(i) == sel:
				part_list.select(i)

var _drag_row := -1

func _list_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		var row := part_list.get_item_at_position(ev.position, true)
		if ev.pressed:
			_drag_row = row
		elif _drag_row >= 0 and row >= 0 and row != _drag_row:
			var names := []
			for i in part_list.item_count:
				names.append(part_list.get_item_text(i))
			var moved: String = names[_drag_row]
			names.remove_at(_drag_row)
			names.insert(row, moved)
			if not tw.has(tid):
				tw[tid] = {}
			tw[tid]["_order"] = names
			tw[tid].erase("_layer")
			dirty = true
			_load_keep(moved)
			_drag_row = -1
		else:
			_drag_row = -1

func _set_layer(where: String) -> void:
	if sel == "":
		return
	if not tw.has(tid):
		tw[tid] = {}
	if where == "hide":
		var hd: Dictionary = tw[tid].get("_hide", {})
		if hd.get(sel, false):
			hd.erase(sel)
		else:
			hd[sel] = true
		if hd.is_empty():
			tw[tid].erase("_hide")
		else:
			tw[tid]["_hide"] = hd
		dirty = true
		_load_keep(sel)
		return
	if where == "flip":
		var fl: Dictionary = tw[tid].get("_flip", {})
		if fl.get(sel, false):
			fl.erase(sel)
		else:
			fl[sel] = true
		if fl.is_empty():
			tw[tid].erase("_flip")
		else:
			tw[tid]["_flip"] = fl
		dirty = true
		_load_keep(sel)
		return
	var lay: Dictionary = tw[tid].get("_layer", {})
	if where == "":
		lay.erase(sel)
	else:
		lay[sel] = where
	if lay.is_empty():
		tw[tid].erase("_layer")
	else:
		tw[tid]["_layer"] = lay
	dirty = true
	_load_keep(sel)

## rebuild the rig so a layer change shows, keeping the selection
func _load_keep(n: String) -> void:
	_load(rid)
	_select(n)

func _select(n: String) -> void:
	if sel != "" and rig.parts.has(sel):
		(rig.parts[sel]["spr"] as Sprite2D).modulate = tint[sel]
	sel = n
	for i in part_list.item_count:
		if part_list.get_item_text(i) == n:
			part_list.select(i)
	_info()

func _info() -> void:
	guard_box.visible = anim == "parry"
	var s := "Character: %s%s\n" % [rid, "  (HURT look, edited apart)" if tid != rid else ""]
	if sel != "":
		var o := _off(sel)
		s += "Part: %s  moved (%.1f, %.1f)\n" % [sel, o.x, o.y]
		var ly := String(tw.get(tid, {}).get("_layer", {}).get(sel, ""))
		if ly != "":
			s += "Layer: %s\n" % ly
		if only_anim.button_pressed:
			var a := _aget(sel)
			var keyed := _keys(sel).has(str(frame))
			s += "Frame %d %s: moved (%.1f, %.1f) turned %.0f\n" % [frame + 1, "(key)" if keyed else "(between keys)", a[0], a[1], a[2]]
		if tw.get(tid, {}).get("_hide", {}).get(sel, false):
			s += "Hidden (Hide / show again to bring it back)\n"
		if absf(_part_zoom(sel) - 1.0) > 0.001:
			s += "Size x%.2f\n" % _part_zoom(sel)
		if absf(_grip_of(sel)) > 0.01:
			s += "Hand %s %.0f\n" % ["open" if _grip_of(sel) > 0 else "closed", absf(_grip_of(sel))]
		if absf(_rot(sel)) > 0.01:
			s += "Turned %.0f deg\n" % _rot(sel)
		if tw.get(tid, {}).get("_flip", {}).get(sel, false):
			s += "Flipped\n"
	s += "Not saved yet" if dirty else "Saved"
	save_btn.text = "Save (frame %d not saved)" % (frame + 1) if dirty else "Saved"
	info.text = s

func _process(dt: float) -> void:
	_upload_tick(dt)
	if piv_box.button_pressed:
		piv.queue_redraw()
	if rig == null:
		return
	for n in base:
		rig.parts[n]["at"] = base[n] + _off(n) + _pivot_d(n)
		rig._hurt_at = tw.get(tid, {}).get("_hurt_at", {})
		rig.parts[n]["grip"] = _grip_of(n)
		rig.parts[n]["zoom"] = _part_zoom(n)
		rig.parts[n]["hide"] = tw.get(tid, {}).get("_hide", {}).get(n, false)
		rig.parts[n]["rot"] = deg_to_rad(_rot(n))
	var k := 0.0
	var tt := 0.0
	if playing:
		t += dt
		# the same speed as in battle: victories run over Rig.WIN_T, every
		# other move over its own battle time (Rig.anim_secs)
		var secs := Rig.WIN_T if anim.begins_with("win_") else rig.secs_of(anim)
		k = fmod(t / secs, 1.0)
		tt = t
	else:
		frame = mini(frame, _nf() - 1)
		var kt := Rig.time_for(anim, float(frame) / _nf())
		k = kt[0]
		tt = kt[1]
	if anim in MOVES:
		rig.move_pose(anim, k, tt)
	else:
		rig.pose(anim, k, tt)
	var nf := _nf()
	var shown := int(rig.cur_phase * nf) % nf if playing else frame
	frame_lbl.text = "Frame %d / %d  (%.2f s)" % [shown + 1, nf, rig.secs_of(anim)]
	if sel != "" and rig.parts.has(sel):
		var pulse := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 120.0)
		(rig.parts[sel]["spr"] as Sprite2D).modulate = Color(1.0, pulse, pulse * 0.6)

## The part's parent bone angle in the current pose, so a drag moves the part
## the way the mouse went even when the body is leaning.
func _parent_angle(n: String) -> float:
	var par := String(rig.parts[n]["parent"])
	if par == "":
		return 0.0
	var w: Dictionary = rig._solve(Vector2.ZERO)
	return float(w[par][1])

func _pick(p: Vector2) -> String:
	var best := ""
	var best_z := -1
	for n in rig.parts:
		if String(rig.parts[n]["parent"]) == "":
			continue
		var s: Sprite2D = rig.parts[n]["spr"]
		if not s.visible:
			continue
		var local := s.to_local(p)
		var r := s.get_rect()
		if r.has_point(local) and s.get_index() > best_z:
			var px := local - r.position
			var img := s.texture.get_image() if s.texture else null
			if img != null:
				var ap := Vector2i(s.region_rect.position + px)
				if ap.x >= 0 and ap.y >= 0 and ap.x < img.get_width() and ap.y < img.get_height() and img.get_pixelv(ap).a < 0.3:
					continue
			best = n
			best_z = s.get_index()
	return best

func _unhandled_input(ev: InputEvent) -> void:
	if get_tree().root.find_child("NewChar", true, false) != null or not CHAR2D:
		return
	if (ev is InputEventScreenTouch or ev is InputEventScreenDrag) and _touch_input(ev):
		return
	if touches.size() >= 2 and ev is InputEventMouse:
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		cam_zoom = clampf(cam_zoom * (1.1 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1), 0.4, 4.0)
		_fit()
		return
	if ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		panning = ev.pressed
		return
	if ev is InputEventMouseMotion and panning:
		cam_pan += ev.relative
		_fit()
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			var n := _pick(get_global_mouse_position())
			if n != "":
				_select(n)
				dragging = true
		else:
			dragging = false
	elif ev is InputEventMouseMotion and dragging and sel != "":
		var d: Vector2 = (ev.relative / rig.scale.x).rotated(-_parent_angle(sel))
		_nudge_set(_off(sel) + d)
	elif ev is InputEventKey and ev.pressed:
		var step := 2.0 if ev.shift_pressed else 0.5
		var d := Vector2.ZERO
		match ev.keycode:
			KEY_LEFT: d.x = -step
			KEY_RIGHT: d.x = step
			KEY_UP: d.y = -step
			KEY_DOWN: d.y = step
			KEY_Q:
				_turn(-1.0)
			KEY_E:
				_turn(1.0)
			KEY_SPACE:
				play_btn.pressed.emit()
			KEY_COMMA:
				_step(-1)
			KEY_PERIOD:
				_step(1)
		if d != Vector2.ZERO and sel != "":
			_nudge_set(_off(sel) + d.rotated(-_parent_angle(sel)))

func _save() -> void:
	var clean := {}
	for id in tw:
		if not (tw[id] as Dictionary).is_empty():
			clean[id] = tw[id]
	var f := EditIO.open_write("res://scripts/rig_tweaks.gd")
	if f == null:
		info.text = "Could not write scripts/rig_tweaks.gd"
		return
	f.store_string("## Written by the Rig Editor (tools/rig_editor.tscn): per rig, per part, a\n"
		+ "## nudge in atlas pixels added to the joint position from RigData. Kept apart\n"
		+ "## from rig_data.gd so rebuilding a rig with tools/build_rig.py keeps them.\n"
		+ "class_name RigTweaks\n\nconst T := " + JSON.stringify(clean, "\t") + "\n")
	f.close()
	dirty = false
	_info()


## the selected piece and its pair (farm_f <-> farm_b ...) trade pictures, then
## the rig is rebuilt and the editor reopens on it
func _swap_pair() -> void:
	if _blocked() or sel == "" or not (sel.ends_with("_f") or sel.ends_with("_b")):
		status_note("Click a front or back part first (like farm_f).")
		return
	var other := sel.left(-1) + ("b" if sel.ends_with("_f") else "f")
	if not rig.parts.has(other):
		return
	_run_tool("swap_parts.py", [rid, sel, other])


## run a tools/*.py step on this rig, then reimport and reopen the editor on it
func _run_tool(script: String, args: Array) -> void:
	if EditIO.web():
		# no Python in the browser: the step and its picture go to Claude
		EditIO.queue_tool(script, args)
		status_note("Saved for Claude to finish (%s). Press Send to Claude." % script.get_basename())
		return
	var py := OS.get_environment("LOCALAPPDATA").path_join("Programs/Python/Python312/python.exe")
	if not FileAccess.file_exists(py):
		py = "python"
	var out := []
	status_note("Working ...")
	if OS.execute(py, [ProjectSettings.globalize_path("res://tools/" + script)] + args, out, true) != 0:
		status_note("Failed: " + "\n".join(out).right(200))
		return
	var proj := ProjectSettings.globalize_path("res://")
	OS.execute(OS.get_executable_path(), ["--headless", "--path", proj, "--import"], [], true)
	FileAccess.open("user://start_rig.txt", FileAccess.WRITE).store_string(rid)
	OS.set_restart_on_exit(true, ["--path", proj, "res://tools/rig_editor.tscn"])
	get_tree().quit()


func status_note(t: String) -> void:
	frame_lbl.text = t


## each part turns around its pivot (the joint): a dot there, gold for the weapon grip
func _draw_pivots() -> void:
	if not piv_box.button_pressed or rig == null:
		return
	var font := ThemeDB.fallback_font
	for n in rig.parts:
		var spr: Sprite2D = rig.parts[n]["spr"]
		if not spr.visible:
			continue
		var q := spr.global_position
		var c := Color(1, 0.85, 0.2) if n == "weapon" else (Color(1, 0.3, 0.3) if n == sel else Color(0.3, 0.9, 1))
		piv.draw_circle(q, 6 if n == "weapon" else 4, Color.BLACK)
		piv.draw_circle(q, 4.5 if n == "weapon" else 3, c)
		piv.draw_string_outline(font, q + Vector2(7, -5), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color.BLACK)
		piv.draw_string(font, q + Vector2(7, -5), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, c)


## Save, then commit every character file and push this branch (never main).
## The button spins while git works (in a thread, so the editor stays live), turns
## green "Ready" when done, then goes back; pressing again meanwhile does nothing.
func _upload() -> void:
	if EditIO.web():
		# the web build (iPad): no git here, the edits go up through GitHub's API
		if dirty:
			_save()
		WebTools.open_send()
		return
	if up_thread != null:
		return
	if dirty:
		_save()
	up_btn.disabled = true
	up_t = 0.0
	up_thread = Thread.new()
	up_thread.start(_upload_work.bind(ProjectSettings.globalize_path("res://")))


func _upload_work(proj: String) -> String:
	var git := "C:/Program Files/Git/cmd/git.exe"
	if not FileAccess.file_exists(git):
		git = "git"
	var out := []
	OS.execute(git, ["-C", proj, "rev-parse", "--abbrev-ref", "HEAD"], out, true)
	var br := "\n".join(out).strip_edges()
	if br == "" or br == "HEAD":
		return "Not uploaded: git is not ready. Ask Claude."
	if br == "main":  # never push main: put the work on its own branch for a PR
		br = "rig/edits-" + Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "-")
		OS.execute(git, ["-C", proj, "switch", "-c", br], [], true)
	# one path at a time: git add stops at the first path that does not exist yet
	for path in ["scripts/rig_tweaks.gd", "scripts/rig_data.gd", "tools/rig_specs_custom.json",
			"scripts/profile_icons.gd", "assets/art/display", "assets/portraits/custom",
			"scripts/skill_fx_edits.gd", "assets/art/fx/chars",
			"tools/rig_src", "assets/art/rigs", "scripts/weapon_edits.gd", "assets/art/weapons_custom",
			"scripts/shop_edits.gd", "assets/art/store_cards", "assets/art/units", "tools/icon_src",
			"scripts/voice_edits.gd", "assets/voice/chars", "scripts/page_edits.gd", "assets/art/pages", "assets/sfx/pages",
			"scripts/ui_edits.gd", "assets/art/ui_custom", "assets/sfx/ui_custom",
			"scripts/map_edits.gd", "assets/art/map",
			"scripts/backdrop_edits.gd", "assets/art/backdrops",
			"scripts/passive_edits.gd", "assets/art/passives"]:
		if FileAccess.file_exists("res://" + path) or DirAccess.dir_exists_absolute(proj.path_join(path)):
			OS.execute(git, ["-C", proj, "add", path], [], true)
	OS.execute(git, ["-C", proj, "-c", "user.name=Yahya", "-c", "user.email=dwtgraphics-sys@users.noreply.github.com",
		"commit", "-m", "Rig Editor: Yahya's edits"], [], true)
	out = []
	if OS.execute(git, ["-C", proj, "push", "-u", "origin", br], out, true) != 0:
		return "Upload failed: " + "\n".join(out).right(160)
	up_pr = "https://github.com/crownlords96-dev/endless-banners/pull/new/" + br
	return ""


func _upload_tick(dt: float) -> void:
	if up_thread == null:
		return
	up_t += dt
	if up_thread.is_alive():
		up_btn.text = "%s  Uploading ..." % ["|", "/", "-", "\\"][int(up_t * 8.0) % 4]
		return
	var err: String = up_thread.wait_to_finish()
	up_thread = null
	if err != "":
		up_btn.text = "Send to Claude..." if EditIO.web() else UP_TEXT
		up_btn.disabled = false
		status_note(err)
		return
	if up_pr != "":
		DisplayServer.clipboard_set(up_pr)
		OS.shell_open(up_pr)
		status_note("Uploaded. Press Create pull request, then Merge.")
	up_btn.text = "✓  Ready"
	up_btn.add_theme_color_override("font_disabled_color", Color(0.4, 1, 0.45))
	up_btn.modulate = Color(0.7, 1.4, 0.7)
	await get_tree().create_timer(2.0).timeout
	up_btn.remove_theme_color_override("font_disabled_color")
	up_btn.modulate = Color.WHITE
	up_btn.text = "Send to Claude..." if EditIO.web() else UP_TEXT
	up_btn.disabled = false
## "In the game": an enemy of a class (fights in battles of that class) or not used.
## Heroes, leaders and the smith are fixed in the game's code.
func _game_fixed() -> bool:
	return rid.begins_with("hero_") or rid.begins_with("ldr_") or rid.begins_with("npc_")


func _show_game() -> void:
	var g: Dictionary = tw.get(rid, {}).get("_game", {})
	var builtin_foe := rid.begins_with("foe_") and Data.ORDER.has(rid.substr(4))
	var role := String(g.get("role", "enemy" if builtin_foe else "off"))
	role_pick.select(["off", "enemy", "hero"].find(role) if role in ["off", "enemy", "hero"] else 0)
	var cls := String(g.get("cls", rid.substr(4) if builtin_foe else "knight"))
	cls_pick.select(maxi(Data.ORDER.find(cls), 0))
	civ_pick.select(civs().map(func(c): return c["id"]).find(String(g.get("civ", ""))) + 1)
	role_pick.disabled = _game_fixed()
	cls_pick.disabled = _game_fixed() or builtin_foe


func _set_game() -> void:
	if not tw.has(rid):
		tw[rid] = {}
	# other fields (name "n", title "t", story "story") are kept
	var g: Dictionary = tw[rid].get("_game", {}).duplicate()
	g["role"] = ["off", "enemy", "hero"][role_pick.selected]
	g["cls"] = Data.ORDER[cls_pick.selected]
	g.erase("civ")
	if civ_pick.selected > 0:
		g["civ"] = civs()[civ_pick.selected - 1]["id"]
	tw[rid]["_game"] = g
	dirty = true
	_info()


## where a part's pivot (its joint) was moved inside the piece, in atlas pixels
func _pivot_d(n: String) -> Vector2:
	var a: Array = tw.get(tid, {}).get("_pivot", {}).get(n, [])
	return Vector2(a[0], a[1]) if a.size() == 2 else Vector2.ZERO


## move the selected part's pivot by d (Shift: 4 px); "0" puts it back
func _move_pivot(d: Vector2) -> void:
	if sel == "":
		status_note("Click a part first.")
		return
	if Input.is_key_pressed(KEY_SHIFT):
		d *= 4.0
	if not tw.has(tid):
		tw[tid] = {}
	var pd: Dictionary = tw[tid].get("_pivot", {})
	var v := Vector2.ZERO if d == Vector2.ZERO else _pivot_d(sel) + d
	if v == Vector2.ZERO:
		pd.erase(sel)
	else:
		pd[sel] = [v.x, v.y]
	if pd.is_empty():
		tw[tid].erase("_pivot")
	else:
		tw[tid]["_pivot"] = pd
	piv_box.button_pressed = true
	dirty = true
	_load_keep(sel)


## civilizations: Data.CIVS (intro thread) once merged, this list until then
const CIVS_FALLBACK := [{"id": "spain", "n": "Spain"}, {"id": "china", "n": "China"}, {"id": "japan", "n": "Japan"},
	{"id": "korea", "n": "Korea"}, {"id": "arabia", "n": "Arabia"}, {"id": "ottomans", "n": "Ottomans"},
	{"id": "byzantium", "n": "Byzantium"}, {"id": "sparta", "n": "Sparta"},
	{"id": "egypt", "n": "Egypt"}, {"id": "scotland", "n": "Scotland"}]


static func civs() -> Array:
	var c = Data.get("CIVS")
	return c if c is Array and not (c as Array).is_empty() else CIVS_FALLBACK


func _pick_picture(done: Callable) -> void:
	if _blocked():
		return
	var d = EditIO.file_dialog()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Pictures"])
	d.use_native_dialog = true
	d.file_selected.connect(done)
	add_child(d)
	d.popup_centered(Vector2i(900, 600))
