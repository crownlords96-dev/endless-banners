extends "res://scripts/skills_tutorial.gd"
## Online Arena lesson (Dec 18, replaces the Dec 13 computer-ladder lesson): the first
## time the online Arena is open in the lobby (Shop lesson done, no other lesson on), Sir
## Alden shows it once: tap ARENA, your Rank, the 6-day Competition, Challenge a friend,
## then Find a match. Data.S["tut_arena_online"], skippable. Needs the Arena server
## (Online.configured()); the lines are voiced (tools/alden_voice.py, alden_lines.json).

static func should_run_arena(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--arena-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_arena_online", false)) or not bool(Data.S.get("tut_shop", false)):
		return false
	return Online.configured() and Meta.arena_open()

func _dev_flag() -> String:
	return "--arena-shots"

func _skip() -> void:
	Data.S["tut_arena_online"] = true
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
				_say("The Arena is open! Champions wait for you there. Tap ARENA.", false, "tab")
			else:
				_say("Tap ARENA to come back to the Arena.", false, "tab")
			started = true
		1:
			_say("This is your Rank. Win ranked duels to climb from Bronze all the way to Crown.", true, "rank")
		2:
			_say("Every six days a new Competition begins. Each win scores points, and the best players win rewards.", true, "comp")
		3:
			_say("Want to fight a friend? Tap CHALLENGE A FRIEND and share your code with them.", true, "friend")
		4:
			# the lesson counts as seen from here
			Data.S["tut_arena_online"] = true
			Data.save_game()
			skip_btn.visible = false
			_say("Ready? Tap FIND A MATCH to meet a player of your rank. Good luck, champion!", true, "find")
		5:
			_end()

func _on_tap(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if not tap or not hint_lbl.visible:
		return
	root.accept_event()
	if text_lbl.visible_ratio < 1.0:
		text_lbl.visible_ratio = 1.0
		return
	if step >= 1 and step <= 4:
		_go(step + 1)

func _check(panel: String) -> void:
	match step:
		0:
			# wait for the server: the buttons appear once the phone is online
			if panel == "arena" and Online.status == "online" and _find("find") != null:
				_go(1)
		1, 2, 3:
			if panel != "arena":
				_go(0)
		4:
			if panel != "arena":
				_go(5)

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	# the Arena page of Dec 26 is its own screen: it says where its things are
	var pg = main.get("arena_pg")
	if key != "tab" and pg != null and is_instance_valid(pg):
		if key == "find" and (Online.status != "online" or Online.searching or Online.invite != ""):
			return null
		return pg.spot(key)
	match key:
		"tab":
			return _find_button(main, func(b: Button): return b.text == "Arena" and b.icon != null and not (wb as Node).is_ancestor_of(b))
		"rank":
			return _find_ctrl(wb, func(c: Control): return c is PanelContainer and c.get_child_count() > 0 and _has_label(c, "rank points"))
		"comp":
			return _find_button(wb, func(b: Button): return b.text == "COMPETITION")
		"friend":
			return _find_button(wb, func(b: Button): return b.text == "CHALLENGE A FRIEND")
		"find":
			return _find_button(wb, func(b: Button): return b.text == "FIND A MATCH" and not b.disabled)
	return null

func _has_label(n: Node, part: String) -> bool:
	for c in n.get_children():
		if c is Label and (c as Label).text.contains(part):
			return true
		if _has_label(c, part):
			return true
	return false
