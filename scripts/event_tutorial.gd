extends "res://scripts/skills_tutorial.gd"
## Event lesson (Yahya, Dec 13): the first time a seasonal event is on (after the Daily lesson,
## no other lesson on), Sir Alden shows it once: Crown Shards from duels, the event rewards,
## then close. Data.S["tut_event"], skippable.

static func should_run_event(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--event-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_event", false)) or not bool(Data.S.get("tut_daily", false)):
		return false
	return not Meta.event().is_empty()

func _dev_flag() -> String:
	return "--event-shots"

func _skip() -> void:
	Data.S["tut_event"] = true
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
				_say("A seasonal event has begun! Tap EVENT to see it.", false, "tab")
			else:
				_say("Tap EVENT to come back to the festival.", false, "tab")
			started = true
		1:
			_say("Events come every month. Win duels on the road to collect Crown Shards.", true, "card")
		2:
			_say("Trade your shards here for Legendary gear or a Flawless gem, before the event ends!", true, "rewards")
		3:
			_say("Tap the gold coin to close. Good hunting!", false, "close")
		4:
			Data.S["tut_event"] = true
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
	if step == 1:
		_go(2)
	elif step == 2:
		_go(3)

func _check(panel: String) -> void:
	match step:
		0:
			if panel == "quests":
				_go(1)
		1, 2:
			if panel != "quests":
				_go(0)
		3:
			if panel != "quests":
				_go(4)

func _slot() -> Control:
	return _find_button(main.get("win_box"), func(b: Button): return b.tooltip_text.begins_with("Legendary "))

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"tab":
			return _find_button(main, func(b: Button): return b.text == "Event" and b.icon != null and not (wb as Node).is_ancestor_of(b))
		"card":
			var s := _slot()
			# slot button > its column > reward row > card box > event panel
			var n: Node = s
			for i in 4:
				if n != null:
					n = n.get_parent()
			return n as Control
		"rewards":
			var s := _slot()
			return s.get_parent().get_parent() as Control if s != null else null
		"close":
			return _find_ctrl(wb, func(c: Control): return c is TextureButton)
	return null
