extends "res://scripts/tutorial.gd"
## Smith lesson (Yahya, Dec 13). After the first win, back in the village, Sir Alden
## walks the player through the Blacksmith: open the Smith, pick the weapon, forge it once
## (the first forging is paid for), see Imbue (and Repair once that tab exists), then leave.
## Shown once (Data.S["tut_smith"]), skippable. Uses the guide box, portrait and pointer
## of tutorial.gd; it only reads the window and points at its buttons.

var started := false
var weapon_id := ""
var plus0 := 0
var top_side := false
var dim: Node2D   # dialog at the top of the screen (target is low) or at the bottom

static func should_run_smith(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--smith-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_smith", false)) or not bool(Data.S.get("tut", false)):
		return false
	return int(Data.S.get("wins", 0)) >= 1

func _ready() -> void:
	layer = 20   # above the window layer (main ui 10), below the controls editor (30)
	_build()
	# Yahya liked hiding everything but the explained control: dim the rest of the screen
	dim = Node2D.new()
	dim.draw.connect(_draw_dim)
	add_child(dim)
	move_child(dim, 0)
	box.visible = false
	portrait.visible = false
	ribbon.visible = false
	set_process(true)

# the village has no battle to pause and no pad to trim
func _freeze(_on: bool) -> void:
	pass

func _show_only(_tgt: String) -> void:
	pass

func _skip() -> void:
	Data.S["tut_smith"] = true
	Data.save_game()
	_end()

func _exit_tree() -> void:
	Sfx.voice(null)

# ---------------- steps ----------------
func _go(s: int) -> void:
	step = s
	sub = ""
	timer = 0.0
	skip_btn.visible = true
	match s:
		0:
			if not started:
				_say("Well fought! Every hero needs a good smith. Tap SMITH to visit Blacksmith Doran.", false, "tab")
			else:
				_say("Tap SMITH to come back to the forge.", false, "tab")
			started = true
		1:
			_say("These are your items. Tap your weapon to pick it.", false, "weapon")
		2:
			var f: Dictionary = Data.find_item(weapon_id)
			var it: Dictionary = f.get("it", {})
			plus0 = int(it.get("plus", 0))
			var c := Data.forge_cost(it) if not it.is_empty() else 0
			var gift := ""
			if int(Data.S["gold"]) < c:
				Data.S["gold"] = c
				Data.save_game()
				main.call("render_hud")
				main.call("v_smith")
				gift = " Here, the first one is on me!"
			_say("Tap FORGE: every hammer stroke adds 12% to the item's stats. It costs gold." + gift, false, "forge")
		3:
			_say("Imbue gives your weapon an element: +35% against foes weak to it. Save gold for it later.", true, "imbue")
		4:
			_say("Weapons wear down in battle. Repair them here with stone, wood, iron and silver.", true, "repair")
		5:
			_say("That's the forge! Tap LEAVE and ride to your next duel. For the Crown!", false, "leave")
		6:
			Data.S["tut_smith"] = true
			Data.save_game()
			_end()

func _on_tap(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if not tap or not hint_lbl.visible:
		return
	root.accept_event()
	if text_lbl.visible_ratio < 1.0:
		text_lbl.visible_ratio = 1.0
		return
	if step == 3:
		_go(4 if _find("repair") != null else 5)
	elif step == 4:
		_go(5)

func _process(delta: float) -> void:
	now += delta
	var view := String(main.get("view"))
	# a window is open only while the overlay shows (panel keeps its last name after closing)
	var ov = main.get("overlay")
	var open: bool = ov is CanvasItem and (ov as CanvasItem).visible
	var panel := String(main.get("panel")) if open else ""
	if not started:
		# wait in the village until nothing else is on screen (the stage banner rolls up after 4 s)
		if view != "hub" or panel != "":
			timer = 0.0
			return
		timer += delta
		if timer < 4.5 and not _dev_flag() in OS.get_cmdline_user_args():
			return
		box.visible = true
		portrait.visible = true
		ribbon.visible = true
		_go(0)
	if view != "hub":
		# a duel or the title: try again next time in the village
		queue_free()
		return
	if text_lbl.visible_ratio < 1.0:
		typing += delta
		text_lbl.visible_ratio = minf(1.0, typing * CPS / maxf(1.0, float(text_lbl.text.length())))
	hint_lbl.modulate.a = 0.55 + 0.45 * sin(now * 5.0)
	_layout()
	arrow.queue_redraw()
	dim.queue_redraw()
	_check(panel)

func _dev_flag() -> String:
	return "--smith-shots"

## Moves the lesson on from what the window shows (overridden by other lessons).
func _check(panel: String) -> void:
	match step:
		0:
			if panel == "smith":
				_go(1)
		1, 2, 3, 4:
			if panel != "smith":
				_go(0)
			elif step == 1 and weapon_id != "" and String(main.get("sel")) == weapon_id:
				_go(2)
			elif step == 2:
				var it: Dictionary = Data.find_item(weapon_id).get("it", {})
				if int(it.get("plus", 0)) > plus0:
					_go(3)
		5:
			if panel == "":
				_go(6)

# ---------------- finding the window's buttons ----------------
func _equipped_weapon() -> Dictionary:
	var w = Data.S["eq"].get("weapon")
	return w if w is Dictionary else {}

## The control the guide points at, found by its text, every frame (the Smith window
## rebuilds itself after each action).
func _find(key: String) -> Control:
	match key:
		"tab":
			return _find_button(main, func(b: Button): return b.text == "Smith" and b.icon != null)
		"weapon":
			var w := _equipped_weapon()
			weapon_id = str(w.get("id", ""))
			var nm := String(w.get("name", ""))
			return _find_button(main.get("win_box"), func(b: Button): return nm != "" and b.tooltip_text == nm)
		"forge":
			return _find_button(main.get("win_box"), func(b: Button): return b.text.begins_with("FORGE +"))
		"imbue":
			return _find_button(main.get("win_box"), func(b: Button): return b.text.begins_with("IMBUE"))
		"repair":
			return _find_button(main.get("win_box"), func(b: Button): return b.text.to_upper().begins_with("REPAIR"))
		"leave":
			return _find_button(main.get("win_box"), func(b: Button): return b.text == "LEAVE")
	return null

func _find_button(from: Node, ok: Callable) -> Button:
	if from == null or not is_instance_valid(from):
		return null
	for c in from.get_children():
		if c is Button and (c as Button).is_visible_in_tree() and _ok_named(c as Button, ok):
			return c
		var deep := _find_button(c, ok)
		if deep != null:
			return deep
	return null

## A button renamed in the Rig Editor's Buttons page still answers to its old name.
func _ok_named(b: Button, ok: Callable) -> bool:
	if not b.has_meta("ui_name"):
		return ok.call(b)
	var shown := b.text
	b.text = String(b.get_meta("ui_name"))
	var r: bool = ok.call(b)
	b.text = shown
	return r

func _target_spot() -> Dictionary:
	if target == "":
		return {}
	var c := _find(target)
	if c == null:
		return {}
	var sc = main.get("scroll")
	if sc is ScrollContainer and c.is_inside_tree() and (sc as ScrollContainer).is_ancestor_of(c):
		(sc as ScrollContainer).ensure_control_visible(c)
	var rc := c.get_global_rect()
	return {"c": rc.get_center(), "r": minf(rc.size.x, rc.size.y) * 0.5, "rect": rc}

## The dialog sits at the top when the control is low on the screen, else at the bottom.
func _layout() -> void:
	var vs := root.get_viewport_rect().size
	var sp := _target_spot()
	if not sp.is_empty():
		top_side = (sp["c"] as Vector2).y > vs.y * 0.5
	var w := minf(vs.x - 12.0, 440.0)
	box.size = Vector2(w, 0.0)
	box.reset_size()
	box.size.x = w
	var kh := KNIGHT_W * 600.0 / 585.0
	var y := 70.0 + kh - box.size.y if top_side else vs.y - box.size.y - 16.0
	box.position = Vector2((vs.x - w) * 0.5, maxf(y, 70.0))
	portrait.size = Vector2(KNIGHT_W, kh)
	portrait.position = Vector2(box.position.x + w - KNIGHT_W + 6.0, box.position.y + box.size.y - kh)
	ribbon.reset_size()
	ribbon.position = Vector2(portrait.position.x - ribbon.size.x + 34.0, box.position.y - ribbon.size.y * 0.55)

## Dark veil over the screen with a window cut around the control being explained.
func _draw_dim() -> void:
	if not box.visible:
		return
	var vs := root.get_viewport_rect().size
	var col := Color(0.05, 0.03, 0.01, 0.6)
	var sp := _target_spot()
	if sp.is_empty():
		dim.draw_rect(Rect2(Vector2.ZERO, vs), col)
		return
	var h: Rect2 = (sp["rect"] as Rect2).grow(8.0)
	dim.draw_rect(Rect2(0, 0, vs.x, h.position.y), col)
	dim.draw_rect(Rect2(0, h.end.y, vs.x, vs.y - h.end.y), col)
	dim.draw_rect(Rect2(0, h.position.y, h.position.x, h.size.y), col)
	dim.draw_rect(Rect2(h.end.x, h.position.y, vs.x - h.end.x, h.size.y), col)
