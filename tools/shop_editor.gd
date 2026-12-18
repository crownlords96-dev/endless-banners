## Shop page: opened from the Rig Editor ("Shop page..." button).
## Every card of the Crown Treasury store: show or hide it, change its name,
## words, tier and price, give it a new card picture (PNG) or an animated card
## (GIF), add new characters as store leaders with their class and
## civilization, change the Store gold swords (and add new ones through the
## Weapons list), the store's moves, the words and colour of its buttons and
## its category tabs. Save writes scripts/shop_edits.gd, which ShopCfg applies
## on top of the store's own values.
extends Window

const EDITS_PATH := "res://scripts/shop_edits.gd"
const CARD_DIR := "res://assets/art/store_cards"
const UNIT_DIR := "res://assets/art/units"
const CATS := [["leaders", "Leaders & War Chests"], ["weapons", "Weapon finishes"], ["gold", "Gold swords"],
	["effects", "Effects"], ["moves", "Moves"], ["theme", "Buttons & theme"], ["tabs", "Store tabs"]]
const TIER_N := ["Epic", "Legendary", "Mythic", "Royal"]
const CLASSES := ["knight", "infantry", "spears", "shooters", "armored"]
const TABS_FALLBACK := [["chests", "Chests"], ["leaders", "Leaders"], ["weapons", "Weapons"], ["moves", "Moves"], ["effects", "Effects"]]

var host: Node          # the Rig Editor (for upload)
var ed := {}            # working copy of shop_edits.gd E
var dirty := false
var cat := "leaders"
var cur := ""           # selected item: leader id, or a store id (wsk_, gold_, wfx_, mv_)
var ids: Array = []
var loading := false
var work: Thread        # python / import running for a card
var work_done: Callable

var cat_list := ItemList.new()
var item_list := ItemList.new()
var list_tools := HBoxContainer.new()
var form := VBoxContainer.new()
var note := Label.new()
var save_btn: Button
var thumbs := {}        # card key -> small texture for the list

func _ready() -> void:
	title = "Shop page"
	size = Vector2i(1180, 900)
	wrap_controls = false
	close_requested.connect(_close)
	ed = _read_edits()
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.12, 0.11)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var outer := VBoxContainer.new()
	outer.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer.offset_left = 10
	outer.offset_top = 10
	outer.offset_right = -10
	outer.offset_bottom = -10
	add_child(outer)
	var root := HBoxContainer.new()
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)
	outer.add_child(root)

	# ---- left: categories ----
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 190
	root.add_child(left)
	_head(left, "Store")
	for c in CATS:
		cat_list.add_item(String(c[1]))
	cat_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cat_list.item_selected.connect(func(i): _set_cat(String(CATS[i][0])))
	left.add_child(cat_list)

	# ---- middle: the cards of the category ----
	var mid := VBoxContainer.new()
	mid.custom_minimum_size.x = 330
	root.add_child(mid)
	mid.add_child(list_tools)
	item_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_list.fixed_icon_size = Vector2i(64, 36)
	item_list.item_selected.connect(func(i): _select(String(ids[i])))
	mid.add_child(item_list)

	# ---- right: the form ----
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(sc)
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	sc.add_child(form)

	# ---- bottom: note + save ----
	note.autowrap_mode = TextServer.AUTOWRAP_WORD
	note.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	outer.add_child(note)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	outer.add_child(brow)
	save_btn = _btn(brow, "Save shop", _save)
	save_btn.custom_minimum_size = Vector2(150, 40)
	if host != null and host.has_method("_upload"):
		_btn(brow, "Save + upload to GitHub", func():
			_save()
			host._upload())
	_btn(brow, "Open the game", func():
		_save()
		if EditIO.web():
			WebTools.back_to_game()
		else:
			OS.create_process(OS.get_executable_path(), ["--path", ProjectSettings.globalize_path("res://")]))
	_btn(brow, "Close", _close)

	_apply()
	cat_list.select(0)
	_set_cat("leaders")
	popup_centered()

func _process(_dt: float) -> void:
	if work != null and not work.is_alive():
		var out = work.wait_to_finish()
		work = null
		var cb := work_done
		work_done = Callable()
		if cb.is_valid():
			cb.call(out)

# ---------------- data ----------------
func _read_edits() -> Dictionary:
	var e: Dictionary = ShopCfg.edits().duplicate(true)
	for k in ["items", "cards", "leaders", "theme", "tabs"]:
		if not e.has(k) or typeof(e[k]) != TYPE_DICTIONARY:
			e[k] = {}
	if not e.has("hide") or typeof(e["hide"]) != TYPE_ARRAY:
		e["hide"] = []
	return e

## Let the game's store code see the unsaved changes (names, tiers, new leaders).
func _apply() -> void:
	ShopCfg.use(ed)
	Treasury.reload()
	Data.build_weapons()

func _changed() -> void:
	dirty = true
	save_btn.text = "Save shop  *"
	_apply()
	_refresh_row()

