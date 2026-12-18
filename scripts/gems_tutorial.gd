extends "res://scripts/skills_tutorial.gd"
## Gems lesson (Yahya, Dec 13): the first time the hero has a gem and an item with an empty
## socket, Sir Alden shows it once at the Smith: SMITH, the FORGE tab, the socketed item, a gem
## button to set it, a line on gem cutting, then LEAVE.
## Data.S["tut_gems"], skippable.

var gems0 := 0
var item_id := ""

static func should_run_gems(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--gems-lesson-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_gems", false)) or not bool(Data.S.get("tut_smith", false)):
		return false
	return _gem_total() > 0 and _socket_item() >= 0

static func _gem_total() -> int:
	var n := 0
	for k in Data.S.get("gems", {}):
		n += int(Data.S["gems"][k])
	return n

## Index in the Smith's gear list (Data.all_items) of the first item with an empty socket, or -1.
static func _socket_item() -> int:
	var all: Array = Data.all_items()
	for i in all.size():
		if (all[i].get("sock", []) as Array).has(""):
			return i
	return -1

func _dev_flag() -> String:
	return "--gems-lesson-shots"

func _skip() -> void:
	Data.S["tut_gems"] = true
	Data.save_game()
	_end()

func _tab() -> String:
	return String(main.get("smith_tab"))

func _go(s: int) -> void:
	step = s
	sub = ""
	timer = 0.0
	skip_btn.visible = true
	match s:
		0:
			if not started:
				_say("You found a rune! Runes give your gear extra power. Tap SMITH.", false, "smith")
			else:
				_say("Tap SMITH to come back to the forge.", false, "smith")
			started = true
		1:
			if _tab() == "forge":
				_go(2)
				return
			_say("Tap the FORGE tab.", false, "tab_forge")
		2:
			var i := _socket_item()
			if i < 0:
				_go(5)
				return
			item_id = str(Data.all_items()[i]["id"])
			if String(main.get("sel")) == item_id:
				_go(3)
				return
			_say("This item has an empty socket. Tap it.", false, "item")
		3:
			gems0 = _gem_total()
			if _find("gem") == null:
				_say("Each socket takes one rune, for a little gold. Win more gold, then come back and set it.", true, "sockets")
				return
			_say("Tap a rune to set it into the socket. A rune set over another destroys the old one.", false, "gem")
		4:
			if _find("combine") == null:
				_go(5)
				return
			_say("Three runes of a kind can be cut into one stronger rune down here.", true, "combine")
		5:
			Data.S["tut_gems"] = true
			Data.save_game()
			skip_btn.visible = false
			_say("Bosses drop the best runes, champion! Tap LEAVE.", false, "leave")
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
	if step == 3:
		_go(5)
	elif step == 4:
		_go(5)

func _check(panel: String) -> void:
	match step:
		0:
			if panel == "smith":
				_go(1)
		1, 2, 3, 4:
			if panel != "smith":
				_go(0)
			elif step == 1 and _tab() == "forge":
				_go(2)
			elif step == 2 and String(main.get("sel")) == item_id:
				_go(3)
			elif step == 3 and _gem_total() < gems0:
				_go(4)
		5:
			if panel != "smith":
				_go(6)

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"smith":
			return _find_button(main, func(b: Button): return b.text == "Smith" and b.icon != null and not (wb as Node).is_ancestor_of(b))
		"tab_forge":
			return _find_button(wb, func(b: Button): return b.text == "FORGE" and b.icon != null)
		"item":
			var flow := _find_ctrl(wb, func(c: Control): return c is HFlowContainer)
			var i := _socket_item()
			if flow != null and i >= 0 and i < flow.get_child_count():
				return flow.get_child(i) as Control
			return null
		"gem":
			return _find_button(wb, func(b: Button): return b.icon != null and " · " in b.text and not b.disabled and _is_gem_btn(b))
		"sockets":
			return _find_button(wb, func(b: Button): return b.icon != null and " · " in b.text and _is_gem_btn(b))
		"combine":
			return _find_button(wb, func(b: Button): return b.text.begins_with("COMBINE 3"))
		"leave":
			return _find_button(wb, func(b: Button): return b.text == "LEAVE")
	return null

## A socket button: its text starts with the name of a gem the hero owns.
func _is_gem_btn(b: Button) -> bool:
	for g in Data.S.get("gems", {}):
		if b.text.begins_with(Data.gem_name(String(g)).to_upper()):
			return true
	return false
