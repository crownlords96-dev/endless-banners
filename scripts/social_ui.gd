extends RefCounted
## Screens for profiles and chat. Built inside main.gd's window with its helpers.

const DIM := Color("#a9a293")
const GOLD := Color("#f2b03a")
const BAD := Color("#ff7a66")

var m: Node            # main.gd
var tab := "global"    # global | private | blocked
var dm_with := ""      # player id of the open private chat
var view_id := ""      # player id of the open profile card
var sel_msg := ""      # message id whose actions are shown
var list_box: VBoxContainer
var list_scroll: ScrollContainer
var input: LineEdit
var draft := {}        # profile editor draft

func _init(main: Node) -> void:
	m = main
	Social.changed.connect(_on_changed)

# ---------------------------------------------------------------- avatar
func avatar(icon: String, frame: String, size: float) -> PanelContainer:
	var fd := Social.frame_def(frame)
	var pc := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#2a1f3a")
	s.border_color = Color(String(fd["c"]))
	var bw := maxi(2, int(size / 16.0))
	s.set_border_width_all(bw)
	s.border_width_bottom = bw + maxi(1, int(bw / 2.0))
	s.border_blend = false
	s.set_corner_radius_all(int(size * 0.22))
	var g := int(fd["glow"])
	if g > 0:
		s.shadow_color = Color(String(fd["c"]), 0.55)
		s.shadow_size = maxi(2, int(g * size / 72.0))
	s.set_content_margin_all(bw)
	pc.add_theme_stylebox_override("panel", s)
	pc.custom_minimum_size = Vector2(size, size)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := TextureRect.new()
	t.texture = m.tex(Social.icon_path(icon))
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(t)
	var fp := Social.frame_pic(frame)
	if fp != null:
		# the picture frame lies over the portrait, which fills the frame's hole
		pc.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		pc.remove_child(t)
		var mg := MarginContainer.new()
		mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
			mg.add_theme_constant_override(k, int(size * Social.frame_hole(frame)))
		mg.add_child(t)
		pc.add_child(mg)
		var over := TextureRect.new()
		over.texture = fp
		over.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		over.stretch_mode = TextureRect.STRETCH_SCALE
		over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(over)
	return pc

func _flat_btn(child: Control, cb: Callable) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	var e := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, e)
	b.custom_minimum_size = child.custom_minimum_size
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	child.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(child)
	b.pressed.connect(Callable(m, "_on_btn").bind(cb))
	return b

## Own profile card used at the top of the Hero window.
func profile_card(p: Dictionary, own: bool) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(avatar(String(p["icon"]), String(p["frame"]), 80))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	var hd: Label = m.head(String(p["name"]))
	v.add_child(hd)
	var cls := String(p.get("cls", "knight"))
	var cn: String = Data.CL[cls]["n"] if Data.CL.has(cls) else cls
	var sub: Label = m.lbl("Level %d %s · Best stage %d · %s frame" % [int(p["lvl"]), cn, int(p.get("best", 0)), Social.frame_def(String(p["frame"]))["n"]], 14, DIM)
	v.add_child(sub)
	var bio := String(p.get("bio", ""))
	if bio == "" and own:
		bio = "No bio yet. Tap Edit profile to write one."
	if bio != "":
		var bl: Label = m.lbl("“%s”" % bio if String(p.get("bio", "")) != "" else bio, 15, Color("#e6dcff") if String(p.get("bio", "")) != "" else DIM)
		v.add_child(bl)
	h.add_child(v)
	return h