func _iget(pid: String, k: String, def = ""):
	var v = ed["items"].get(pid, {}).get(k, null)
	return def if v == null else v

func _iset(pid: String, k: String, v) -> void:
	if loading:
		return
	var it: Dictionary = ed["items"].get(pid, {})
	if v == null or (v is String and String(v).strip_edges() == ""):
		it.erase(k)
	else:
		it[k] = v
	if it.is_empty():
		ed["items"].erase(pid)
	else:
		ed["items"][pid] = it
	_changed()

func _shown(pid: String) -> bool:
	return not pid in ed["hide"]

func _show(pid: String, on: bool) -> void:
	if loading:
		return
	ed["hide"].erase(pid)
	if not on:
		ed["hide"].append(pid)
	_changed()

func _is_new(id: String) -> bool:
	return ed["leaders"].has(id)

## A new character's own field (they live in "leaders", not "items").
func _lset(id: String, k: String, v) -> void:
	if loading:
		return
	ed["leaders"][id][k] = v
	_changed()

func _card_key(pid: String) -> String:
	if pid.begins_with("wsk_") or pid.begins_with("gold_"):
		return "w_" + pid.get_slice("_", 1)
	return pid

func _card_path(key: String, anim := false) -> String:
	return "%s/%s%s.png" % [CARD_DIR, key, "_anim" if anim else ""]

func _has_file(res: String) -> bool:
	return EditIO.exists(res)

func _load_tex(res: String) -> Texture2D:
	if not EditIO.exists(res):
		return null
	var im := EditIO.image(res)
	return ImageTexture.create_from_image(im) if im != null else null

func _anim_of(key: String) -> Array:
	var a: Array = ed["cards"].get(key, [])
	if a.is_empty():
		var base: Dictionary = load("res://scripts/main.gd").get_script_constant_map().get("CARD_ANIM", {})
		a = base.get(key, [])
	return a

# ---------------- lists ----------------
func _set_cat(c: String) -> void:
	cat = c
	for ch in list_tools.get_children():
		ch.queue_free()
	match c:
		"leaders":
			_btn(list_tools, "New character...", _new_char_form)
		"gold":
			_btn(list_tools, "New store sword...", _new_sword)
	_fill()
	if ids.is_empty():
		cur = ""
		_build_form()
	else:
		item_list.select(0)
		_select(String(ids[0]))

func _fill() -> void:
	item_list.clear()
	ids = []
	match cat:
		"leaders":
			for id in Treasury.LEADER_ORDER:
				ids.append(String(id))
		"weapons":
			for id in Treasury.WSKINS:
				ids.append("wsk_" + String(id))
		"gold":
			for w in Data.shop_swords():
				ids.append("gold_" + String(w["id"]))
		"effects":
			for id in Treasury.EFFECTS:
				ids.append("wfx_" + String(id))
		"moves":
			for m in Moves.SHOP:
				ids.append(String(m["pid"]))
		"theme":
			ids = ["theme"]
		"tabs":
			ids = ["tabs"]
	for id in ids:
		item_list.add_item("")
		_row(item_list.item_count - 1, String(id))

func _row(i: int, id: String) -> void:
	var txt := ""
	var hidden := false
	var key := ""
	match cat:
		"leaders":
			var l: Dictionary = Treasury.LEADERS.get(id, {})
			txt = "%s   [%s]" % [String(l.get("n", id)), TIER_N[clampi(int(l.get("tier", 0)), 0, 3)]]
			if _is_new(id):
				txt = "NEW  " + txt
			hidden = not _shown("ldr_" + id) and not _shown("pack_" + id)
			key = id
			if not _has_file(_card_path(id)):
				txt += "   (no card: not in store)"
		"weapons", "effects":
			var it := Treasury.item(id)
			txt = "%s   %s" % [String(it.get("n", id)), String(it.get("price", ""))]
			hidden = not _shown(id)
			key = _card_key(id) if cat == "weapons" else ""
		"gold":
			var w := Data.arm_find(id.trim_prefix("gold_"))
			txt = "%s   %s gold" % [String(w.get("n", id)), str(w.get("gold", 0))]
			hidden = not _shown(id)
			key = _card_key(id)
		"moves":
			var m := Moves.by_pid(id)
			txt = "%s   %s" % [String(ShopCfg.val(id, "n", m.get("n", id))), Store.price(id)]
			hidden = not _shown(id)
		"theme":
			txt = "Buttons: words and colour"
		"tabs":
			txt = "Category tabs: names and which show"
	if hidden:
		txt = "(hidden)  " + txt
	item_list.set_item_text(i, txt)
	item_list.set_item_custom_fg_color(i, Color(0.6, 0.6, 0.6) if hidden else Color(1, 0.95, 0.85))
	if key != "":
		item_list.set_item_icon(i, _thumb(key))

