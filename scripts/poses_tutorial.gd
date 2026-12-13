extends "res://scripts/skills_tutorial.gd"
## Victory poses lesson (Yahya, Dec 13): the first time the hero owns a collectible victory pose
## (level 5, or a login streak day), Sir Alden shows them once: HERO, VICTORY POSES, the pose
## stage, the equipped pose and how locked ones are won, then CLOSE.
## Data.S["tut_poses"], skippable. Waits until the game has victory poses (main.v_poses).

static func should_run_poses(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--poses-lesson-shots" in args:
		return m.has_method("v_poses")
	if "--smoke" in args or "--shots" in args or Data.S == null or not m.has_method("v_poses"):
		return false
	if bool(Data.S.get("tut_poses", false)) or not bool(Data.S.get("tut_smith", false)):
		return false
	return (Data.S.get("emotes", []) as Array).size() > 0

func _dev_flag() -> String:
	return "--poses-lesson-shots"

func _skip() -> void:
	Data.S["tut_poses"] = true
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
				_say("You earned a victory pose, champion! Tap HERO to see it.", false, "hero")
			else:
				_say("Tap HERO to come back to your poses.", false, "hero")
			started = true
		1:
			_say("Tap VICTORY POSES.", false, "poses")
		2:
			_say("After your class's own victory pose, your hero plays the pose shown here.", true, "stage")
		3:
			if _find("equipped") == null:
				_go(4)
				return
			_say("Your first pose is already on. Tap EQUIP on another one to swap it.", true, "equipped")
		4:
			if _find("locked") == null:
				_go(5)
				return
			_say("Locked poses tell you how to win them: reach new levels, or keep your daily login streak.", true, "locked")
		5:
			Data.S["tut_poses"] = true
			Data.save_game()
			skip_btn.visible = false
			_say("Strike a pose after every win! Tap CLOSE.", false, "close")
		6:
			_end()

func _on_tap(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed)
	if not tap or not hint_lbl.visible:
		return
	root.accept_event()
	if text_lbl.visible_ratio < 1.0:
		text_lbl.visible_ratio = 1.0
		return
	if step >= 2 and step <= 4:
		_go(step + 1)

func _check(panel: String) -> void:
	match step:
		0:
			if panel == "hero":
				_go(1)
			elif panel == "poses":
				_go(2)
		1:
			if panel == "poses":
				_go(2)
			elif panel != "hero":
				_go(0)
		2, 3, 4:
			if panel != "poses":
				_go(0)
		5:
			if panel != "poses":
				_go(6)

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"hero":
			return _find_button(main, func(b: Button): return b.text == "Hero" and b.icon != null and not (wb as Node).is_ancestor_of(b))
		"poses":
			return _find_button(wb, func(b: Button): return b.text == "VICTORY POSES")
		"stage":
			var st := _find_ctrl(wb, func(c: Control): return c.get_script() != null and String((c.get_script() as Script).resource_path).ends_with("emote_stage.gd"))
			return st.get_parent() as Control if st != null else null
		"equipped":
			return _find_button(wb, func(b: Button): return b.text == "EQUIPPED")
		"locked":
			# the whole card of the first locked pose, so the pointer stays off the pose above
			var lb := _find_button(wb, func(b: Button): return b.text == "LOCKED")
			return lb.get_parent().get_parent() as Control if lb != null else null
		"close":
			return _find_button(wb, func(b: Button): return b.text == "CLOSE")
	return null
