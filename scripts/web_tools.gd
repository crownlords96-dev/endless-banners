## The web build's tools (Yahya's iPad, Dec 18 2026): a small "Editor" tab over the
## game opens the Rig Editor, and inside the editor a bar to go back to the game
## and to send the changed files (EditIO) to GitHub as a pull request for Claude
## to check. Does nothing outside the web build.
extends CanvasLayer

const REPO := "crownlords96-dev/endless-banners"
const EDITOR := "res://tools/rig_editor.tscn"
const TOOLS_3D := "res://tools/tools_3d.tscn"   # 3D battle test + 3D Studio, apart from the 2D game
const TOKEN := "user://gh_token.txt"
const API := "https://api.github.com/repos/" + REPO

var bar: HBoxContainer
var open_btn: Button
var open_3d_btn: Button
var send_btn: Button
var panel: PanelContainer
var status: Label
var info: Dictionary = {}
var http: HTTPRequest
var busy := false
var _scene := ""


func _ready() -> void:
	if not EditIO.web():
		set_process(false)
		return
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	if FileAccess.file_exists("res://build_info.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://build_info.json"))
		if d is Dictionary:
			info = d
	http = HTTPRequest.new()
	add_child(http)
	_build()
	_cleanup.call_deferred()
	if String(JavaScriptBridge.eval("location.hash", true)) == "#editor":
		open_editor.call_deferred()
	elif String(JavaScriptBridge.eval("location.hash", true)) == "#3d":
		open_3d.call_deferred()


func _build() -> void:
	open_btn = _button("Editor", open_editor)
	open_btn.modulate.a = 0.75
	add_child(open_btn)
	open_3d_btn = _button("3D", open_3d)
	open_3d_btn.modulate.a = 0.75
	add_child(open_3d_btn)
	bar = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	add_child(bar)
	bar.add_child(_button("< Back to game", back_to_game))
	send_btn = _button("Send to Claude", open_send)
	bar.add_child(send_btn)
	bar.visible = false


func _button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(cb)
	return b


func in_editor() -> bool:
	var cs := get_tree().current_scene
	return cs != null and cs.scene_file_path == EDITOR


func _process(_dt: float) -> void:
	var cs := get_tree().current_scene
	var now := cs.scene_file_path if cs != null else ""
	if now != _scene:
		_scene = now
		var ed := in_editor()
		open_btn.visible = not ed and now != TOOLS_3D
		open_3d_btn.visible = open_btn.visible
		# the editor has its own Back to game / Send to Claude buttons in its side
		# panels; a bar over the middle would cover the pages' own top rows
		bar.visible = false
		if ed:
			# the browser canvas has the screen's real pixels: draw the editor at the
			# screen's scale so it is not tiny on the iPad
			get_tree().root.content_scale_factor = maxf(1.0, DisplayServer.screen_get_scale())
	var vs := get_viewport().get_visible_rect().size
	var both := open_btn.size.x + 8.0 + open_3d_btn.size.x
	open_btn.position = Vector2(vs.x * 0.5 - both * 0.5, 2)
	open_3d_btn.position = Vector2(open_btn.position.x + open_btn.size.x + 8.0, 2)
	bar.position = Vector2(vs.x * 0.5 - bar.size.x * 0.5, 4)
	var n := EditIO.unsent().size()
	send_btn.text = "Send to Claude" + (" (%d)" % n if n > 0 else "")


func open_3d() -> void:
	JavaScriptBridge.eval("history.replaceState(null, '', '#3d')", true)
	get_tree().change_scene_to_file(TOOLS_3D)


func open_editor() -> void:
	if in_editor():
		return
	JavaScriptBridge.eval("history.replaceState(null, '', '#editor')", true)
	get_tree().change_scene_to_file(EDITOR)


## the game is rebuilt from scratch, so it reads every change saved in the editor
func back_to_game() -> void:
	var ed := get_tree().current_scene
	if ed != null and ed.get("dirty") == true and ed.has_method("_save"):
		ed.call("_save")
	# give the browser a moment to store the saved files before the page reloads
	await get_tree().create_timer(1.2).timeout
	JavaScriptBridge.eval("history.replaceState(null, '', location.pathname); location.reload()", true)


