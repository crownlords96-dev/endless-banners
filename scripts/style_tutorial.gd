extends "res://scripts/skills_tutorial.gd"
## Style lesson (Yahya, Dec 13): after the Shop lesson and a fifth win, when no other lesson
## is on, Sir Alden shows the Wardrobe once: try a free look, then a light word that Treasury
## bundles are looks only (never power, never pushed), then CLOSE. Data.S["tut_style"].

var look0 := ""

static func should_run_style(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--style-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_style", false)) or not bool(Data.S.get("tut_shop", false)):
		return false
	return int(Data.S.get("wins", 0)) >= 5

func _dev_flag() -> String:
	return "--style-shots"

func _skip() -> void:
	Data.S["tut_style"] = true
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
				_say("A champion should look the part! Tap STYLE to change your look.", false, "tab")
			else:
				_say("Tap STYLE to come back to your wardrobe.", false, "tab")
			started = true
		1:
			look0 = str(Look.get_look())
			if _find("try") == null:
				_say("Change your face, hair, cloak and more here. Many looks are free!", true, "try")
				return
			_say("Many looks are free. Tap one to try it on!", false, "try")
		2:
			_say("Some looks come in Crown Treasury bundles. They only change how you look, never your power, so it is up to you.", true, "treasury")
		3:
			Data.S["tut_style"] = true
			Data.save_game()
			skip_btn.visible = false
			_say("Looking sharp! Tap CLOSE when you are done.", false, "close")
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
			if panel == "wardrobe":
				_go(1)
		1, 2:
			if panel != "wardrobe":
				_go(0)
			elif step == 1 and str(Look.get_look()) != look0:
				_go(2)
		3:
			if panel != "wardrobe":
				_go(4)

## The button of a free hair colour the hero is not wearing yet.
func _try_name() -> String:
	var look := Look.get_look()
	for id in Look.HAIR_COLORS:
		if Look.owned("hairc", String(id)) and String(look.get("hairc", "")) != String(id):
			return String(Look.HAIR_COLORS[id][0]).to_upper()
	return ""

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"tab":
			return _find_button(main, func(b: Button): return b.text == "Style" and b.icon != null and not (wb as Node).is_ancestor_of(b))
		"try":
			var nm := _try_name()
			if nm == "":
				return null
			return _find_button(wb, func(b: Button): return b.text == nm)
		"treasury":
			return _find_button(wb, func(b: Button): return b.text == "CROWN TREASURY")
		"close":
			return _find_button(wb, func(b: Button): return b.text == "CLOSE")
	return null