func _thumb(key: String) -> Texture2D:
	if thumbs.has(key):
		return thumbs[key]
	var t: Texture2D = null
	if EditIO.exists(_card_path(key)):
		var im := EditIO.image(_card_path(key))
		if im != null:
			im.resize(128, 72, Image.INTERPOLATE_BILINEAR)
			t = ImageTexture.create_from_image(im)
	thumbs[key] = t
	return t

func _refresh_row() -> void:
	var i := ids.find(cur)
	if i >= 0 and i < item_list.item_count:
		_row(i, cur)

func _select(id: String) -> void:
	cur = id
	_build_form()

# ---------------- forms ----------------
func _clear_form() -> void:
	for c in form.get_children():
		form.remove_child(c)
		c.queue_free()

func _build_form() -> void:
	_clear_form()
	loading = true
	match cat:
		"leaders": _form_leader()
		"weapons": _form_item("wsk")
		"gold": _form_gold()
		"effects": _form_item("wfx")
		"moves": _form_move()
		"theme": _form_theme()
		"tabs": _form_tabs()
	loading = false

func _form_leader() -> void:
	if cur == "" or not Treasury.LEADERS.has(cur):
		return
	var id := cur
	var l: Dictionary = Treasury.LEADERS[id]
	var mine := _is_new(id)
	var base: Dictionary = Treasury.BASE_LEADERS.get(id, {})
	_head(form, "%s  (%s)%s" % [String(l["n"]), id, "  NEW CHARACTER" if mine else ""])
	_card_box(id, "This card is shown in the Leaders tab and the Chests tab. Without a card the leader is not in the store.")
	var sh := HBoxContainer.new()
	form.add_child(sh)
	_check(sh, "Show leader card (Leaders tab)", _shown("ldr_" + id), func(on): _show("ldr_" + id, on))
	_check(sh, "Show War Chest (Chests tab)", _shown("pack_" + id), func(on): _show("pack_" + id, on))
	var g := _grid()
	if mine:
		_line(g, "Name", String(l["n"]), "", func(t): _lset(id, "n", t))
		_line(g, "Short name", String(l["s"]), "", func(t): _lset(id, "s", t))
		_line(g, "Title (under the name)", String(l["t"]), "", func(t): _lset(id, "t", t))
	else:
		_line(g, "Name", String(_iget("ldr_" + id, "n")), String(base["n"]), func(t): _iset("ldr_" + id, "n", t))
		_line(g, "Short name", String(_iget("ldr_" + id, "s")), String(base["s"]), func(t): _iset("ldr_" + id, "s", t))
		_line(g, "Title (under the name)", String(_iget("ldr_" + id, "t")), String(base["t"]), func(t): _iset("ldr_" + id, "t", t))
	var cls_names := CLASSES.map(func(c): return String(Data.CL[c]["n"]))
	var champ_fixed := bool(base.get("champ", false))
	var cp := _pick(g, "Class", cls_names, CLASSES.find(String(l["cls"])), func(i):
		if mine:
			_lset(id, "cls", CLASSES[i])
		else:
			_iset("ldr_" + id, "cls", CLASSES[i]))
	cp.disabled = champ_fixed
	if champ_fixed:
		cp.tooltip_text = "A built-in champion's drawn hero belongs to this class."
	_pick(g, "Tier", TIER_N, int(l["tier"]), func(i):
		if mine:
			_lset(id, "tier", i)
		else:
			_iset("ldr_" + id, "tier", i))
	var civs := ShopCfg.civs()
	var civ_names := ["(none)"] + civs.map(func(c): return String(c["n"]))
	var ci := civs.map(func(c): return String(c["id"])).find(String(l.get("civ", ""))) + 1
	_pick(g, "Civilization", civ_names, ci, func(i):
		var v = "" if i == 0 else String(civs[i - 1]["id"])
		if mine:
			_lset(id, "civ", v)
		else:
			_iset("ldr_" + id, "civ", v))
	var lp: String = Treasury.PRICES["ldr"][int(l["tier"])]
	var pp: String = Treasury.PRICES["pack"][int(l["tier"])]
	_line(g, "Leader price", String(_iget("ldr_" + id, "price")), lp + " gems  (tier price)", func(t): _iset("ldr_" + id, "price", _money(t)))
	_line(g, "War Chest price", String(_iget("pack_" + id, "price")), pp + " gems  (tier price)", func(t): _iset("pack_" + id, "price", _money(t)))
	if mine:
		_line(g, "War Chest name", String(l["pack"]), "", func(t): _lset(id, "pack", t))
	else:
		_line(g, "War Chest name", String(_iget("pack_" + id, "n")), String(base["pack"]), func(t): _iset("pack_" + id, "n", t))
	if mine:
		var wk: Array = Treasury.WSKINS.keys()
		_pick(g, "Weapon finish in the chest", wk.map(func(k): return String(Treasury.WSKINS[k]["n"])), wk.find(String(l["w"])),
			func(i): _lset(id, "w", String(wk[i])))
		var fk: Array = Treasury.EFFECTS.keys()
		_pick(g, "Effect in the chest", fk.map(func(k): return String(Treasury.EFFECTS[k]["n"])), fk.find(String(l["fx"])),
			func(i): _lset(id, "fx", String(fk[i])))
		_pick(g, "Signature strike", ["(none)", "Twin cut (Ashkar)", "Comet (Nox)", "Orb (Sable)", "Reap (Morvane)", "Quake (Tharok)"],
			maxi(0, ShopCfg.SIGS.find(String(l.get("sig", "")))), func(i): _lset(id, "sig", ShopCfg.SIGS[i]))
	_label(form, "Story")
	_text(form, String(l["d"]) if mine else String(_iget("ldr_" + id, "d")), "" if mine else String(base["d"]), func(t):
		if mine:
			_lset(id, "d", t)
		else:
			_iset("ldr_" + id, "d", t))
	if mine:
		_label(form, "Character rig: %s" % String(l.get("rig", "")))
		var pr := HBoxContainer.new()
		form.add_child(pr)
		var por := TextureRect.new()
		por.custom_minimum_size = Vector2(72, 96)
		por.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		por.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		por.texture = _load_tex("%s/%s.png" % [UNIT_DIR, String(l["rig"])])
		pr.add_child(por)
		_btn(pr, "Portrait from the rig", func(): _portrait(id))
		_btn(pr, "Upload portrait picture...", func(): _file(["*.png ; PNG picture"], func(f):
			var im := Image.load_from_file(f)
			if im != null:
				im.save_png(EditIO.fs_w("%s/%s.png" % [UNIT_DIR, String(l["rig"])]))
				ed["leaders"][id]["own_pic"] = true
				_changed()
				_build_form()))
		var del := _btn(form, "Delete this character from the store", func():
			ed["leaders"].erase(id)
			for p in ["ldr_" + id, "pack_" + id]:
				ed["items"].erase(p)
				ed["hide"].erase(p)
			_changed()
			_set_cat("leaders"))
		del.add_theme_color_override("font_color", Color(1, 0.5, 0.45))