# ---------------------------------------------------------------- send panel

func open_send() -> void:
	var ed := get_tree().current_scene
	if ed != null and ed.get("dirty") == true and ed.has_method("_save"):
		ed.call("_save")
	if panel != null:
		panel.queue_free()
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.13, 0.16, 0.97)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(520, 0)
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var files := EditIO.unsent()
	var head := Label.new()
	head.text = "Send your changes to Claude"
	head.add_theme_font_size_override("font_size", 22)
	box.add_child(head)
	var lst := Label.new()
	lst.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lst.custom_minimum_size.x = 500
	if files.is_empty():
		lst.text = "Nothing new to send. Press Save in a page first."
	else:
		lst.text = "Changed and not sent yet:\n• " + "\n• ".join(files)
	box.add_child(lst)
	var sent := []
	for r in EditIO.list():
		if bool(EditIO.list()[r].get("sent", false)):
			sent.append("%s (#%d)" % [r, int(EditIO.list()[r].get("pr", 0))])
	if not sent.is_empty():
		var sl := Label.new()
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.custom_minimum_size.x = 500
		sl.modulate = Color(0.75, 0.85, 1.0)
		sl.text = "Sent, waiting for Claude:\n• " + "\n• ".join(sent)
		box.add_child(sl)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.x = 500
	status.modulate = Color(1, 0.9, 0.6)
	box.add_child(status)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var go := _button("Send now", _send)
	go.disabled = files.is_empty()
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(go)
	row.add_child(_button("Close", _close))
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	box.add_child(row2)
	row2.add_child(_button("GitHub key...", _ask_token))
	var undo := _button("Undo unsent changes", _undo)
	undo.disabled = files.is_empty()
	row2.add_child(undo)
	if not FileAccess.file_exists(TOKEN):
		status.text = "First time: press \"GitHub key...\" and paste your key."
	panel.reset_size()
	var vs := get_viewport().get_visible_rect().size
	panel.position = (vs - panel.size) * 0.5


func _close() -> void:
	if panel != null:
		panel.queue_free()
		panel = null


func _ask_token() -> void:
	var t = JavaScriptBridge.eval("prompt('Paste your GitHub key (it stays on this iPad only):', '') || ''", true)
	t = String(t).strip_edges()
	if t == "":
		return
	var f := FileAccess.open(TOKEN, FileAccess.WRITE)
	f.store_string(t)
	f.close()
	if status != null:
		status.text = "Key saved."


func _undo() -> void:
	var ok = JavaScriptBridge.eval("confirm('Throw away the changes you have not sent yet?')", true)
	if not bool(ok):
		return
	EditIO.forget(EditIO.unsent())
	back_to_game()


func _token() -> String:
	return FileAccess.get_file_as_string(TOKEN).strip_edges() if FileAccess.file_exists(TOKEN) else ""


## one GitHub API call; returns {"code": int, "body": Variant}
func _api(method: int, path: String, body = null, auth := true) -> Dictionary:
	var h := PackedStringArray(["Accept: application/vnd.github+json", "Content-Type: application/json"])
	if auth and _token() != "":
		h.append("Authorization: Bearer " + _token())
	var url := path if path.begins_with("https://") else API + path
	var err := http.request(url, h, method, "" if body == null else JSON.stringify(body))
	if err != OK:
		return {"code": 0, "body": null}
	var res: Array = await http.request_completed
	var txt := (res[3] as PackedByteArray).get_string_from_utf8()
	return {"code": int(res[1]), "body": JSON.parse_string(txt) if txt != "" else null}


func _say(t: String) -> void:
	if status != null and is_instance_valid(status):
		status.text = t


func _send() -> void:
	if busy:
		return
	if _token() == "":
		_say("Press \"GitHub key...\" and paste your key first.")
		return
	var files := EditIO.unsent()
	if files.is_empty():
		return
	var note = JavaScriptBridge.eval("prompt('A note for Claude (what did you change?)', '') || ''", true)
	busy = true
	_say("Sending ...")
	var r := await _send_work(files, String(note))
	busy = false
	_say(r)