# ---------------------------------------------------------------- profile editor
func v_edit() -> void:
	if draft.is_empty():
		var me := Social.me()
		draft = {"name": me["name"], "bio": me["bio"], "icon": me["icon"], "frame": me["frame"]}
	m.panel = "profile"
	m.begin_win(false)
	m.add(m.head("Edit profile"))
	var prev := draft.duplicate()
	var me2 := Social.me()
	prev["lvl"] = me2["lvl"]
	prev["best"] = me2["best"]
	prev["cls"] = me2["cls"]
	m.add(m.profile_board(prev, true))
	# name
	m.add(m.lbl("Name", 15, DIM))
	var ne := LineEdit.new()
	ne.text = String(draft["name"])
	ne.max_length = Social.MAX_NAME
	ne.placeholder_text = "Hero name"
	# letters and numbers only: anything else is dropped as it is typed
	ne.text_changed.connect(func(t: String):
		var ok := Social.clean_name(t)
		if ok != t:
			var at := ne.caret_column - (t.length() - ok.length())
			ne.text = ok
			ne.caret_column = maxi(0, at)
		draft["name"] = ok)
	m.add(ne)
	# bio
	m.add(m.lbl("Bio (%d letters max)" % Social.MAX_BIO, 15, DIM))
	var be := LineEdit.new()
	be.text = String(draft["bio"])
	be.max_length = Social.MAX_BIO
	be.placeholder_text = "Tell other players about your hero"
	be.text_changed.connect(func(t: String): draft["bio"] = t)
	m.add(be)
	# icons
	m.add(m.head("Avatar", 18))
	m.add(_picker(Social.icons(), "icon"))
	m.add(m.head("Frame", 18))
	m.add(_picker(Social.FRAMES, "frame"))
	var r: HFlowContainer = m.row()
	r.add_child(m.btn("Save", _save_edit, "grn"))
	r.add_child(m.btn("Cancel", _cancel_edit, "alt"))
	m.add(r)
	m.add(m.head("Your data", 18))
	m.add(m.lbl("Delete your chat account, public profile and your chat messages from our servers. Your hero on this phone is kept.", 13, DIM))
	var dr: HFlowContainer = m.row()
	dr.add_child(m.btn("Delete my online data", _ask_delete, "red"))
	m.add(dr)

func _picker(list: Array, kind: String) -> Control:
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for d in list:
		var id := String(d["id"])
		var open := Social._req_ok(d["req"])
		var cell := VBoxContainer.new()
		cell.custom_minimum_size = Vector2(76, 0)
		cell.add_theme_constant_override("separation", 2)
		var av := avatar(id if kind == "icon" else String(draft["icon"]), id if kind == "frame" else "wood", 60)
		if not open:
			av.modulate = Color(0.35, 0.35, 0.4)
		var b := _flat_btn(av, _pick.bind(kind, id))
		b.disabled = not open
		b.tooltip_text = String(d["n"]) if open else Social.req_text(d["req"])
		var wrap := CenterContainer.new()
		wrap.add_child(b)
		if String(draft[kind]) == id:
			var mark := PanelContainer.new()
			mark.add_theme_stylebox_override("panel", m.sb("#3ee0b4", "#3ee0b4", 0, 1))
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mark.add_child(m.lbl("✓", 12, Color("#0b2a24"), null, false))
			mark.position = Vector2(48, -4)
			b.add_child(mark)
		cell.add_child(wrap)
		var nm: Label = m.lbl(String(d["n"]) if open else "🔒 " + Social.req_text(d["req"]), 11, Color.WHITE if open else DIM)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(nm)
		g.add_child(cell)
	return g

func _pick(kind: String, id: String) -> void:
	draft[kind] = id
	v_edit()

func _save_edit() -> void:
	# a new name is asked from the server first: one player per name
	var nm := String(draft["name"]).strip_edges()
	if Data.S != null and Social.name_key(nm) != Social.name_key(String(Data.S["name"])) or Social.name_fix():
		Social.claim_name(nm, func(e: String):
			if e != "":
				m.toast(e)
			else:
				_save_edit_done())
		return
	_save_edit_done()

func _save_edit_done() -> void:
	if draft.is_empty():
		return
	var err := Social.save_profile(String(draft["name"]), String(draft["bio"]), String(draft["icon"]), String(draft["frame"]))
	if err != "":
		m.toast(err)
		return
	draft = {}
	m.toast("Profile saved.")
	m.v_hero()

func _ask_delete() -> void:
	m.begin_win(false)
	m.add(m.head("Delete online data?", 20))
	m.add(m.lbl("This deletes your chat account, profile, name, bio and the messages you sent. It cannot be undone.", 14, BAD))
	var r: HFlowContainer = m.row()
	r.add_child(m.btn("Delete", _do_delete, "red"))
	r.add_child(m.btn("Cancel", v_edit, "alt"))
	m.add(r)

func _do_delete() -> void:
	m.toast("Deleting...")
	Social.delete_my_data(func(ok: bool):
		draft = {}
		m.toast("Your online data was deleted." if ok else "Could not reach the server. Try again later.")
		m.v_hero())

func _cancel_edit() -> void:
	draft = {}
	m.v_hero()

# ---------------------------------------------------------------- chat window
## WhatsApp-style colours (dark theme)
const WA_BG := "#0b141a"
const WA_BAR := "#202c33"
const WA_IN := "#202c33"
const WA_OUT := "#005c4b"
const WA_GREEN := "#00a884"
const WA_FIELD := "#2a3942"
const WA_TEXT := Color("#e9edef")
const WA_META := Color("#8696a0")
const WA_META_OUT := Color("#99beb7")
const WA_BLUE := Color("#53bdeb")
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