func _form_item(kind: String) -> void:
	if cur == "":
		return
	var pid := cur
	var it := Treasury.item(pid)
	var src: Dictionary = Treasury.WSKINS[pid.substr(4)] if kind == "wsk" else Treasury.EFFECTS[pid.substr(4)]
	_head(form, "%s  (%s)" % [String(it["n"]), pid])
	if kind == "wsk":
		_card_box(_card_key(pid), "A painted card shows this weapon as a wide card in the Weapons tab. Without one it is a small tile.")
	_check(form, "Show in the store", _shown(pid), func(on): _show(pid, on))
	var g := _grid()
	_line(g, "Name", String(_iget(pid, "n")), String(src["n"]), func(t): _iset(pid, "n", t))
	_pick(g, "Tier", TIER_N, int(it["tier"]), func(i): _iset(pid, "tier", null if i == int(src["tier"]) else i))
	_line(g, "Price", String(_iget(pid, "price")), String(Treasury.PRICES[kind][int(it["tier"])]) + " gems  (tier price)", func(t): _iset(pid, "price", _money(t)))
	_label(form, "Words")
	_text(form, String(_iget(pid, "d")), String(src["d"]), func(t): _iset(pid, "d", t))

func _form_gold() -> void:
	if cur == "":
		return
	var pid := cur
	var w := Data.arm_find(pid.trim_prefix("gold_"))
	var base_gold := int(w.get("gold", 0))
	if ed["items"].get(pid, {}).has("price"):
		base_gold = int(_find_sword_gold(pid.trim_prefix("gold_")))
	_head(form, "%s  (%s)" % [String(w.get("n", pid)), pid])
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(60, 200)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = _load_tex(Data.arm_icon(w)) if not w.is_empty() else null
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	form.add_child(top)
	top.add_child(pic)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(right)
	var keep := form
	form = right
	_card_box(_card_key(pid), "The wide card of this sword in the Weapons tab. The sword itself (picture, stats) is changed in the Weapons list.")
	form = keep
	_check(form, "Show in the store", _shown(pid), func(on): _show(pid, on))
	var g := _grid()
	_line(g, "Name", String(_iget(pid, "n")), String(w.get("n", "")), func(t): _iset(pid, "n", t))
	var sp := SpinBox.new()
	sp.min_value = 0
	sp.max_value = 999999
	sp.step = 100
	sp.value = int(_iget(pid, "price", base_gold))
	sp.value_changed.connect(func(v): _iset(pid, "price", int(v)))
	_field(g, "Price (gold coins)", sp)
	_label(form, "Words")
	_text(form, String(_iget(pid, "d")), "", func(t): _iset(pid, "d", t))
	_btn(form, "Change the sword itself in the Weapons list...", _new_sword)