func _send_work(files: Array, note: String) -> String:
	# start from the version this web build was made from, so the pull request
	# shows only Yahya's changes even if main has moved on since
	var base := String(info.get("sha", ""))
	if base == "":
		var ref := await _api(HTTPClient.METHOD_GET, "/git/ref/heads/main")
		if ref["code"] != 200:
			return "Could not reach GitHub (%d). Check the key." % ref["code"]
		base = String(ref["body"]["object"]["sha"])
	var com := await _api(HTTPClient.METHOD_GET, "/git/commits/" + base)
	if com["code"] != 200:
		return "Could not reach GitHub (%d). Check the key." % com["code"]
	var tree := []
	for r in files:
		_say("Sending %s ..." % r)
		var blob := await _api(HTTPClient.METHOD_POST, "/git/blobs",
			{"content": Marshalls.raw_to_base64(EditIO.read_bytes(r)), "encoding": "base64"})
		if blob["code"] != 201:
			return "Could not send %s (%d)." % [r, blob["code"]]
		tree.append({"path": r, "mode": "100644", "type": "blob", "sha": String(blob["body"]["sha"])})
	var tr := await _api(HTTPClient.METHOD_POST, "/git/trees", {"base_tree": String(com["body"]["tree"]["sha"]), "tree": tree})
	if tr["code"] != 201:
		return "Could not send (tree %d)." % tr["code"]
	var msg := "iPad editor: " + (note if note != "" else "changes from the Rig Editor")
	var nc := await _api(HTTPClient.METHOD_POST, "/git/commits", {"message": msg, "tree": String(tr["body"]["sha"]), "parents": [base]})
	if nc["code"] != 201:
		return "Could not send (commit %d)." % nc["code"]
	var br := "ipad/edits-%d" % int(Time.get_unix_time_from_system())
	var rf := await _api(HTTPClient.METHOD_POST, "/git/refs", {"ref": "refs/heads/" + br, "sha": String(nc["body"]["sha"])})
	if rf["code"] != 201:
		return "Could not send (branch %d)." % rf["code"]
	var body := "Sent from the Rig Editor on the iPad (web build).\n\n"
	if note != "":
		body += "Yahya's note: " + note + "\n\n"
	body += "Files:\n- " + "\n- ".join(files) + ""
	var pr := await _api(HTTPClient.METHOD_POST, "/pulls", {"title": msg.left(80), "head": br, "base": "main", "body": body})
	if pr["code"] != 201:
		return "Sent the branch %s, but could not open the pull request (%d). Tell Claude." % [br, pr["code"]]
	var num := int(pr["body"]["number"])
	EditIO.mark_sent(files, num)
	return "Sent as pull request #%d. Tell Claude in the chat, and keep editing meanwhile." % num


## browser copies Claude has already merged (and this build includes) are dropped,
## so the game goes back to reading its own files
func _cleanup() -> void:
	var built := int(info.get("time", 0))
	if built == 0 or busy:
		return
	busy = true
	var prs := {}
	for r in EditIO.list():
		var e: Dictionary = EditIO.list()[r]
		if bool(e.get("sent", false)) and int(e.get("pr", 0)) > 0:
			prs[int(e["pr"])] = true
	for n in prs:
		var p := await _api(HTTPClient.METHOD_GET, "/pulls/%d" % n, null, _token() != "")
		if p["code"] != 200 or p["body"] == null or String(p["body"].get("state", "")) != "closed":
			continue
		var closed := Time.get_unix_time_from_datetime_string(String(p["body"]["closed_at"]))
		if closed > built:
			continue
		var drop := []
		for r in EditIO.list():
			var e: Dictionary = EditIO.list()[r]
			if bool(e.get("sent", false)) and int(e.get("pr", 0)) == n:
				drop.append(r)
		EditIO.forget(drop)
	busy = false
