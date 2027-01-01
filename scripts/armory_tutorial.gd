extends "res://scripts/skills_tutorial.gd"
## Armory lesson (Yahya, Dec 13): after the Shop lesson and a third win, when no other
## lesson is waiting, Sir Alden shows the Armory once: the weapon you carry and its POWER,
## TRAIN mastery with gold (+12% each level), other signature weapons (buy or boss drops),
## then BACK. Data.S["tut_armory"], skippable.

var sig0 := ""
var mast0 := 0

static func should_run_armory(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--armory-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_armory", false)) or not bool(Data.S.get("tut_shop", false)):
		return false
	return int(Data.S.get("wins", 0)) >= 3 and Data.sig_id() != ""

func _dev_flag() -> String:
	return "--armory-shots"

func _skip() -> void:
	Data.S["tut_armory"] = true
	Data.save_game()
	_end()

func _in_armory(panel: String) -> bool:
	return panel == "weapons"

func _go(s: int) -> void:
	step = s
	sub = ""
	timer = 0.0
	skip_btn.visible = true
	match s:
		0:
			if not started:
				_say("Your signature weapon grows with you. Tap ARMORY to see it.", false, "tab")
			else:
				_say("Tap ARMORY to come back to your weapons.", false, "tab")
			started = true
		1:
			sig0 = Data.sig_id()
			_say("This is the weapon you carry, marked with a green tick. Its POWER adds to your hero.", true, "stage")
		2:
			mast0 = Data.mastery(sig0)
			if mast0 >= Data.MASTERY_MAX:
				_go(3)
				return
			var c := Data.mastery_cost(sig0)
			var gift := ""
			if int(Data.S["gold"]) < c:
				Data.S["gold"] = c
				Data.save_game()
				main.call("render_hud")
				_page().refresh()
				gift = " The first lesson is on me!"
			_say("Tap TRAIN to raise its mastery. Every level adds 12%% power.%s" % gift, false, "train")
		3:
			if Data.one_pick(String(Data.S["cls"])):
				_say("A Shooter's bow is chosen once and stays yours forever. You can still train it.", true, "list")
				return
			_say("These are the other great weapons of your class. Buy them with gold, or win them from bosses. Tap one to look.", false, "other")
		4:
			_say("Swap and train whenever you like. Tap BACK when you are done.", false, "back")
		5:
			Data.S["tut_armory"] = true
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
	elif step == 3:
		_go(4)

func _check(panel: String) -> void:
	match step:
		0:
			if panel == "weapons":
				_page().show_tab("collection")
				_go(1)
		1, 2, 3:
			if not _in_armory(panel):
				_go(0)
			elif step == 2 and Data.mastery(sig0) > mast0:
				_go(3)
			elif step == 3 and String(_page().pick.get("collection", sig0)) != sig0:
				_go(4)
		4:
			if not _in_armory(panel):
				_go(5)

func _page() -> Node:
	return main.get("cmdr_screen")

func _find(key: String) -> Control:
	if key == "tab":
		return _find_button(main, func(b: Button): return b.text == "Armory" and b.icon != null)
	var pg := _page()
	if not is_instance_valid(pg) or not pg.has_method("show_tab"):
		return null
	if key in ["stage", "train", "list", "other"] and String(pg.tab) != "collection":
		pg.show_tab("collection")
	match key:
		"stage":
			return pg.old_pic
		"train":
			return pg.right.find_child("Act", false, false)
		"list":
			return pg.rows.find_child("Row_" + sig0, false, false)
		"other":
			for c: Node in pg.rows.get_children():
				if String(c.name) != "Row_" + sig0:
					return c as Control
		"back":
			return pg.gl.find_child("Back", false, false)
	return null