## The gold price before the Shop page's change (Data.SW already has it applied).
func _find_sword_gold(id: String) -> int:
	for w in Data.SWORDS:
		if String(w["id"]) == id:
			return int(w.get("gold", 0))
	for w in Data.weapon_edits().get("add", []):
		if String(w.get("id", "")) == id:
			return int(w.get("gold", 0))
	return 0

func _form_move() -> void:
	if cur == "":
		return
	var pid := cur
	var m := Moves.by_pid(pid)
	_head(form, "%s  (%s)" % [String(m["n"]), pid])
	_check(form, "Show in the store", _shown(pid), func(on): _show(pid, on))
	var g := _grid()
	_line(g, "Name", String(_iget(pid, "n")), String(m["n"]), func(t): _iset(pid, "n", t))
	_line(g, "Price", String(_iget(pid, "price")), String(load("res://scripts/store.gd").get_script_constant_map().get("MOVE_PRICES", {}).get(pid, "300")) + " gems", func(t): _iset(pid, "price", _money(t)))
	_label(form, "Words")
	_text(form, String(_iget(pid, "d")), String(m["d"]), func(t): _iset(pid, "d", t))
	_label(form, "The move itself (hits, power, animation) is changed in the Rig Editor's moves.")

func _form_theme() -> void:
	_head(form, "Store buttons")
	var th: Dictionary = ed["theme"]
	var g := _grid()
	var sk: Array = ShopCfg.SKINS.keys()
	_pick(g, "Button colour", sk.map(func(k): return String(ShopCfg.SKINS[k][0])), maxi(0, sk.find(String(th.get("skin", "gold")))), func(i):
		if String(sk[i]) == "gold":
			ed["theme"].erase("skin")
		else:
			ed["theme"]["skin"] = String(sk[i])
		_changed()
		_build_form())
	var tc := ColorPickerButton.new()
	tc.custom_minimum_size = Vector2(120, 30)
	tc.color = ShopCfg.skin()[1]
	tc.color_changed.connect(func(c):
		ed["theme"]["text"] = "#" + c.to_html(false)
		_changed()
		_preview_buttons())
	var trow := HBoxContainer.new()
	trow.add_child(tc)
	_btn(trow, "Default", func():
		ed["theme"].erase("text")
		_changed()
		_build_form())
	_field(g, "Text colour", trow)
	_label(form, "Words on the buttons (empty = the game's own word)")
	var g2 := _grid()
	var labels: Dictionary = th.get("labels", {})
	for k in ShopCfg.LABELS:
		_line(g2, k, String(labels.get(k, "")), k, func(t):
			var lb: Dictionary = ed["theme"].get("labels", {})
			if t.strip_edges() == "":
				lb.erase(k)
			else:
				lb[k] = t.strip_edges()
			if lb.is_empty():
				ed["theme"].erase("labels")
			else:
				ed["theme"]["labels"] = lb
			_changed()
			_preview_buttons())
	_label(form, "Preview")
	var pv := HFlowContainer.new()
	pv.name = "Preview"
	pv.add_theme_constant_override("h_separation", 10)
	form.add_child(pv)
	_preview_buttons()
	_label(form, "Gold (victory page) is the game's button theme. The colours tint the same gold plate.")

func _preview_buttons() -> void:
	var pv := form.get_node_or_null("Preview")
	if pv == null:
		return
	for c in pv.get_children():
		c.queue_free()
	var sk := ShopCfg.skin()
	for t in ["Details", "Buy · $4.99", "Wear", "✓ In use", "Owned"]:
		var b := Button.new()
		b.text = ShopCfg.label(t).to_upper()
		b.custom_minimum_size = Vector2(0, 40)
		var lit: bool = t in ["Details", "Buy · $4.99", "Wear"]
		var st := StyleBoxTexture.new()
		st.texture = load("res://assets/art/ui/%s.png" % ("btn_plate_lit" if lit else "btn_plate"))
		st.texture_margin_left = 24
		st.texture_margin_right = 24
		st.texture_margin_top = 18
		st.texture_margin_bottom = 18
		st.content_margin_left = 30
		st.content_margin_right = 30
		st.modulate_color = sk[0]
		for stn in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(stn, st)
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(fc, sk[1])
		pv.add_child(b)

func _form_tabs() -> void:
	_head(form, "Store tabs (the categories down the left side)")
	var tabs: Array = load("res://scripts/main.gd").get_script_constant_map().get("TR_TABS", TABS_FALLBACK)
	var g := _grid()
	for tb in tabs:
		var tid := String(tb[0])
		var row := HBoxContainer.new()
		var le := LineEdit.new()
		le.custom_minimum_size.x = 220
		le.placeholder_text = String(tb[1])
		le.text = String(ed["tabs"].get(tid, {}).get("n", ""))
		le.text_changed.connect(func(t): _tab_set(tid, "n", t.strip_edges()))
		row.add_child(le)
		var cb := CheckBox.new()
		cb.text = "Show"
		cb.button_pressed = not bool(ed["tabs"].get(tid, {}).get("hide", false))
		cb.toggled.connect(func(on): _tab_set(tid, "hide", not on))
		row.add_child(cb)
		_field(g, String(tb[1]), row)

