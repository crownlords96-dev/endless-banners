extends "res://scripts/skills_tutorial.gd"
## World Map lesson (Yahya, Dec 13): after the Shop lesson and a fourth win, when no other
## lesson is on, Sir Alden shows the Map once: your stop on the road, boss keeps every 5
## stages, new regions every 10, then TAKE THE ROAD. Data.S["tut_map"], skippable.

static func should_run_map(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--map-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_map", false)) or not bool(Data.S.get("tut_shop", false)):
		return false
	return int(Data.S.get("wins", 0)) >= 4

func _dev_flag() -> String:
	return "--map-shots"

func _skip() -> void:
	Data.S["tut_map"] = true
	Data.save_game()
	_end()

func _go(s: int) -> void:
	step = s
	sub = ""
	timer = 0.0
	skip_btn.visible = true
	match s:
		0:
			if not started:
				_say("Want to see how far you have come? Tap MAP.", false, "tab")
			else:
				_say("Tap MAP to come back to the road.", false, "tab")
			started = true
		1:
			_say("This road is your journey. Gold stops are cleared, and your banner shows where you stand now.", true, "stop")
		2:
			_say("Castles are boss keeps, one every 5 stages. Bosses hit hard but drop the best loot.", true, "boss")
		3:
			Data.S["tut_map"] = true
			Data.save_game()
			skip_btn.visible = false
			_say("Every 10 stages a new region begins, with stronger foes. Tap TAKE THE ROAD to fight on!", false, "road")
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
	if step == 1:
		_go(2)
	elif step == 2:
		_go(3)

func _check(panel: String) -> void:
	match step:
		0:
			if panel == "map":
				_go(1)
		1, 2:
			if panel != "map":
				_go(0)
		3:
			if panel != "map":
				_go(4)

func _map() -> Control:
	var ms = main.get("map_screen")   # the layered Gemini map, when there is one
	if ms is Control and is_instance_valid(ms):
		return ms
	return _find_ctrl(main.get("win_box"), func(c: Control): return c.has_method("stop_pos"))

## The road stops are drawn, not controls: point at the stop itself.
func _target_spot() -> Dictionary:
	if target != "stop" and target != "boss":
		return super._target_spot()
	var mp := _map()
	if mp == null:
		return {}
	var st := int(Data.S["stage"])
	if target == "boss":
		st = int(ceil(st / 5.0)) * 5
	var p: Vector2 = mp.get_global_transform() * (mp.call("stop_pos", st) as Vector2)
	var rc := Rect2(p - Vector2(26, 26), Vector2(52, 52))
	return {"c": rc.get_center(), "r": 26.0, "rect": rc}

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"tab":
			return _find_button(main, func(b: Button): return b.text == "Map" and b.icon != null and not (wb as Node).is_ancestor_of(b))
		"stop", "boss":
			return _map()
		"road":
			var ms = main.get("map_screen")
			if ms is Control and is_instance_valid(ms):
				return _find_button(ms, func(b: Button): return b.text == "TAKE THE ROAD")
			return _find_button(wb, func(b: Button): return b.text == "TAKE THE ROAD")
	return null
