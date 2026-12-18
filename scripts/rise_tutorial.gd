extends "res://scripts/skills_tutorial.gd"
## Second class and Rebirth lesson (Yahya, Dec 13). Sir Alden shows each once, in the Hero window:
## at level 30 (no second class yet) the class buttons and what a second class gives; after
## stage 100 the Rebirth button, what it gives and what resets. Neither choice is forced: both
## are permanent, so he only explains, then CLOSE.
## Data.S["tut_second"] / Data.S["tut_rebirth"], skippable.

var mode := ""   # "second" or "rebirth"

static func should_run_rise(m: Node) -> bool:
	return _mode_now() != ""

static func _mode_now() -> String:
	var args := OS.get_cmdline_user_args()
	if "--rise-lesson-shots" in args:
		return "rebirth" if "rebirth" in args else "second"
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return ""
	if not bool(Data.S.get("tut_smith", false)):
		return ""
	if Data.can_pick_second() and not bool(Data.S.get("tut_second", false)):
		return "second"
	if Data.can_rebirth() and int(Data.S.get("rebirths", 0)) == 0 and not bool(Data.S.get("tut_rebirth", false)):
		return "rebirth"
	return ""

func _ready() -> void:
	mode = _mode_now()
	super()

func _dev_flag() -> String:
	return "--rise-lesson-shots"

func _flag() -> String:
	return "tut_second" if mode == "second" else "tut_rebirth"

func _skip() -> void:
	Data.S[_flag()] = true
	Data.save_game()
	_end()

func _go(s: int) -> void:
	step = s
	sub = ""
	timer = 0.0
	skip_btn.visible = true
	if mode == "second":
		match s:
			0:
				if not started:
					_say("Level 30, champion! You can now learn a second class. Tap HERO.", false, "hero")
				else:
					_say("Tap HERO to see your second class.", false, "hero")
				started = true
			1:
				if _find("pick") == null:
					_go(3)
					return
				_say("Pick one of these. You gain part of its Health, Attack and Defense, and its skill on a new button.", true, "pick")
			2:
				if _find("pick") == null:
					_go(3)
					return
				_say("The choice is forever, so choose with care. A class that covers your weakness is a wise pick.", true, "pick")
			3:
				Data.S["tut_second"] = true
				Data.save_game()
				skip_btn.visible = false
				_say("Choose now or later, as you like. Tap CLOSE.", false, "close")
			4:
				_end()
	else:
		match s:
			0:
				if not started:
					_say("Stage 100 is behind you! A new path opens. Tap HERO.", false, "hero")
				else:
					_say("Tap HERO to see Rebirth.", false, "hero")
				started = true
			1:
				if _find("rebirth") == null:
					_go(3)
					return
				_say("Rebirth sends you back to stage 1 with crowns. Every crown makes all your future runs stronger.", true, "rebirth")
			2:
				_say("You keep your name, class, gems, runes, crowns and looks. Gear, gold, skill points and stages start over.", true, "rebirth")
			3:
				Data.S["tut_rebirth"] = true
				Data.save_game()
				skip_btn.visible = false
				_say("Be reborn whenever you are ready. Tap CLOSE.", false, "close")
			4:
				_end()

func _on_tap(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if not tap or not hint_lbl.visible:
		return
	root.accept_event()
	if text_lbl.visible_ratio < 1.0:
		text_lbl.visible_ratio = 1.0
		return
	if step == 1 or step == 2:
		_go(step + 1)

func _check(panel: String) -> void:
	var open: bool = (main.get("overlay") as Control).visible
	match step:
		0:
			if panel == "hero" and open:
				_go(1)
		1, 2:
			if panel != "hero" or not open:
				_go(0)
		3:
			if panel != "hero" or not open:
				_go(4)

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"hero":
			return _find_button(main, func(b: Button): return b.text == "Hero" and b.icon != null and not (wb as Node).is_ancestor_of(b))
		"pick":
			# the first second-class button ("INFANTRY · SHIELD WALL")
			return _find_button(wb, func(b: Button): return b.icon != null and _is_class_btn(b))
		"rebirth":
			return _find_button(wb, func(b: Button): return b.text.begins_with("REBIRTH FOR"))
		"close":
			return _find_button(wb, func(b: Button): return b.text == "CLOSE")
	return null

func _is_class_btn(b: Button) -> bool:
	for k in Data.ORDER:
		if k != Data.S["cls"] and b.text.begins_with(String(Data.CL[k]["n"]).to_upper() + " · "):
			return true
	return false