## Two little check marks drawn as lines (the pixel fonts have no ✓ glyph).
class Ticks extends Control:
	var col: Color
	func _init(c: Color) -> void:
		col = c
		custom_minimum_size = Vector2(16, 11)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_polyline(PackedVector2Array([Vector2(0.5, 5.5), Vector2(3.5, 8.5), Vector2(9.5, 1.5)]), col, 1.6, true)
		draw_polyline(PackedVector2Array([Vector2(6.0, 7.5), Vector2(7.0, 8.5), Vector2(13.5, 1.5)]), col, 1.6, true)

## Paper-plane arrow for the round send button.
class SendIcon extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
	func _draw() -> void:
		var c := size / 2.0
		var pts := PackedVector2Array([c + Vector2(-8, -8), c + Vector2(10, 0), c + Vector2(-8, 8), c + Vector2(-5, 0)])
		draw_colored_polygon(pts, Color("#111b21"))

## Faint doodle wallpaper behind the messages.
class Wallpaper extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var col := Color(1, 1, 1, 0.035)
		var step := 34.0
		var y := 10.0
		var odd := false
		while y < size.y:
			var x := 10.0 + (step / 2.0 if odd else 0.0)
			while x < size.x:
				# tiny crown / diamond / dot, in turn
				var k := int(x / step + y / step) % 3
				if k == 0:
					draw_polyline(PackedVector2Array([Vector2(x - 5, y + 3), Vector2(x - 5, y - 2), Vector2(x - 2, y + 1), Vector2(x, y - 4), Vector2(x + 2, y + 1), Vector2(x + 5, y - 2), Vector2(x + 5, y + 3), Vector2(x - 5, y + 3)]), col, 1.0)
				elif k == 1:
					draw_polyline(PackedVector2Array([Vector2(x, y - 4), Vector2(x + 4, y), Vector2(x, y + 4), Vector2(x - 4, y), Vector2(x, y - 4)]), col, 1.0)
				else:
					draw_circle(Vector2(x, y), 1.6, col)
				x += step
			y += step * 0.8
			odd = not odd

func _wsb(bg: String, rad := 10, tail := "", pad_h := 9, pad_v := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(bg)
	s.set_corner_radius_all(rad)
	if tail == "left":
		s.corner_radius_top_left = 2
	elif tail == "right":
		s.corner_radius_top_right = 2
	s.content_margin_left = pad_h
	s.content_margin_right = pad_h
	s.content_margin_top = pad_v
	s.content_margin_bottom = pad_v
	s.anti_aliasing = true
	return s

func _bias() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0)) * 60

func _clock(t: float) -> String:
	var d := Time.get_datetime_dict_from_unix_time(int(t) + _bias())
	return "%02d:%02d" % [int(d["hour"]), int(d["minute"])]

func _day_no(t: float) -> int:
	return int(floorf((t + float(_bias())) / 86400.0))

func _day_label(t: float) -> String:
	var diff := _day_no(Time.get_unix_time_from_system()) - _day_no(t)
	if diff <= 0:
		return "TODAY"
	if diff == 1:
		return "YESTERDAY"
	var d := Time.get_datetime_dict_from_unix_time(int(t) + _bias())
	return "%d %s %d" % [int(d["day"]), MONTHS[int(d["month"]) - 1], int(d["year"])]

## Time shown in the chats list: clock today, "Yesterday", else a short date.
func _list_time(t: float) -> String:
	var diff := _day_no(Time.get_unix_time_from_system()) - _day_no(t)
	if diff <= 0:
		return _clock(t)
	if diff == 1:
		return "Yesterday"
	var d := Time.get_datetime_dict_from_unix_time(int(t) + _bias())
	return "%02d/%02d/%02d" % [int(d["day"]), int(d["month"]), int(d["year"]) % 100]

## Top bar of a chat screen: [back/close] [avatar] title + subtitle.
func _bar(left: Control, av: Control, title: String, sub: String, right: Control = null) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _wsb(WA_BAR, 10, "", 8, 6))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	if left != null:
		h.add_child(left)
	if av != null:
		h.add_child(av)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_theme_constant_override("separation", 0)
	tv.add_child(m.lbl(title, 17, WA_TEXT, m.F_HEAD_B, false))
	if sub != "":
		tv.add_child(m.lbl(sub, 12, WA_META, null, false))
	h.add_child(tv)
	if right != null:
		h.add_child(right)
	pc.add_child(h)
	return pc

