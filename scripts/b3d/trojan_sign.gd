class_name TrojanSign
extends Node3D
## Signals to the team (Yahya, Jan 2 2027): quick ones from the button, and signs put on a place of
## the large map, which offers what suits that place. Only his own team sees them. The computer's
## team-mates answer for a while: an Envoy's are orders, more of them come and they last longer.

const SAY := {
	"ride": "RIDE THE HORSE", "guard": "GUARD THE HORSE", "driver": "ATTACK THE DRIVER", "help": "HELP ME", "spears": "TAKE SPEARS", "home": "DEFEND THE CASTLE",
	"tower": "SHOOTERS HERE", "circle": "TAKE THE CIRCLE", "rack": "SPEARS HERE", "road": "BRING THE HORSE THIS WAY", "line": "HOLD THIS LINE", "gather": "GATHER HERE", "watch": "ENEMIES HERE"}
const QUICK := ["ride", "guard", "driver", "help", "spears", "home"]
const TINT := {"driver": Color("#ff5a3c"), "watch": Color("#ff5a3c"), "circle": Color("#39f0c0"), "guard": Color("#58aaff"), "home": Color("#58aaff"), "line": Color("#58aaff")}
const GOLD := Color("#ffd050")
const LAST := 20.0
const LAST_ENVOY := 30.0
const REST := 1.2                # between two signals of the same player
const COME := 3                  # how many answer
const COME_ENVOY := 5

var host: Trojan3D
var marks: Array[Dictionary] = []    # {"kind", "at", "u", "t", "all", "who", "node"}
var roads := ["", ""]            # the way asked for, kept until the next driver has taken it
var rest := {}
var t := 0.0
static var _arrow: ArrayMesh

func setup(h: Trojan3D) -> void:
	host = h
	h.world.add_child(self)

static func tint(kind: String) -> Color:
	return TINT.get(kind, GOLD)

## What fits this place of the map, the best first: [[kind, place], ...]
func offers(p: Vector2, team: int) -> Array:
	var out := []
	if p.distance_to(host.horse.flat()) < 9.0:
		if host.rider.is_empty():
			out.append(["ride", host.horse.flat()])
			out.append(["guard", host.horse.flat()])
		else:
			out.append(["guard" if int(host.rider["team"]) == team else "driver", host.horse.flat()])
	for c: Vector2 in TrojanMap.TOWERS:
		if p.distance_to(c) < 7.0 and not TrojanMap.down[TrojanMap.TOWERS.find(c)]:
			out.append(["tower", c])
	for c: Vector2 in TrojanMap.RUNES:
		if p.distance_to(c) < 6.0:
			out.append(["circle", c])
	for c: Vector2 in TrojanMap.RACKS:
		if p.distance_to(c) < 6.0 and c not in TrojanMap.lost:
			out.append(["rack", c])
	if p.x * TrojanMap.side_x(team) > 76.0:
		out.append(["home", Vector2(TrojanMap.side_x(team) * 82.0, 0)])
	for h in 2:
		for c: Array in host.hold.rows_at(h):
			if p.distance_to(c[0]) < 7.0:
				out.append(["line", c[0]])
				break
	var w := way_at(p)
	if w != "" and out.size() < 2:
		out.append(["road", p])
	out.append(["gather", p])
	out.append(["watch", p])
	return out.slice(0, 3)

## The name of the road under this place: "N", "S" or "J" (the middle one), "" off the roads.
func way_at(p: Vector2) -> String:
	var best := ""
	var bd := 5.0
	for k: String in TrojanMap.roads:
		var line: PackedVector2Array = TrojanMap.roads[k]
		for i in range(1, line.size()):
			var d := p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i - 1], line[i]))
			if d < bd:
				bd = d
				best = "N" if "N" in k else "S" if "S" in k else "J"
	return best

