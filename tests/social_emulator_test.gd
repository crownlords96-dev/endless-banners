extends SceneTree
## Online chat test against the Firebase emulator (not run by CI).
## CROWN96_EMULATOR=127.0.0.1 godot --headless --path . -s tests/social_emulator_test.gd -- <other_uid> <uid_out_file>

func _initialize() -> void:
	_run.call_deferred()

func _fail(msg: String) -> void:
	print("EMU FAIL: " + msg)
	quit(1)

func _wait(cond: Callable, secs: float) -> bool:
	var t := 0.0
	while t < secs:
		if cond.call():
			return true
		await create_timer(0.25).timeout
		t += 0.25
	return false

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var other := String(args[0])
	var out_file := String(args[1])
	var Social = root.get_node("Social")
	var Data = root.get_node("Data")
	Social.reset()
	Social._auth()
	Data.new_hero("Alpha", "knight")
	if not await _wait(func(): return Social.status == "online", 15.0):
		return _fail("no sign-in (%s)" % Social.last_err)
	var f := FileAccess.open(out_file, FileAccess.WRITE)
	f.store_string(Social.my_id())
	f.close()
	if Social.save_profile("Alpha", "Testing bio", "knight", "wood") != "":
		return _fail("profile save")
	Social.accept_rules()
	Social.active = "global"
	Social._next_poll = 0.0
	if not await _wait(func():
		for m in Social.messages("global"):
			if m["body"] == "hello from B":
				return true
		return false, 20.0):
		return _fail("did not receive B's world message")
	print("EMU ok: received world message")
	var err: String = Social.send("global", "hello from A, you idiot www.x.com")
	if err != "":
		return _fail("send global: " + err)
	await create_timer(2.0).timeout
	var ch: String = Social.dm_channel(other)
	err = Social.send(ch, "hi B, private")
	if err != "":
		return _fail("send dm: " + err)
	Social.active = ch
	Social._next_poll = 0.0
	if not await _wait(func():
		for m in Social.messages(ch):
			if m["body"] == "hi A, reply from B":
				return true
		return false, 40.0):
		return _fail("no DM reply from B")
	print("EMU ok: private reply received, unread=%d convs=%d" % [Social.dm_unread(), Social.conversations().size()])
	Social.fetch_profile(other)
	await create_timer(2.0).timeout
	if String(Social.profile_of(other)["bio"]) != "I am B":
		return _fail("profile fetch: %s" % str(Social.profile_of(other)))
	print("EMU ok: profile fetched")
	Social.report(other, Social.messages(ch)[-1], "Spam")
	await create_timer(1.5).timeout
	print("EMU PASS")
	quit(0)