func _icon_btn(text: String, cb: Callable, w := 40.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var e := StyleBoxEmpty.new()
	for k in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, e)
	var hv := _wsb("#ffffff14", 20, "", 4, 4)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", _wsb("#ffffff26", 20, "", 4, 4))
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_color_override("font_color", WA_TEXT)
	b.add_theme_color_override("font_hover_color", WA_TEXT)
	b.add_theme_color_override("font_pressed_color", WA_TEXT)
	b.pressed.connect(Callable(m, "_on_btn").bind(cb))
	return b

func v_chat(t := "") -> void:
	if t != "":
		tab = t
	m.panel = "chat"
	m.begin_win(false)
	var ic := TextureRect.new()
	ic.texture = m.tex("res://assets/icons/chat_title.png")
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(36, 40)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.add(_bar(null, ic, "Chats", _status_text(), _icon_btn("X", Callable(m, "close_win"))))
	if not Social.rules_ok():
		_rules()
		return
	var pu := Social.dm_unread()
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 0)
	tabs.add_child(_tab_btn("World", "global", 0))
	tabs.add_child(_tab_btn("Chats", "private", pu))
	tabs.add_child(_tab_btn("Blocked", "blocked", 0))
	m.add(tabs)
	if tab == "global":
		Social.active = "global"
		_chat_area("global")
	elif tab == "private":
		Social.active = "private"
		_conversations()
	else:
		Social.active = ""
		_blocked()

## A WhatsApp-like tab: text with a green underline when active, green badge for unread.
func _tab_btn(text: String, id: String, badge: int) -> Button:
	var on := tab == id
	var b := Button.new()
	b.text = text.to_upper() + ("  %d" % badge if badge > 0 else "")
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 42)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(WA_BAR)
	s.border_color = Color(WA_GREEN) if on else Color(WA_BAR)
	s.border_width_bottom = 3
	s.set_content_margin_all(4)
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, s)
	var c := Color(WA_GREEN) if on else WA_META
	b.add_theme_color_override("font_color", c)
	b.add_theme_color_override("font_hover_color", Color(WA_GREEN) if on else WA_TEXT)
	b.add_theme_color_override("font_pressed_color", c)
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(Callable(m, "_on_btn").bind(_set_tab.bind(id)))
	return b

func _status_text() -> String:
	if not Social.online_mode():
		return "Offline preview: players are simulated"
	if Social.status == "online":
		return "Connected · be kind"
	if Social.status == "connecting":
		return "Connecting..."
	return Social.last_err if Social.last_err != "" else "Chat is unavailable right now"

func _status_line() -> Control:
	return m.lbl(_status_text(), 13, WA_META)

func _rules() -> void:
	m.add(m.box("[b]Chat rules[/b]\n• Be respectful. No insults, hate or harassment.\n• No spam, ads, links or personal info (phone, email, address).\n• No cheating or selling accounts.\n• Bad words are hidden automatically. Tap a player to [color=#ff7a66]report[/color] or [color=#ff7a66]block[/color] them.\n• Breaking the rules can get you muted or banned."))
	var r: HFlowContainer = m.row()
	r.add_child(m.btn("I agree", _agree, "grn"))
	r.add_child(m.btn("Not now", Callable(m, "close_win"), "alt"))
	m.add(r)

func _agree() -> void:
	Social.accept_rules()
	v_chat()

func _set_tab(t: String) -> void:
	sel_msg = ""
	dm_with = ""
	v_chat(t)

## Dark chat pane with wallpaper, message list and the input bar.
func _chat_area(ch: String) -> void:
	var pane := PanelContainer.new()
	pane.add_theme_stylebox_override("panel", _wsb(WA_BG, 10, "", 6, 6))
	pane.add_child(Wallpaper.new())
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pane.add_child(v)
	list_scroll = ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(0, clampf(m.vh() * 0.52, 240.0, 560.0))
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(list_scroll)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 2)
	list_scroll.add_child(list_box)
	# input bar: rounded field + round green send button
	var ir := HBoxContainer.new()
	ir.add_theme_constant_override("separation", 6)
	var field := PanelContainer.new()
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.add_theme_stylebox_override("panel", _wsb(WA_FIELD, 22, "", 14, 2))
	input = LineEdit.new()
	input.max_length = Social.MAX_MSG
	input.placeholder_text = "Message"
	input.custom_minimum_size.y = 42
	var e := StyleBoxEmpty.new()
	for k in ["normal", "focus", "read_only"]:
		input.add_theme_stylebox_override(k, e)
	input.add_theme_color_override("font_color", WA_TEXT)
	input.add_theme_color_override("font_placeholder_color", WA_META)
	input.add_theme_color_override("caret_color", Color(WA_GREEN))
	input.add_theme_font_size_override("font_size", 15)
	input.text_submitted.connect(func(_t: String): _send(ch))
	field.add_child(input)
	ir.add_child(field)
	var sb := Button.new()
	sb.focus_mode = Control.FOCUS_NONE
	sb.custom_minimum_size = Vector2(46, 46)
	sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sb.add_theme_stylebox_override("normal", _wsb(WA_GREEN, 23, "", 0, 0))
	sb.add_theme_stylebox_override("hover", _wsb("#06cf9c", 23, "", 0, 0))
	sb.add_theme_stylebox_override("pressed", _wsb("#008f6f", 23, "", 0, 0))
	sb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	sb.tooltip_text = "Send"
	sb.add_child(SendIcon.new())
	sb.pressed.connect(Callable(m, "_on_btn").bind(_send.bind(ch)))
	ir.add_child(sb)
	v.add_child(ir)
	m.add(pane)
	_fill(ch)