func send(u: Dictionary, kind: String, at := Vector2.INF) -> bool:
	var f: Fighter3D = u["f"]
	if float(rest.get(f, -9.0)) > t or not host.live:
		return false
	rest[f] = t + REST
	var envoy: bool = u["rank"] == "Envoy"
	if at == Vector2.INF:
		match kind:
			"home": at = Vector2(TrojanMap.side_x(u["team"]) * 82.0, 0)
			"help", "spears": at = host.flat(u)
			_: at = host.horse.flat()
	# one sign at a time from each
	for m in marks:
		if m["u"] == u:
			m["t"] = 0.0
	var m := {"kind": kind, "at": at, "u": u, "all": LAST_ENVOY if envoy else LAST, "t": LAST_ENVOY if envoy else LAST, "who": _called(u, kind, at, COME_ENVOY if envoy else COME), "node": null}
	if kind == "road":
		roads[u["team"]] = way_at(at)
		if not host.rider.is_empty() and host.rider["team"] == u["team"] and host.rider["bot"]:
			host.rider["road"] = road(u["team"])
			host.horse.pick = host.rider["road"]
	if u["team"] == host.me["team"]:
		m["node"] = _stand(tint(kind))
		host.tell("%s:  %s" % [u["name"], SAY[kind]], u["team"])
		Sfx.play("horn" if envoy else "glow")
		if (m["who"] as Array).size() > 0:
			host.tell("%s is on the way" % " and ".join((m["who"] as Array).slice(0, 2).map(func(w): return w["name"])) if (m["who"] as Array).size() == 1 else "%s are on the way" % " and ".join((m["who"] as Array).slice(0, 2).map(func(w): return w["name"])), u["team"])
	marks.append(m)
	for w: Dictionary in m["who"]:
		w["think"] = 0.0
	return true

## The road a driver of this team was asked to take, by the names the horse knows; "" if none.
func road(team: int) -> String:
	return "J%d" % team if roads[team] == "J" else String(roads[team])

## Who answers: the nearest who are fit for it.
func _called(u: Dictionary, kind: String, at: Vector2, most: int) -> Array:
	if kind in ["ride", "guard", "driver", "road", "watch"]:
		return []               # the whole team hears these
	var fit: Array = host.units.filter(func(o): return o["team"] == u["team"] and o != u and o["bot"] and host.alive(o) and not host.riding(o))
	match kind:
		"tower":
			var bows := fit.filter(func(o): return host.shooter(o))
			fit = bows if not bows.is_empty() else fit
			most = 2
		"circle":
			most = 1
		"rack", "spears":
			fit = fit.filter(func(o): return o["spear"] == null and not o["spearman"] and not host.shooter(o))
			most = mini(most, 3)
	fit.sort_custom(func(a, b): return host.flat(a).distance_to(at) < host.flat(b).distance_to(at))
	# half the team stays with its own work
	return fit.slice(0, mini(most, maxi(1, int(host.size * 0.6))))

## The word every team-mate hears now: "ride", "guard", "driver" or "".
func word(team: int) -> String:
	for i in range(marks.size() - 1, -1, -1):
		var m := marks[i]
		if int(m["u"]["team"]) == team and m["kind"] in ["ride", "guard", "driver"]:
			return m["kind"]
	return ""

## A computer's fighter who was called goes there; true: nothing else to decide for him.
func obey(u: Dictionary) -> bool:
	for i in range(marks.size() - 1, -1, -1):
		var m := marks[i]
		if not (m["who"] as Array).any(func(w): return w["f"] == u["f"]):
			continue
		var at: Vector2 = m["at"]
		var p := host.flat(u)
		var near := host._nearest(host._foes(u), p)
		var reach := 26.0 if host.shooter(u) or u["spear"] != null else 7.0
		u["foe"] = near if not near.is_empty() and host.flat(near).distance_to(p) < reach else {}
		var k := (m["who"] as Array).find(u)
		match String(m["kind"]):
			"rack", "spears":
				if u["spear"] != null:
					return false       # he has one: back to the fight
				var best := Vector2.INF
				for r: Dictionary in host.map["racks"]:
					if int(r["left"]) > 0 and (r["at"] as Vector2).distance_to(p) < best.distance_to(p):
						best = r["at"]
				if best == Vector2.INF:
					return false
				u["goal"] = best
				if not host.rack_near(u).is_empty():
					host.take_spear(u)
			"circle":
				if not host.rune_ready(at) and host.rune_next > 12.0:
					return false
				u["goal"] = at
			"tower":
				u["goal"] = at
			_:
				u["goal"] = at + Vector2(cos(k * 2.3 + 0.6), sin(k * 2.3 + 0.6)) * 3.0
		return true
	return false

