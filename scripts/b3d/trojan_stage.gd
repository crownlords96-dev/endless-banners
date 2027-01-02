class_name TrojanStage
extends Node
## The end page's three: best driver, best guard, best shooter of the whole match, standing as
## themselves on a step each (Yahya, Jan 2 2027).

## Where the three stand on the painted steps, in a picture of 960 x 540.
const FEET := [Vector2(480, 411), Vector2(298, 430), Vector2(662, 430)]
const FAR := 16.94            # metres from the lens: 75 dots of that picture to a metre

var best: Array[Dictionary] = []     # {"title", "u", "says"}: driver, guard, shooter
var vp: SubViewport

func setup(host: Trojan3D, into: Node) -> void:
	best = pick(host.units)
	into.add_child(self)
	vp = SubViewport.new()
	vp.size = Vector2i(960, 540) if into.get_viewport().get_visible_rect().size.y < 800 else Vector2i(1440, 810)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	add_child(vp)
	var w := Node3D.new()
	vp.add_child(w)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var won: bool = host.over == "VICTORY"
	env.ambient_light_color = Color("#c8b0b4") if won else Color("#7f93c4")
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	w.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -32, 0)
	sun.light_color = Color("#ffd9a0") if won else Color("#9fb6e8")
	sun.light_energy = 1.3 if won else 0.85
	w.add_child(sun)
	var rim := DirectionalLight3D.new()          # the light behind the horse, or the torches
	rim.rotation_degrees = Vector3(-18, 168, 0)
	rim.light_color = Color("#ffc060") if won else Color("#ff8a4a")
	rim.light_energy = 1.1 if won else 0.6
	w.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 24
	cam.position = Vector3(0, 0, FAR)
	w.add_child(cam)
	for i in 3:
		var at := Vector3((FEET[i].x - 480.0) / 75.0, (270.0 - FEET[i].y) / 75.0, 0.0)
		var u: Dictionary = best[i]["u"]
		if u.is_empty():
			continue
		var f := Fighter3D.new((u["f"] as Fighter3D).id, w, at, [0.0, 0.32, -0.32][i])
		if won:
			f.win()
		else:
			f.play("idle")
		figures.append(f)

var figures: Array[Fighter3D] = []

func _process(dt: float) -> void:
	for f in figures:
		f.tick(dt)

func picture() -> Texture2D:
	return vp.get_texture()

static func pick(units: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: Array in [["BEST DRIVER", "drive", "brought it %d m home"], ["BEST GUARD", "beside", "%s beside the horse"], ["BEST SHOOTER", "shot", "%d damage from afar"]]:
		var top := {}
		for u: Dictionary in units:
			if float(u[k[1]]) >= 1.0 and (top.is_empty() or float(u[k[1]]) > float(top[k[1]])):
				top = u
		var says := ""
		if not top.is_empty():
			var v := roundi(top[k[1]])
			says = String(k[2]) % ("%d:%02d" % [v / 60, v % 60] if k[1] == "beside" else v)
		out.append({"title": k[0], "u": top, "says": says})
	return out
