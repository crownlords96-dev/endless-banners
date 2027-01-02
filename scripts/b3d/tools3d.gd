extends Node
## 3D Tools: the 3D battle test and the 3D Studio, kept apart from the 2D game the way the
## Rig Editor is (Yahya, Dec 20). On the computer open tools/tools_3d.tscn in Godot and
## press F6; in the browser the "3D" button at the top of the game opens it.
## Dev: godot --path . res://tools/tools_3d.tscn -- --battle3d [hero=<id>] [foe=<id>] [maskday=N] [shot]
##      godot --path . res://tools/tools_3d.tscn -- --studio3d dir=<folder> [shot]   |   -- --menu-shot

var b3d: Node = null
var studio3d: Node = null
var menu: Control
var w_hero: OptionButton
var w_foe: OptionButton
var list: Array = []

func _ready() -> void:
	_build()
	var args := OS.get_cmdline_user_args()
	var opt := {}
	for a in args:
		if "=" in a:
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if opt.has("maskday"):   # season two of the Battle Pass is on this day
		BattlePass.test_season = int(opt.get("season", "2")) - 1
		BattlePass.test_day = int(opt["maskday"])
	if "--trojan" in args:   # the Trojan Horse trial: size=5 rank=King auto rules watch shots=DIR
		for a in args:
			opt[a.get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "1"
		var tr := open_trojan(opt.get("hero", "saladin"), 5, opt)
		var dev: Node = load("res://scripts/b3d/trojan_dev.gd").new()
		dev.t = tr
		dev.opt = opt
		add_child(dev)
		return
	if "--battle3d" in args:
		team_dev = int(opt.get("team", "1"))
		Wfx3D.dev = opt.get("wfx", "")   # wfx=aurora tries a weapon effect
		WeaponLook3D.dev = opt.get("look", "")   # look=north, look=kingsgold or a store finish
		var bt := open_battle3d(opt.get("hero", "saladin"), opt.get("foe", "attila"), "bosstest" in args)
		if "nohud" in args:   # films and pictures without the buttons and bars
			bt.hud.modulate.a = 0.0
		if opt.has("ult"):
			bt.ult_as[opt.get("hero", "saladin")] = opt["ult"]
		if opt.has("foeult"):
			bt.ult_as[opt.get("foe", "attila")] = opt["foeult"]
		if opt.has("dash"):
			bt.dash_lvl = int(opt["dash"])
		if "bosstest" in args:
			bt.demo_boss.call_deferred()
		elif "arenaview" in args:
			bt.demo_arena.call_deferred()
		elif "seattest" in args:
			bt.demo_seat.call_deferred()
		elif "headtest" in args:
			bt.demo_head.call_deferred()
		elif "keepertest" in args:
			bt.demo_keeper.call_deferred()
		elif "horsetest" in args:
			bt.demo_horse.call_deferred()
		elif "ghosttest" in args:
			bt.demo_ghosts.call_deferred()
		elif "teamult" in args:
			bt.demo_team_ult.call_deferred()
		elif "teamtest" in args:
			bt.demo_team.call_deferred()
		elif "hittest" in args:
			bt.demo_hits.call_deferred("shot" in args)
		elif "ulttest" in args:
			bt.demo_ult.call_deferred("shot" in args, opt.get("view", ""))
		elif "newtest" in args:
			bt.demo_new.call_deferred("shot" in args)
		elif "fxshow" in args:
			bt.demo_fx_show.call_deferred("shot" in args)
		elif "fxtest" in args:
			bt.demo_fx.call_deferred("shot" in args, opt.get("view", ""))
		elif "runtest" in args:
			bt.demo_run.call_deferred("shot" in args)
		elif "polishtest" in args:
			bt.demo_polish.call_deferred()
		elif "locktest" in args:
			bt.demo_lock.call_deferred("shot" in args)
		elif "movefxtest" in args:
			bt.demo_movefx.call_deferred()
		elif "fxset" in args:
			bt.demo_fxset.call_deferred()
		elif "disc" in args:
			if "skill" in args:
				bt.demo_disc_skill.call_deferred("save" in args)
			else:
				bt.demo_disc.call_deferred()
		elif "hook" in args:
			bt.demo_hook.call_deferred()
		elif "steps" in args:
			bt.demo_steps.call_deferred("grip" in args)
		elif "starhit" in args:
			bt.demo_starhit.call_deferred()
		elif "startest" in args:
			bt.demo_star.call_deferred()
		elif "dashtest" in args:
			bt.demo_dash.call_deferred(opt.get("view", "both"))
		elif "dashbtn" in args:
			bt.demo_dashbtn.call_deferred()
		elif "flipsafe" in args:
			bt.demo_flipsafe.call_deferred()
		elif "aimoves" in args:
			bt.demo_aimoves.call_deferred()
		elif "duelshow" in args:
			bt.demo_duelshow.call_deferred(int(opt.get("seed", "7")), opt.get("film", ""))
		elif "bowflip" in args:
			bt.demo_bowflip.call_deferred()
		elif "dirtest" in args:
			bt.demo_dirs.call_deferred(opt.get("view", "side"))
		elif "fliphit" in args:
			bt.demo_fliphit.call_deferred()
		elif "slamtest" in args:
			bt.demo_slam.call_deferred(opt.get("view", "side"))
		elif "fliptest" in args:
			bt.demo_flip.call_deferred(opt.get("view", "both"))
		elif "combotest" in args:
			bt.demo_combo.call_deferred(opt.get("view", "both"))
		elif "pastest" in args:
			bt.demo_pas.call_deferred()
		elif "falltest" in args:
			bt.demo_fall.call_deferred("quick" in args, "again" in args)
		elif "breathshow" in args:
			bt.demo_breath.call_deferred()
		elif "risetest" in args:
			bt.demo_rise.call_deferred()
		elif "crowdtest" in args:
			bt.demo_crowd.call_deferred()
		elif "saytest" in args:
			bt.demo_say.call_deferred()
		elif "rangetest" in args:
			bt.demo_range.call_deferred("shot" in args)
		elif "kiku" in args:
			bt.demo_kiku.call_deferred()
		elif "spearshow" in args:
			bt.demo_spear.call_deferred()
		elif "bowshow" in args:
			bt.demo_bow_show.call_deferred()
		elif "front" in args:
			bt.demo_front.call_deferred("shot" in args)
		elif "telltest" in args:
			bt.demo_tell.call_deferred()
		elif "smashtest" in args:
			bt.demo_smash.call_deferred()
		elif "wintest" in args:
			bt.demo_win.call_deferred()
		elif "introtest" in args:
			pass      # the walk in plays by itself; the demo fight would take the commander over
		else:
			bt.demo_shots.call_deferred("shot" in args)
	elif "--studio3d" in args:
		open_studio3d().demo.call_deferred(opt.get("dir", ""), "shot" in args)
	elif "--menu-shot" in args:
		await get_tree().create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		DirAccess.make_dir_recursive_absolute("user://shots")
		get_viewport().get_texture().get_image().save_png("user://shots/tools3d_menu.png")
		get_tree().quit()

func _build() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	menu = ColorRect.new()
	menu.color = Color("#20140c")
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(menu)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(mid)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.custom_minimum_size = Vector2(300, 0)
	mid.add_child(col)
	var font: Font = load("res://assets/fonts/cinzel_bold.tres")
	var t := Label.new()
	t.text = "3D TOOLS"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_override("font", font)
	t.add_theme_font_size_override("font_size", 26)
	t.modulate = Color("#ffd76a")
	col.add_child(t)
	w_hero = _pick(col, "You play")
	w_foe = _pick(col, "Opponent")
	_fill()
	col.add_child(_button("START 3D TEST", func(): open_battle3d(_id(w_hero), _id(w_foe))))
	col.add_child(_button("TROJAN HORSE 5 v 5", func(): open_trojan(_id(w_hero), 5)))
	col.add_child(_button("TROJAN HORSE 11 v 11", func(): open_trojan(_id(w_hero), 11)))
	col.add_child(_button("CHARACTER STUDIO", func(): open_studio3d()))
	if EditIO.web():
		col.add_child(_button("SEND TO CLAUDE", func(): WebTools.open_send()))
		if alone():
			# the stand-alone 3D Tools page (tools/make_studio3d.sh): the game is one folder up
			col.add_child(_button("< Open the game", func(): JavaScriptBridge.eval("location.href = '../'", true)))
		else:
			col.add_child(_button("< Back to game", func(): WebTools.back_to_game()))

## True in the small stand-alone build that holds only the 3D Tools.
static func alone() -> bool:
	return String(ProjectSettings.get_setting("application/run/main_scene", "")).ends_with("tools_3d.tscn")

func _pick(col: Control, label: String) -> OptionButton:
	var row := HBoxContainer.new()
	col.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(110, 0)
	row.add_child(l)
	var ob := OptionButton.new()
	ob.focus_mode = Control.FOCUS_NONE
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(ob)
	return ob

func _button(t: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	return b

## the characters of the lists: the built-in ones and everything made in the Studio
func _fill() -> void:
	var keep := [_id(w_hero) if list.size() > 0 else "saladin", _id(w_foe) if list.size() > 0 else "attila"]
	list = Char3D.ids()
	for pair in [[w_hero, keep[0]], [w_foe, keep[1]]]:
		var ob: OptionButton = pair[0]
		ob.clear()
		for id in list:
			ob.add_item(String(Char3D.def(id).get("name", id)))
		ob.select(maxi(0, list.find(pair[1])))

func _id(ob: OptionButton) -> String:
	return String(list[ob.selected]) if ob.selected >= 0 and ob.selected < list.size() else "attila"

func _show() -> void:
	var open := (b3d != null and is_instance_valid(b3d)) or (studio3d != null and is_instance_valid(studio3d))
	menu.visible = not open
	if not open:
		_fill()

var team_dev := 1   # dev: fighters a side (-- --battle3d team=2 teamtest)

func open_battle3d(id := "saladin", foe := "attila", boss := false) -> Node:
	if b3d != null and is_instance_valid(b3d):
		return b3d
	b3d = load("res://scripts/b3d/battle3d.gd").new()
	b3d.char_id = id
	b3d.foe_id = foe
	b3d.intro_on = "introtest" in OS.get_cmdline_user_args()   # dev films start in the fight; "introtest" shows the walk in
	for a in OS.get_cmdline_user_args():   # dev: arena=oasis / arena=oasis_dark
		if a.begins_with("arena="):
			b3d.arena_id = a.get_slice("=", 1)
		elif a.begins_with("ghosts="):   # dev: a ghost stage; "ghostboss" makes the last one the boss
			b3d.ghosts = int(a.get_slice("=", 1))
		elif a == "ghostboss":
			b3d.ghost_boss = "Keeper of the Well"
			b3d.free_on_win = true
		elif a.begins_with("mood="):
			Oasis3D.mood = int(a.get_slice("=", 1))
	b3d.team_n = team_dev
	for a in OS.get_cmdline_user_args():      # dev: mate=ID foe2=ID, the two others of a 2 against 2
		if a.begins_with("mate="):
			b3d.team_ids = [a.get_slice("=", 1)]
		elif a.begins_with("foe2="):
			b3d.rival_ids = [foe, a.get_slice("=", 1)]
	if boss:
		# dev: a World Boss fight against a shared bar of 15000 that is already down to 9000
		b3d.boss = true
		b3d.boss_max = 15000.0
		b3d.boss_hp0 = 9000.0
		b3d.boss_k = 4.0
		b3d.foe_label = "JARL OF THE NORTH"
	add_child(b3d)
	b3d.closed.connect(func():
		b3d = null
		if studio3d != null and is_instance_valid(studio3d):
			studio3d.visible = true
		_show())
	_show()
	return b3d

## The Trojan Horse mode's trial against the computer.
func open_trojan(id := "saladin", size := 5, opt := {}) -> Node:
	if b3d != null and is_instance_valid(b3d):
		return b3d
	var t: Trojan3D = load("res://scripts/b3d/trojan3d.gd").new()
	t.hero_id = id
	t.size = clampi(int(opt.get("size", size)), 1, 11)
	t.rank = String(opt.get("rank", "King")).replace("_", " ")
	t.auto = opt.has("auto")
	t.fate = int(opt.get("seed", "0"))
	b3d = t
	add_child(t)
	t.closed.connect(func():
		b3d = null
		_show())
	_show()
	return t

func open_studio3d() -> Node:
	if studio3d != null and is_instance_valid(studio3d):
		return studio3d
	studio3d = load("res://scripts/b3d/studio3d.gd").new()
	add_child(studio3d)
	studio3d.test_requested.connect(func(id):
		studio3d.visible = false
		open_battle3d(id, "attila" if id != "attila" else "saladin"))
	studio3d.closed.connect(func():
		studio3d = null
		_show())
	_show()
	return studio3d