func _fill(ch: String) -> void:
	if list_box == null or not is_instance_valid(list_box):
		return
	m.clear(list_box)
	var a := Social.messages(ch)
	if a.is_empty():
		list_box.add_child(_pill("No messages yet. Say hello!"))
	# in a private chat, my messages count as read once the other player answered
	var other_last := 0.0
	for msg in a:
		if String(msg["from"]) != Social.my_id():
			other_last = maxf(other_last, float(msg["t"]))
	var prev: Dictionary = {}
	for msg in a:
		var t := float(msg["t"])
		if prev.is_empty() or _day_no(t) != _day_no(float(prev["t"])):
			list_box.add_child(_pill(_day_label(t)))
			prev = {}
		var first := prev.is_empty() or String(prev["from"]) != String(msg["from"]) or t - float(prev["t"]) > 300.0
		if first and not prev.is_empty():
			var gap := Control.new()
			gap.custom_minimum_size.y = 6
			list_box.add_child(gap)
		list_box.add_child(_msg_row(msg, ch, first, ch.begins_with("dm:") and t <= other_last))
		prev = msg
	Social.mark_read(ch)
	_scroll_end.call_deferred()

## Centered date / notice pill.
func _pill(text: String) -> Control:
	var c := CenterContainer.new()
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _wsb("#182229", 8, "", 10, 4))
	pc.add_child(m.lbl(text, 12, WA_META, null, false))
	c.add_child(pc)
	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_top", 6)
	mg.add_theme_constant_override("margin_bottom", 6)
	mg.add_child(c)
	return mg

func _scroll_end() -> void:
	if list_scroll != null and is_instance_valid(list_scroll):
		await m.get_tree().process_frame
		if is_instance_valid(list_scroll):
			list_scroll.scroll_vertical = int(list_scroll.get_v_scroll_bar().max_value)

