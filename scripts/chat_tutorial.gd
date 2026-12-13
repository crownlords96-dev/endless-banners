extends "res://scripts/skills_tutorial.gd"
## Chat lesson (Yahya, Dec 13): after the Shop lesson and a third win, when no other lesson
## is on, Sir Alden shows the Chat once: agree to the rules, World and Chats tabs, report or
## block, then close. Data.S["tut_chat"], skippable.

static func should_run_chat(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--chat-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_chat", false)) or not bool(Data.S.get("tut_shop", false)):
		return false
	return int(Data.S.get("wins", 0)) >= 3

func _dev_flag() -> String:
	return "--chat-shots"

func _skip() -> void:
	Data.S["tut_chat"] = true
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
				_say("Other champions are out there! Tap CHAT to talk with them.", false, "tab")
			else:
				_say("Tap CHAT to come back to the other champions.", false, "tab")
			started = true
		1:
			if Social.rules_ok():
				_go(2)
				return
			_say("Read the chat rules first, then tap I AGREE to join.", false, "agree")
		2:
			_say("WORLD talks to every player. CHATS keeps your private messages.", true, "world")
		3:
			_say("Tap a player's name to see their profile, or to report or block them. Be kind!", true, "pane")
		4:
			_say("Tap X to close the chat.", false, "close")
		5:
			Data.S["tut_chat"] = true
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
	if step == 2:
		_go(3)
	elif step == 3:
		_go(4)

func _check(panel: String) -> void:
	match step:
		0:
			if panel == "chat":
				_go(1)
		1, 2, 3:
			if panel != "chat":
				_go(0)
			elif step == 1 and Social.rules_ok():
				_go(2)
		4:
			if panel != "chat":
				_go(5)

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"tab":
			return _find_button(main, func(b: Button): return b.text == "Chat" and b.icon != null and not (wb as Node).is_ancestor_of(b))
		"agree":
			return _find_button(wb, func(b: Button): return b.text == "I AGREE")
		"world":
			var w := _find_button(wb, func(b: Button): return b.text.begins_with("WORLD"))
			return w.get_parent() as Control if w != null else null
		"pane":
			var soc = main.get("social")
			var ls = soc.get("list_scroll") if soc != null else null
			return ls as Control if ls is Control and is_instance_valid(ls) and (ls as Control).is_visible_in_tree() else null
		"close":
			return _find_button(wb, func(b: Button): return b.text == "X")
	return null
