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
	m.add(profile_card(prev, true))
	# name
	m.add(m.lbl("Name", 15, DIM))
	var ne := LineEdit.new()
	ne.text = String(draft["name"])
	ne.max_length = Social.MAX_NAME
	ne.placeholder_text = "Hero name"
	ne.text_changed.connect(func(t: String): draft["name"] = t)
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
	m.add(_picker(Social.ICONS, "icon"))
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
func v_chat(t := "") -> void:
	if t != "":
		tab = t
	m.panel = "chat"
	m.begin_win(false)
	var hr := HBoxContainer.new()
	var hd: Label = m.head("Chat")
	hd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hr.add_child(hd)
	hr.add_child(m.btn("Close", Callable(m, "close_win"), "alt"))
	m.add(hr)
	m.add(_status_line())
	if not Social.rules_ok():
		_rules()
		return
	var tabs: HFlowContainer = m.row()
	var pu := Social.dm_unread()
	tabs.add_child(m.btn("World", _set_tab.bind("global"), "red" if tab == "global" else "alt"))
	tabs.add_child(m.btn("Private" + (" (%d)" % pu if pu > 0 else ""), _set_tab.bind("private"), "red" if tab == "private" else "alt"))
	tabs.add_child(m.btn("Blocked (%d)" % Social.blocked_list().size(), _set_tab.bind("blocked"), "red" if tab == "blocked" else "alt"))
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

func _status_line() -> Control:
	var txt := ""
	var col := Color("#c9ffe9")
	if not Social.online_mode():
		txt = "Offline preview: other players are simulated until the chat server is connected."
		col = GOLD
	elif Social.status == "online":
		txt = "Connected. Be kind, players can report and block you."
	elif Social.status == "connecting":
		txt = "Connecting to chat..."
		col = DIM
	else:
		txt = Social.last_err if Social.last_err != "" else "Chat is unavailable right now."
		col = BAD
	return m.lbl(txt, 13, col)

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

func _chat_area(ch: String) -> void:
	list_scroll = ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2(0, clampf(m.vh() * 0.46, 220.0, 520.0))
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", m.sb("#10131b", "#2c3342", 2, 6))
	pc.add_child(list_scroll)
	list_box = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 6)
	list_scroll.add_child(list_box)
	m.add(pc)
	_fill(ch)
	var ir := HBoxContainer.new()
	ir.add_theme_constant_override("separation", 6)
	input = LineEdit.new()
	input.max_length = Social.MAX_MSG
	input.placeholder_text = "Message world chat..." if ch == "global" else "Private message..."
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input.custom_minimum_size.y = 46
	input.text_submitted.connect(func(_t: String): _send(ch))
	ir.add_child(input)
	ir.add_child(m.btn("Send", _send.bind(ch), "grn"))
	m.add(ir)

func _fill(ch: String) -> void:
	if list_box == null or not is_instance_valid(list_box):
		return
	m.clear(list_box)
	var a := Social.messages(ch)
	if a.is_empty():
		list_box.add_child(m.lbl("No messages yet. Say hello!", 14, DIM))
	for msg in a:
		list_box.add_child(_msg_row(msg, ch))
	Social.mark_read(ch)
	_scroll_end.call_deferred()

func _scroll_end() -> void:
	if list_scroll != null and is_instance_valid(list_scroll):
		await m.get_tree().process_frame
		if is_instance_valid(list_scroll):
			list_scroll.scroll_vertical = int(list_scroll.get_v_scroll_bar().max_value)

func _msg_row(msg: Dictionary, ch: String) -> Control:
	var mine := String(msg["from"]) == Social.my_id()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var av := avatar(String(msg["icon"]), String(msg["frame"]), 40)
	h.add_child(_flat_btn(av, _open_player.bind(String(msg["from"]))) if not mine else av)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	var nc := Color(String(Social.frame_def(String(msg["frame"]))["c"]))
	var top: RichTextLabel = m.rt("[color=%s]%s[/color] [color=#8a8fa3]Lv%d · %s[/color]" % [
		"#8fe08a" if mine else m.hexs(nc), String(msg["name"]).xml_escape(), int(msg["lvl"]), Social.ago(float(msg["t"]))], 13)
	tv.add_child(top)
	var body: Label = m.lbl(String(msg["body"]), 15, Color.WHITE)
	tv.add_child(body)
	tv.mouse_filter = Control.MOUSE_FILTER_STOP
	if not mine:
		tv.gui_input.connect(_msg_input.bind(String(msg["id"]), ch))
	h.add_child(tv)
	v.add_child(h)
	if sel_msg == String(msg["id"]) and not mine:
		var r: HFlowContainer = m.row()
		var pid := String(msg["from"])
		r.add_child(_small("Profile", _open_player.bind(pid)))
		if ch == "global":
			r.add_child(_small("Message", open_dm.bind(pid)))
		r.add_child(_small("Report", _report_menu.bind(pid, msg)))
		r.add_child(_small("Block", _block.bind(pid)))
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
	if m.view == "hub" and m.panel == "" and what.begins_with("dm:"):
		m.render_side()

# ---------------------------------------------------------------- private chat
func _conversations() -> void:
	var cs := Social.conversations()
	if cs.is_empty():
		m.add(m.lbl("No private chats yet. Tap a player in World chat and choose Message.", 14, DIM))
		return
	for c in cs:
		var p := Social.profile_of(String(c["id"]))
		var last: Dictionary = c["last"]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(avatar(String(last["icon"]) if String(last["from"]) != Social.my_id() else String(p["icon"]),
			String(last["frame"]) if String(last["from"]) != Social.my_id() else String(p["frame"]), 48))
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var un := int(c["unread"])
		tv.add_child(m.rt("[b]%s[/b]  [color=#8a8fa3]%s[/color]%s" % [String(p["name"]).xml_escape(), Social.ago(float(last["t"])),
			"  [color=#ff7a66](%d new)[/color]" % un if un > 0 else ""], 15))
		var prev := String(last["body"])
		if prev.length() > 48:
			prev = prev.substr(0, 46) + "…"
		tv.add_child(m.lbl(("You: " if String(last["from"]) == Social.my_id() else "") + prev, 13, DIM, null, false))
		h.add_child(tv)
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", m.sb("#141821", "#3a3f4e" if un == 0 else "#ff7a66", 2, 8))
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(h)
		var b := Button.new()
		var e := StyleBoxEmpty.new()
		for k in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(k, e)
		b.custom_minimum_size = Vector2(0, 70)
		pc.set_anchors_preset(Control.PRESET_FULL_RECT)
		b.add_child(pc)
		b.pressed.connect(Callable(m, "_on_btn").bind(open_dm.bind(String(c["id"]))))
		m.add(b)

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
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(m.btn("‹ Back", _set_tab.bind("private"), "alt"))
	h.add_child(_flat_btn(avatar(String(p["icon"]), String(p["frame"]), 46), _open_player.bind(pid)))
	var nm: Label = m.head(String(p["name"]), 18)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(nm)
	m.add(h)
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