func _tab_set(tid: String, k: String, v) -> void:
	if loading:
		return
	var t: Dictionary = ed["tabs"].get(tid, {})
	if v == null or v == "" or v == false:
		t.erase(k)
	else:
		t[k] = v
	if t.is_empty():
		ed["tabs"].erase(tid)
	else:
		ed["tabs"][tid] = t
	_changed()

# ---------------- cards ----------------
## The card picture (animated when it has a GIF) with its upload buttons.
func _card_box(key: String, hint: String) -> void:
	var anim := _anim_of(key)
	var still := _has_file(_card_path(key))
	var has_anim := not anim.is_empty() and _has_file(_card_path(key, true))
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(416, 234)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture = _anim_tex(key, anim) if has_anim else _load_tex(_card_path(key))
	var pc := PanelContainer.new()
	pc.add_child(pic)
	form.add_child(pc)
	if not still:
		var nl := Label.new()
		nl.text = "No card picture yet."
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pc.add_child(nl)
	_label(form, hint)
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	form.add_child(r)
	_btn(r, "Upload card (PNG / JPG or GIF)...", func(): _file(["*.png, *.jpg, *.jpeg, *.webp, *.gif ; Card pictures and GIFs"],
		func(f): _make_card(f, key)))
	if has_anim:
		var ms := SpinBox.new()
		ms.min_value = 20
		ms.max_value = 1000
		ms.step = 10
		ms.suffix = "ms a frame"
		ms.value = int(anim[1])
		ms.value_changed.connect(func(v):
			ed["cards"][key] = [int(anim[0]), int(v)]
			_changed())
		r.add_child(ms)
		_btn(r, "Stop the GIF (still card)", func():
			ed["cards"][key] = [0, 0]
			_changed()
			_build_form())
	elif not anim.is_empty() and int(anim[0]) == 0 and _has_file(_card_path(key, true)):
		_btn(r, "Play the GIF again", func():
			ed["cards"].erase(key)
			if _anim_of(key).is_empty():
				note.text = "Upload the GIF again to play it."
			_changed()
			_build_form())
	if still:
		_btn(r, "Remove card", func():
			for p in [_card_path(key), _card_path(key, true)]:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
			ed["cards"].erase(key)
			thumbs.erase(key)
			_changed()
			note.text = "Card removed. Leaders without a card are not shown in the store."
			_build_form())

func _anim_tex(key: String, anim: Array) -> Texture2D:
	var sheet := EditIO.image(_card_path(key, true))
	if sheet == null:
		return null
	var n := mini(int(anim[0]), (sheet.get_width() / 400) * (sheet.get_height() / 225))
	if n <= 0:
		return null
	var order: Array[int] = []
	for i in n:
		order.append(i)
	for i in range(n - 2, 0, -1):
		order.append(i)
	var at := AnimatedTexture.new()
	at.frames = mini(order.size(), AnimatedTexture.MAX_FRAMES)
	for j in at.frames:
		var i := order[j]
		at.set_frame_texture(j, ImageTexture.create_from_image(sheet.get_region(Rect2i((i % 6) * 400, (i / 6) * 225, 400, 225))))
		at.set_frame_duration(j, float(anim[1]) / 1000.0)
	return at

## python tools/shop_card.py cuts the picture or GIF into the card files.
func _make_card(src: String, key: String) -> void:
	if work != null:
		note.text = "Still making the last card, wait a moment."
		return
	if EditIO.web():
		# no Python in the browser: the picture goes to Claude, who makes the card
		EditIO.queue_tool("shop_card.py", [src, key])
		note.text = "Picture saved for Claude to make the card. Press Save, then Send to Claude."
		return
	note.text = "Making the card from %s ..." % src.get_file()
	var py := _python()
	var script := ProjectSettings.globalize_path("res://tools/shop_card.py")
	work = Thread.new()
	work_done = func(res: Array):
		var code: int = res[0]
		var out := String(res[1])
		if code != 0:
			note.text = "Could not make the card: " + out.strip_edges().right(300)
			return
		var m := RegEx.create_from_string("FRAMES (\\d+) MS (\\d+)").search(out)
		if m != null:
			ed["cards"][key] = [int(m.get_string(1)), int(m.get_string(2))]
			note.text = "GIF card made: %s frames. Save to keep it." % m.get_string(1)
		else:
			note.text = "Card picture made. Save to keep it."
		thumbs.erase(key)
		_changed()
		_build_form()
		_import()
	work.start(func() -> Array:
		var o := []
		var c := OS.execute(py, [script, src, key], o, true)
		return [c, "\n".join(o)])