## One chat bubble. Mine: right, green. Others: left, grey, with their name in
## world chat. `first` = first of a run from the same player (tail, avatar, name).
func _msg_row(msg: Dictionary, ch: String, first := true, seen := false) -> Control:
	var mine := String(msg["from"]) == Social.my_id()
	var group := ch == "global"
	var pid := String(msg["from"])
	var win_w := minf(640.0, m.vw() - 24.0) - 32.0 - 12.0
	var max_w := floorf(win_w * 0.86) - (40.0 if group and not mine else 0.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	if mine:
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(sp)
	elif group:
		if first:
			h.add_child(_flat_btn(avatar(String(msg["icon"]), String(msg["frame"]), 34), _open_player.bind(pid)))
		else:
			var gap := Control.new()
			gap.custom_minimum_size.x = 34
			h.add_child(gap)
	var bub := PanelContainer.new()
	bub.add_theme_stylebox_override("panel", _wsb(WA_OUT if mine else WA_IN, 9, ("right" if mine else "left") if first else ""))
	bub.size_flags_horizontal = Control.SIZE_SHRINK_END if mine else Control.SIZE_SHRINK_BEGIN
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 1)
	bv.mouse_filter = Control.MOUSE_FILTER_STOP
	var body_txt := String(msg["body"])
	var tw: float = m.F_BODY.get_string_size(body_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 2.0
	if group and not mine and first:
		var nc := Color(String(Social.frame_def(String(msg["frame"]))["c"]))
		var name_l: Label = m.lbl("%s  ·  Lv%d" % [String(msg["name"]), int(msg["lvl"])], 13, nc.lightened(0.15), null, false)
		bv.add_child(name_l)
		tw = maxf(tw, m.F_BODY.get_string_size(name_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x - 50.0)
	var body: Label = m.lbl(body_txt, 15, WA_TEXT)
	# meta: time (+ ticks on mine)
	var meta := HBoxContainer.new()
	meta.add_theme_constant_override("separation", 3)
	meta.size_flags_vertical = Control.SIZE_SHRINK_END
	meta.size_flags_horizontal = Control.SIZE_SHRINK_END
	meta.add_child(m.lbl(_clock(float(msg["t"])), 11, WA_META_OUT if mine else WA_META, null, false))
	if mine:
		meta.add_child(Ticks.new(WA_BLUE if seen else WA_META_OUT))
	var meta_w := 40.0 + (19.0 if mine else 0.0)
	if tw + meta_w + 6.0 <= max_w:
		# short message: time sits on the same line, like WhatsApp
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		body.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.add_child(body)
		line.add_child(meta)
		bv.add_child(line)
	else:
		body.custom_minimum_size.x = minf(tw, max_w)
		bv.add_child(body)
		bv.add_child(meta)
	bub.add_child(bv)
	if not mine:
		bv.gui_input.connect(_msg_input.bind(String(msg["id"]), ch))
	h.add_child(bub)
	v.add_child(h)
	if sel_msg == String(msg["id"]) and not mine:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		if group:
			var gap2 := Control.new()
			gap2.custom_minimum_size.x = 40
			r.add_child(gap2)
		var fl: HFlowContainer = m.row()
		fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fl.add_child(_small("Profile", _open_player.bind(pid)))
		if group:
			fl.add_child(_small("Message", open_dm.bind(pid)))
		fl.add_child(_small("Report", _report_menu.bind(pid, msg)))
		fl.add_child(_small("Block", _block.bind(pid)))
		r.add_child(fl)
		v.add_child(r)
	return v

func _msg_input(ev: InputEvent, id: String, ch: String) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		Sfx.play("click")
		_toggle_msg(id, ch)

func _small(text: String, cb: Callable) -> Button:
	var b: Button = m.btn(text, cb, "alt")
	b.custom_minimum_size = Vector2(0, 34)
	b.add_theme_font_size_override("font_size", 12)
	return b

func _toggle_msg(id: String, ch: String) -> void:
	sel_msg = "" if sel_msg == id else id
	_fill(ch)

func _send(ch: String) -> void:
	if input == null or not is_instance_valid(input):
		return
	var err := Social.send(ch, input.text)
	if err != "":
		m.toast(err)
		return
	input.text = ""
	input.grab_focus()

func _on_changed(what: String) -> void:
	if m.panel == "chat" and tab == "global" and what == "global":
		_fill("global")
	elif m.panel == "chat" and tab == "private" and (what.begins_with("dm:") or what == "profile"):
		v_chat()
	elif m.panel == "dm" and what == Social.dm_channel(dm_with):
		_fill(what)
	elif m.panel == "player" and what == "profile":
		v_player(view_id)
	elif m.panel == "chat" and what == "status":
		v_chat()
	elif what == "error":
		m.toast(Social.last_err)
	elif what == "name_fix":
		m.toast("Please pick a new name in Hero > Edit profile: letters and numbers only, one player per name.", 6.0)
	if m.view == "hub" and m.panel == "" and what.begins_with("dm:"):
		m.render_side()

# ---------------------------------------------------------------- private chat
## WhatsApp-like chats list: avatar, name, time, last message, green unread badge.
func _conversations() -> void:
	var cs := Social.conversations()
	var pane := PanelContainer.new()
	pane.add_theme_stylebox_override("panel", _wsb(WA_BG, 10, "", 4, 4))
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 0)
	pane.add_child(lv)
	m.add(pane)
	if cs.is_empty():
		lv.add_child(_pill("No private chats yet"))
		var hint: Label = m.lbl("Tap a player in World chat and choose Message.", 13, WA_META)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lv.add_child(hint)
		return
	for i in cs.size():
		var c: Dictionary = cs[i]
		var p := Social.profile_of(String(c["id"]))
		var last: Dictionary = c["last"]
		var mine := String(last["from"]) == Social.my_id()
		var un := int(c["unread"])
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(avatar(String(last["icon"]) if not mine else String(p["icon"]),
			String(last["frame"]) if not mine else String(p["frame"]), 48))
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tv.add_theme_constant_override("separation", 2)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nm: Label = m.lbl(String(p["name"]), 16, WA_TEXT, null, false)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		top.add_child(nm)
		top.add_child(m.lbl(_list_time(float(last["t"])), 12, Color(WA_GREEN) if un > 0 else WA_META, null, false))
		tv.add_child(top)
		var bot := HBoxContainer.new()
		bot.add_theme_constant_override("separation", 4)
		bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if mine:
			var a := Social.messages(String(c["ch"]))
			var seen := false
			for x in a:
				if String(x["from"]) != Social.my_id() and float(x["t"]) >= float(last["t"]):
					seen = true
			bot.add_child(Ticks.new(WA_BLUE if seen else WA_META))
		var prev: Label = m.lbl(String(last["body"]), 13, WA_META, null, false)
		prev.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prev.clip_text = true
		prev.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bot.add_child(prev)
		if un > 0:
			var badge := PanelContainer.new()
			badge.add_theme_stylebox_override("panel", _wsb(WA_GREEN, 10, "", 6, 1))
			badge.custom_minimum_size = Vector2(20, 20)
			var bl: Label = m.lbl(str(un), 12, Color("#111b21"), m.F_HEAD_B, false)
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			badge.add_child(bl)
			bot.add_child(badge)
		tv.add_child(bot)
		h.add_child(tv)
		var mg := MarginContainer.new()
		mg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for side in ["left", "right"]:
			mg.add_theme_constant_override("margin_" + side, 8)
		mg.set_anchors_preset(Control.PRESET_FULL_RECT)
		mg.add_child(h)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		var e := StyleBoxEmpty.new()
		for k in ["normal", "focus"]:
			b.add_theme_stylebox_override(k, e)
		b.add_theme_stylebox_override("hover", _wsb("#ffffff0d", 8, "", 0, 0))
		b.add_theme_stylebox_override("pressed", _wsb("#ffffff1a", 8, "", 0, 0))
		b.custom_minimum_size = Vector2(0, 70)
		b.add_child(mg)
		b.pressed.connect(Callable(m, "_on_btn").bind(open_dm.bind(String(c["id"]))))
		lv.add_child(b)
		if i < cs.size() - 1:
			var line := ColorRect.new()
			line.color = Color("#222d34")
			line.custom_minimum_size = Vector2(0, 1)
			var lm := MarginContainer.new()
			lm.add_theme_constant_override("margin_left", 68)
			lm.add_child(line)
			lv.add_child(lm)

func open_dm(pid: String) -> void:
	if Social.is_blocked(pid):
		m.toast("You blocked this player.")
		return
	dm_with = pid
	sel_msg = ""
	if not Social.rules_ok():
		v_chat()
		return
	m.panel = "dm"
	m.begin_win(false)
	var p := Social.profile_of(pid)
	Social.fetch_profile(pid)
	var info := _flat_btn(avatar(String(p["icon"]), String(p["frame"]), 40), _open_player.bind(pid))
	m.add(_bar(_icon_btn("<", _set_tab.bind("private"), 34), info, String(p["name"]),
		"Lv%d · tap the picture for profile" % int(p.get("lvl", 1))))
	var ch := Social.dm_channel(pid)
	Social.active = ch
	_chat_area(ch)

func _blocked() -> void:
	var bl := Social.blocked_list()
	if bl.is_empty():
		m.add(m.lbl("You have not blocked anyone. Blocked players' messages are hidden from you.", 14, DIM))
		return
	for id in bl:
		var p := Social.profile_of(String(id))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.add_child(avatar(String(p["icon"]), String(p["frame"]), 40))
		var n: Label = m.lbl(String(p["name"]), 15, Color.WHITE, null, false)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		h.add_child(_small("Unblock", _unblock.bind(String(id))))
		m.add(h)

# ---------------------------------------------------------------- other player's profile
func _open_player(pid: String) -> void:
	if pid == Social.my_id():
		m.v_hero()
		return
	Social.fetch_profile(pid)
	v_player(pid)

func v_player(pid: String) -> void:
	view_id = pid
	m.panel = "player"
	m.begin_win(false)
	var p := Social.profile_of(pid)
	m.add(profile_card(p, false))
	var r: HFlowContainer = m.row()
	if Social.is_blocked(pid):
		r.add_child(m.btn("Unblock", _unblock.bind(pid), "grn"))
	else:
		r.add_child(m.btn("Message", open_dm.bind(pid), "grn"))
		r.add_child(m.btn("Block", _block.bind(pid), "alt"))
	r.add_child(m.btn("Report", _report_menu.bind(pid, {}), "alt"))
	r.add_child(m.btn("Back", _back, "alt"))
	m.add(r)

func _back() -> void:
	if dm_with != "":
		open_dm(dm_with)
	else:
		v_chat()

func _report_menu(pid: String, msg: Dictionary) -> void:
	view_id = pid
	m.panel = "player"
	m.begin_win(false)
	var p := Social.profile_of(pid)
	m.add(m.head("Report %s" % String(p["name"]), 18))
	if not msg.is_empty():
		m.add(m.box("[color=#8a8fa3]Message:[/color] %s" % String(msg["body"]).replace("[", "(")))
	m.add(m.lbl("Why are you reporting this player? Our team reviews every report.", 14, DIM))
	var r: HFlowContainer = m.row()
	for reason in Social.REPORT_REASONS:
		r.add_child(m.btn(reason, _do_report.bind(pid, msg, String(reason)), "red"))
	r.add_child(m.btn("Cancel", _back, "alt"))
	m.add(r)

func _do_report(pid: String, msg: Dictionary, reason: String) -> void:
	Social.report(pid, msg, reason)
	m.toast("Thanks. Report sent.")
	v_player(pid)

func _block(pid: String) -> void:
	Social.block(pid)
	sel_msg = ""
	m.toast("Player blocked. You won't see their messages.")
	if dm_with == pid:
		dm_with = ""
	v_chat()

func _unblock(pid: String) -> void:
	Social.unblock(pid)
	m.toast("Player unblocked.")
	if m.panel == "player":
		v_player(pid)
	else:
		v_chat()

func closed() -> void:
	Social.active = ""
	dm_with = ""
	sel_msg = ""
	draft = {}

# ---------------------------------------------------------------- Google Play Games
## Box in the Hero window: link Google Play and cloud save status.
func play_box() -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", m.sb("#141821", "#3ee0b4" if PlayGames.linked else "#3a3f4e", 2, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var tm := "  [color=#8a8fa3](test mode)[/color]" if PlayGames.test_mode() else ""
	if not PlayGames.linked:
		v.add_child(m.rt("[b]Google Play Games[/b]%s\nSign in to keep your hero in your Google account. It is saved automatically and comes back when you change phones." % tm, 14))
		var r: HFlowContainer = m.row()
		r.add_child(m.btn("Please wait..." if PlayGames.busy else "Sign in with Google Play", PlayGames.link, "grn", PlayGames.busy))
		v.add_child(r)
		return pc
	var ci: Dictionary = PlayGames.cloud_info
	var cloud := "No cloud save yet."
	if not ci.is_empty():
		cloud = "Cloud save: Level %d, stage %d · %s" % [int(ci["lvl"]), int(ci["best"]), Social.ago(float(ci.get("t", 0.0)))]
	v.add_child(m.rt("[b]Google Play Games[/b]%s\nSaved automatically to [color=#3ee0b4]%s[/color]\n[color=#8a8fa3]%s[/color]" % [tm, PlayGames.player_name.xml_escape(), cloud], 14))
	var r2: HFlowContainer = m.row()
	r2.add_child(_small("Save now", _cloud_save_now))
	if not ci.is_empty() and Data.S != null and PlayGames.ahead(ci, PlayGames.summary(Data.S)):
		r2.add_child(_small("Restore", v_cloud.bind(ci)))
	v.add_child(r2)
	return pc

func _cloud_save_now() -> void:
	PlayGames.upload()
	m.toast("Saved to the cloud." if PlayGames.cloud_info.has("t") else "Cloud save skipped.")

## Offer to load a cloud save that has more progress than this phone.
func v_cloud(info: Dictionary) -> void:
	if m.view == "battle" or info.is_empty():
		return
	m.panel = "cloud"
	m.begin_win(false)
	m.add(m.head("Cloud save found"))
	var cls := String(info["cls"])
	var cn: String = Data.CL[cls]["n"] if Data.CL.has(cls) else cls
	m.add(m.box("[b]%s[/b] · Level %d %s · Best stage %d\nSaved: %s" % [String(info["name"]).xml_escape(), int(info["lvl"]), cn, int(info["best"]),
		Social.ago(float(info.get("t", 0.0)))]))
	if Data.S != null:
		m.add(m.lbl("This replaces the hero on this phone (Level %d, best stage %d)." % [int(Data.S["lvl"]), int(Data.S["best"])], 14, BAD))
	var r: HFlowContainer = m.row()
	r.add_child(m.btn("Load cloud save", _restore_cloud, "grn"))
	r.add_child(m.btn("Keep this phone", Callable(m, "close_win"), "alt"))
	m.add(r)

func _restore_cloud() -> void:
	if not PlayGames.restore():
		m.toast("Cloud save not available.")
		return
	m.toast("Cloud save loaded.")
	m.to_village()
