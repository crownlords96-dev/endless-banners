extends "res://scripts/smith_tutorial.gd"
## Skills lesson (Yahya, Dec 13): once the Shop lesson is done and the hero has a free
## talent point, Sir Alden shows the talent web once: open SKILLS, what the three colours
## mean, LEARN a rank, deeper rows cost more, then BACK. Data.S["tut_skills"], skippable.
## Anchors only to stable controls (Skills button, the web view, LEARN, BACK) and never to
## the moves list under the web, which is being redesigned.

var spent0 := 0

static func should_run_skills(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--skills-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_skills", false)) or not bool(Data.S.get("tut_shop", false)):
		return false
	return false  # Yahya, Dec 19: the old skills page is merged into the commander page

func _dev_flag() -> String:
	return "--skills-shots"

func _skip() -> void:
	Data.S["tut_skills"] = true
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
				_say("You grew stronger! Every level gives you 1 talent point. Tap SKILLS to spend it.", false, "tab")
			else:
				_say("Tap SKILLS to come back to your talents.", false, "tab")
			started = true
		1:
			_say("Your talent web: red is Power, yellow is your class Strike, green is Heal. Tap any talent to read it.", true, "web")
		2:
			spent0 = Meta.points_spent()
			if _find("learn") == null:
				_say("Pick a talent next to one you know, then tap LEARN to spend your point.", true, "web")
				return
			_say("Tap LEARN to spend your point on this talent.", false, "learn")
		3:
			_say("Well chosen! Deeper talents cost more: row 2 costs 2 points, row 3 costs 3.", true, "web")
		4:
			_say("Come back whenever you level up. Tap BACK when you are done.", false, "back")
		5:
			Data.S["tut_skills"] = true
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
	elif step == 3:
		_go(4)

func _check(panel: String) -> void:
	match step:
		0:
			if panel == "skills":
				_go(1)
		1, 2, 3:
			if panel != "skills":
				_go(0)
			elif step == 2 and Meta.points_spent() > spent0:
				_go(3)
		4:
			if panel != "skills":
				_go(5)

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"tab":
			return _find_button(main, func(b: Button): return b.text == "Skills" and b.icon != null)
		"web":
			return _find_ctrl(wb, func(c: Control): return c.get_script() == main.SKILL_WEB_VIEW)
		"learn":
			return _find_button(wb, func(b: Button): return b.text.begins_with("LEARN ·") and not b.disabled)
		"back":
			return _find_button(wb, func(b: Button): return b.text == "BACK")
	return null

func _find_ctrl(from: Node, ok: Callable) -> Control:
	if from == null:
		return null
	for c in from.get_children():
		if c is Control and (c as Control).is_visible_in_tree() and ok.call(c):
			return c
		var r := _find_ctrl(c, ok)
		if r != null:
			return r
	return null