## Let Godot import the new pictures so the game can load them.
func _import() -> void:
	if EditIO.web():  # the browser reads new files straight away, nothing to import
		return
	var proj := ProjectSettings.globalize_path("res://")
	var t := Thread.new()
	t.start(func(): OS.execute(OS.get_executable_path(), ["--headless", "--path", proj, "--import"], [], true))
	# joined when the window closes; it only imports
	set_meta("import_thread", t)

func _python() -> String:
	var p := OS.get_environment("LOCALAPPDATA").path_join("Programs/Python/Python312/python.exe")
	return p if FileAccess.file_exists(p) else "python"

# ---------------- new characters ----------------
func _new_char_form() -> void:
	item_list.deselect_all()
	cur = ""
	_clear_form()
	_head(form, "New character for the store")
	_label(form, "Make the character first with \"New character...\" in the Rig Editor, then pick its rig here.")
	var g := _grid()
	var rigs: Array = []
	for r in RigData.RIGS.keys():
		if String(RigData.RIGS[r].get("view", "side")) == "side" and not String(r).begins_with("hero_"):
			rigs.append(String(r))
	rigs.sort()
	var rp := OptionButton.new()
	for r in rigs:
		rp.add_item(r)
	_field(g, "Character rig", rp)
	var idl := LineEdit.new()
	idl.placeholder_text = "saladin"
	_field(g, "Store id (small letters)", idl)
	var nm := LineEdit.new()
	nm.placeholder_text = "Saladin the Lion of the Desert"
	_field(g, "Name", nm)
	var cp := OptionButton.new()
	for c in CLASSES:
		cp.add_item(String(Data.CL[c]["n"]))
	_field(g, "Class", cp)
	var civs := ShopCfg.civs()
	var cv := OptionButton.new()
	cv.add_item("(none)")
	for c in civs:
		cv.add_item(String(c["n"]))
	_field(g, "Civilization", cv)
	var tp := OptionButton.new()
	for t in TIER_N:
		tp.add_item(t)
	tp.select(3)
	_field(g, "Tier", tp)
	var pick_rig := func(i: int):
		var r := String(rigs[i]) if i >= 0 and i < rigs.size() else ""
		idl.text = r.trim_prefix("ldr_").trim_prefix("foe_").trim_prefix("npc_")
		var gm: Dictionary = EditIO.tweaks().get(r, {}).get("_game", {})
		if gm.has("cls"):
			cp.select(maxi(0, CLASSES.find(String(gm["cls"]))))
		if gm.has("civ"):
			cv.select(civs.map(func(c): return String(c["id"])).find(String(gm["civ"])) + 1)
	rp.item_selected.connect(pick_rig)
	if not rigs.is_empty():
		pick_rig.call(0)
	var add := _btn(form, "Add to the store", func():
		var id := idl.text.strip_edges().to_lower()
		if RegEx.create_from_string("^[a-z][a-z0-9_]{1,30}$").search(id) == null:
			note.text = "Store id: small English letters, numbers and _ only."
			return
		if Treasury.LEADERS.has(id):
			note.text = "\"%s\" is already in the store. Choose another id." % id
			return
		if rigs.is_empty():
			note.text = "No character rig to use yet."
			return
		var cls: String = CLASSES[cp.selected]
		var w := "soulreaper"
		var fx := "solar"
		for k in Treasury.WSKINS:
			if String(Treasury.WSKINS[k]["cls"]) == cls:
				w = String(k)
				break
		var n := nm.text.strip_edges() if nm.text.strip_edges() != "" else id.capitalize()
		var l := {"n": n, "s": n.get_slice(" ", 0), "cls": cls, "tier": tp.selected, "t": "", "d": "",
			"champ": true, "sig": "", "look": {}, "w": w, "fx": fx, "pack": n.get_slice(" ", 0) + " War Chest",
			"rig": String(rigs[rp.selected])}
		if cv.selected > 0:
			l["civ"] = String(civs[cv.selected - 1]["id"])
		ed["leaders"][id] = l
		_changed()
		cat = "leaders"
		_fill()
		var i := ids.find(id)
		item_list.select(i)
		_select(id)
		if not _has_file("%s/%s.png" % [UNIT_DIR, l["rig"]]):
			_portrait(id)
		note.text = "Added. Now upload the character's card (PNG or GIF): without a card it is not shown in the store.")
	add.custom_minimum_size.y = 40

