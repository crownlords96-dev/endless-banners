extends "res://scripts/skills_tutorial.gd"
## Arena lesson (Yahya, Dec 13): the first time the Arena is open in the village (and the
## Shop lesson is done, no other lesson on), Sir Alden shows it once: the weekly ladder,
## your rank and free challenges, then FIGHT a champion. Data.S["tut_arena"], skippable.

static func should_run_arena(m: Node) -> bool:
	# Dec 16: the Arena became online PvP only; this ladder lesson is off until
	# a new online lesson is written and voiced (Sir Alden).
	return false
	@warning_ignore("unreachable_code")
	var args := OS.get_cmdline_user_args()
	if "--arena-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_arena", false)) or not bool(Data.S.get("tut_shop", false)):
		return false
	return Meta.arena_open()

func _dev_flag() -> String:
	return "--arena-shots"

func _skip() -> void:
	Data.S["tut_arena"] = true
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
				_say("Tap ARENA to come back to the champions.", false, "tab")
			started = true
		1:
			_say("Each week %d champions hold a ladder. Beat one up to 3 places above you to take their rank. Your best rank wins a reward on Monday." % Meta.ARENA_SIZE, true, "rank")
		2:
			# the lesson counts as seen from here: the duel itself is the last step
			Data.S["tut_arena"] = true
			Data.save_game()
			skip_btn.visible = false
			if Meta.arena_left() <= 0:
				_say("You have used today's free challenges. Come back tomorrow for %d more!" % Meta.ARENA_FREE, true, "rank")
				return
			_say("You get %d free challenges a day. Tap FIGHT when you are ready!" % Meta.ARENA_FREE, false, "fight")
		3:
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
			if panel == "arena":
				_go(1)
		1:
			if panel != "arena":
				_go(0)
		2:
			if panel != "arena":
				_go(3)

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"tab":
			return _find_button(main, func(b: Button): return b.text == "Arena" and b.icon != null and not (wb as Node).is_ancestor_of(b))
		"rank":
			return _find_ctrl(wb, func(c: Control): return c is RichTextLabel and (c as RichTextLabel).get_parsed_text().begins_with("Your rank"))
		"fight":
			return _find_button(wb, func(b: Button): return b.text == "FIGHT" and not b.disabled)
	return null