func tick(dt: float) -> void:
	t += dt
	var keep: Array[Dictionary] = []
	for m in marks:
		m["t"] = float(m["t"]) - dt
		if m["kind"] == "help":
			m["at"] = host.flat(m["u"])
			if not host.alive(m["u"]):
				m["t"] = 0.0
		elif m["kind"] in ["ride", "guard", "driver"]:
			m["at"] = host.horse.flat()
			# the word has done its work
			if m["kind"] == "ride" and not host.rider.is_empty() or m["kind"] == "driver" and host.rider.is_empty():
				m["t"] = minf(float(m["t"]), 1.0)
		elif m["kind"] == "circle" and not host.rune_ready(m["at"]) and host.rune_next > 12.0:
			m["t"] = minf(float(m["t"]), 3.0)
		var n: Node3D = m["node"]
		if float(m["t"]) <= 0.0:
			if n != null:
				n.queue_free()
			continue
		keep.append(m)
		if n != null:
			var age := float(m["all"]) - float(m["t"])
			var k := minf(clampf(age * 3.0, 0.0, 1.0), clampf(float(m["t"]) * 1.5, 0.0, 1.0))
			var high: bool = m["kind"] in ["ride", "guard", "driver"]
			var p: Vector2 = m["at"]
			n.position = Vector3(p.x, TrojanMap.height(p) + 0.05, p.y)
			var a: Node3D = n.get_child(0)
			a.position.y = (8.2 if high else 3.0) + sin(t * 3.0) * 0.28 + (1.0 - k) * 6.0
			a.rotation.y = t * 1.6
			a.scale = Vector3.ONE * maxf(0.01, k) * (1.5 if high else 1.0)
			n.get_child(1).visible = not high
			for i in 2:
				var r: MeshInstance3D = n.get_child(1).get_child(i)
				var w := fposmod(t * 0.6 + i * 0.5, 1.0)
				r.scale = Vector3(1, 0.4, 1) * lerpf(0.5, 2.2, w) * maxf(0.01, k)
				(r.material_override as StandardMaterial3D).albedo_color.a = sin(w * PI) * k
	marks = keep

## A solid arrow that points down at the place, and rings that run out from it.
func _stand(c: Color) -> Node3D:
	var n := Node3D.new()
	var a := MeshInstance3D.new()
	a.mesh = _pointer()
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 0.45
	m.roughness = 0.5
	a.material_override = m
	n.add_child(a)
	var g := Node3D.new()
	n.add_child(g)
	for i in 2:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.94
		tm.outer_radius = 1.0
		tm.rings = 36
		tm.ring_segments = 5
		var r := MeshInstance3D.new()
		r.mesh = tm
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.albedo_color = c
		r.material_override = rm
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.add_child(r)
	add_child(n)
	return n

static func _pointer() -> ArrayMesh:
	if _arrow != null:
		return _arrow
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	# a four-sided spear head: a long point below, a short one above, a collar between them
	var ring := func(y: float, r: float) -> Array:
		var o := []
		for i in 4:
			o.append(Vector3(cos(i * PI * 0.5) * r, y, sin(i * PI * 0.5) * r))
		return o
	var rows := [ring.call(-0.9, 0.0), ring.call(0.1, 0.52), ring.call(0.3, 0.2), ring.call(0.9, 0.24), ring.call(1.0, 0.0)]
	for j in rows.size() - 1:
		for i in 4:
			var a: Vector3 = rows[j][i]
			var b: Vector3 = rows[j][(i + 1) % 4]
			var c: Vector3 = rows[j + 1][(i + 1) % 4]
			var d: Vector3 = rows[j + 1][i]
			for v in [a, b, c, a, c, d]:
				st.add_vertex(v)
	st.generate_normals()
	_arrow = st.commit()
	return _arrow