## A still picture of the character's rig standing, for the store's popups.
func _portrait(id: String) -> void:
	var rid := Treasury.rig_of(id)
	if not Rig.has_rig(rid) and not RigData.RIGS.has(rid):
		note.text = "No rig called " + rid
		return
	# never paint over a game character's own drawn picture
	if _has_file("%s/%s.png" % [UNIT_DIR, rid]) and not bool(ed["leaders"].get(id, {}).get("own_pic", false)):
		note.text = "%s already has its own picture; it is kept." % rid
		return
	if ed["leaders"].has(id):
		ed["leaders"][id]["own_pic"] = true
	var vp := SubViewport.new()
	vp.size = Vector2i(288, 384)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var r := Rig.new()
	r.build(rid)
	var sc := 384.0 * 0.82 / maxf(1.0, r.height)
	r.scale = Vector2(sc, sc)
	r.position = Vector2(144, 384 * 0.96)
	vp.add_child(r)
	r.pose("idle", 0.0, 0.0)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image()
	vp.queue_free()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(UNIT_DIR))
	im.save_png(EditIO.fs_w("%s/%s.png" % [UNIT_DIR, rid]))
	note.text = "Portrait made from the rig."
	if cur == id:
		_build_form()

# ---------------- swords ----------------
## New Store swords are made in the Weapons list ("Store only" ticked).
func _new_sword() -> void:
	if not ResourceLoader.exists("res://tools/weapon_editor.gd"):
		note.text = "The Weapons list is not in this copy of the game yet."
		return
	var we: Window = load("res://tools/weapon_editor.gd").new()
	we.host = host
	we.close_requested.connect(func():
		Data.build_weapons()
		if cat == "gold":
			_set_cat("gold"))
	add_child(we)
	note.text = "In the Weapons list: add or copy an Infantry sword and tick \"Store only\". Save there, then it shows here."

# ---------------- save ----------------
func _save() -> void:
	var txt := "## Written by the Rig Editor's Shop page (tools/shop_editor.gd). ShopCfg reads it\n"
	txt += "## and the store applies it on top of its own cards, prices and buttons.\n"
	txt += "## Edit it there, not by hand.\n"
	txt += "extends RefCounted\n\nconst E := " + JSON.stringify(_clean(ed), "\t", false) + "\n"
	var f := EditIO.open_write(EDITS_PATH)
	if f == null:
		note.text = "Could not write " + EDITS_PATH
		return
	f.store_string(txt)
	f.close()
	dirty = false
	save_btn.text = "Save shop"
	note.text = "Saved. The store uses these changes from the game's next run."

## JSON keeps whole numbers as whole numbers in the saved file.
func _clean(v):
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = _clean(v[k])
		return o
	if v is Array:
		return v.map(func(x): return _clean(x))
	if v is float and is_equal_approx(v, roundf(v)):
		return int(v)
	return v

func _close() -> void:
	if dirty:
		_save()
	if has_meta("import_thread"):
		var t: Thread = get_meta("import_thread")
		if t.is_started():
			t.wait_to_finish()
	if work != null:
		work.wait_to_finish()
	# the Rig Editor keeps running: read the saved store again
	ShopCfg.forget()
	Treasury.reload()
	queue_free()

# ---------------- small UI helpers ----------------
## A price typed on the page: gems ("300"). A "$2.99" price still works (= 300 gems).
func _money(t: String) -> String:
	var s := t.strip_edges().replace(",", "")
	if s == "":
		return ""
	if s.begins_with("$"):
		return str(Store.to_gems(s))
	return str(maxi(0, s.to_int()))

func _head(box: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color(1, 0.85, 0.45))
	box.add_child(l)

func _label(box: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	box.add_child(l)

func _btn(box: Control, t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.pressed.connect(cb)
	box.add_child(b)
	return b

func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 4)
	form.add_child(g)
	return g

func _field(g: GridContainer, t: String, c: Control) -> void:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size.x = 190
	g.add_child(l)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_child(c)

func _line(g: GridContainer, t: String, val: String, ph: String, cb: Callable) -> LineEdit:
	var le := LineEdit.new()
	le.text = val
	le.placeholder_text = ph
	le.text_changed.connect(cb)
	_field(g, t, le)
	return le

func _pick(g: GridContainer, t: String, items: Array, sel: int, cb: Callable) -> OptionButton:
	var ob := OptionButton.new()
	for it in items:
		ob.add_item(String(it))
	ob.select(clampi(sel, 0, items.size() - 1))
	ob.item_selected.connect(cb)
	_field(g, t, ob)
	return ob

func _check(box: Control, t: String, on: bool, cb: Callable) -> CheckBox:
	var c := CheckBox.new()
	c.text = t
	c.button_pressed = on
	c.toggled.connect(cb)
	box.add_child(c)
	return c

func _text(box: Control, val: String, ph: String, cb: Callable) -> TextEdit:
	var te := TextEdit.new()
	te.text = val
	te.placeholder_text = ph
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.custom_minimum_size = Vector2(0, 80)
	te.text_changed.connect(func(): cb.call(te.text))
	box.add_child(te)
	return te

func _file(filters: Array, cb: Callable) -> void:
	var d = EditIO.file_dialog()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.filters = PackedStringArray(filters)
	d.use_native_dialog = true
	d.file_selected.connect(cb)
	add_child(d)
	d.popup_centered(Vector2i(900, 600))
