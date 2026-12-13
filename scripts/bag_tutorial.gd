extends "res://scripts/skills_tutorial.gd"
## Gear lesson (Yahya, Dec 13): after the Shop lesson (and the Skills one when a point is
## waiting), the first time the pack holds gear the hero can wear, Sir Alden shows the Bag
## once: tap a new item, read the green/red compare, EQUIP it, close, then the Hero window's
## stats. Data.S["tut_bag"], skippable.

var item_id := ""

static func should_run_bag(m: Node) -> bool:
	var args := OS.get_cmdline_user_args()
	if "--bag-shots" in args:
		return true
	if "--smoke" in args or "--shots" in args or Data.S == null:
		return false
	if bool(Data.S.get("tut_bag", false)) or not bool(Data.S.get("tut_shop", false)):
		return false
	if not bool(Data.S.get("tut_skills", false)) and Meta.points_free() > 0:
		return false   # the Skills lesson goes first
	return _wearable() >= 0

## Index in the pack of the first item the hero can wear, or -1.
static func _wearable() -> int:
	var inv: Array = Data.S["inv"]
	for i in inv.size():
		if Data.can_equip(inv[i]):
			return i
	return -1

func _dev_flag() -> String:
	return "--bag-shots"

func _skip() -> void:
	Data.S["tut_bag"] = true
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
				_say("You won new gear on the road! Tap BAG to look at it.", false, "tab")
			else:
				_say("Tap BAG to come back to your gear.", false, "tab")
			started = true
		1:
			if _wearable() < 0:
				_go(3)
				return
			_say("Tap the new item in your pack.", false, "item")
		2:
			item_id = String(main.get("sel"))
			if _find("equip") == null:
				_say("Green numbers are better than what you wear now, red are worse. You need a higher level for this one.", true, "card")
				return
			_say("Green numbers are better than what you wear now, red are worse. Tap EQUIP to wear it.", false, "equip")
		3:
			_say("Equipped! Spare gear stays in your pack, and you can sell it at the Shop. Tap CLOSE.", false, "close")
		4:
			_say("Tap HERO to see how strong you are now.", false, "hero")
		5:
			_say("Every piece of gear, talent and forge level adds to these stats. Health and Attack matter most.", true, "stats")
		6:
			_say("Good luck, champion! Tap CLOSE.", false, "close")
		7:
			Data.S["tut_bag"] = true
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
	elif step == 5:
		_go(6)

func _check(panel: String) -> void:
	match step:
		0:
			if panel == "bag":
				_go(1)
		1:
			if panel != "bag":
				_go(0)
			else:
				var f: Dictionary = Data.find_item(String(main.get("sel")))
				if not f.is_empty() and not bool(f["eq"]):
					_go(2)
		2:
			if panel != "bag":
				_go(0)
			else:
				var f: Dictionary = Data.find_item(item_id)
				if not f.is_empty() and bool(f["eq"]):
					_go(3)
				elif String(main.get("sel")) != item_id:
					_go(1)
		3:
			if panel != "bag":
				_go(4)
		4:
			if panel == "hero":
				_go(5)
		5:
			if panel != "hero":
				_go(4)
		6:
			if panel != "hero":
				_go(7)

func _find(key: String) -> Control:
	var wb = main.get("win_box")
	match key:
		"tab":
			return _find_button(main, func(b: Button): return b.text == "Bag" and b.icon != null)
		"item":
			var flow := _find_ctrl(wb, func(c: Control): return c is HFlowContainer)
			var i := _wearable()
			if flow != null and i >= 0 and i < flow.get_child_count():
				return flow.get_child(i) as Control
			return null
		"equip":
			return _find_button(wb, func(b: Button): return b.text == "EQUIP" and not b.disabled)
		"card":
			return _find_button(wb, func(b: Button): return b.text.begins_with("NEEDS LEVEL"))
		"close":
			return _find_button(wb, func(b: Button): return b.text == "CLOSE")
		"hero":
			return _find_button(main, func(b: Button): return b.text == "Hero" and b.icon != null and not wb.is_ancestor_of(b))
		"stats":
			return _find_ctrl(wb, func(c: Control): return c is GridContainer and (c as GridContainer).columns == 2 and c.get_parent() is PanelContainer)
	return null
