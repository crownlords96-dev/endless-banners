class_name TrojanDraft
extends Node3D
## DRAFTS for Yahya to look at, never in the game (Jan 2 2027): a catapult beside each castle and a way
## behind a waterfall. Models: tools/trojan_drafts.py. Shown by `demo=kinds part=catapult|cave`.

const STANDS := Vector2(77.0, 16.0)      # the catapults: this and its mirror
const CAVE := Vector2(71.0, 50.0)        # the caves: this and its mirror
var host: Trojan3D
var arm: Node3D
var side := -1.0
var stone: MeshInstance3D
var go := Vector3.ZERO
var fire := -1.0
var to := Vector3.ZERO

static func catapult(h: Trojan3D, m: float) -> TrojanDraft:
	var d := TrojanDraft.new()
	d.host = h
	d.side = m
	h.world.add_child(d)
	d.position = Vector3(STANDS.x * m, 0, STANDS.y)
	d.rotation.y = 0.0 if m < 0.0 else PI
	d.add_child(TrojanMap.piece("draft_catapult"))
	d.arm = TrojanMap.piece("draft_arm")
	d.arm.position = Vector3(0, 1.33, 0)
	d.add_child(d.arm)
	return d

func throw(at: Vector3) -> void:
	to = at
	fire = 0.0
	Sfx.at(global_position, "trojan_creak")

func _process(dt: float) -> void:
	if fire < 0.0:
		return
	var was := fire
	fire += dt
	# a slow pull back, then it leaps
	arm.rotation.z = 0.12 * smoothstep(0.0, 0.5, fire) - 1.35 * pow(clampf((fire - 0.55) / 0.17, 0.0, 1.0), 2.0) * (1.0 - 0.92 * smoothstep(1.4, 3.4, fire))
	if was < 0.72 and fire >= 0.72:
		stone = MeshInstance3D.new()
		stone.mesh = TrojanRuin.mesh("brown")
		stone.scale = Vector3.ONE * 0.95
		host.world.add_child(stone)
		stone.position = global_position + Vector3(0, 4.0, 0)
		var t := 2.1
		go = (to - stone.position) / t + Vector3.UP * 0.5 * 12.0 * t
		Sfx.at(global_position, "ult_boom")
	if stone != null:
		go.y -= 12.0 * dt
		stone.position += go * dt
		stone.rotation += Vector3(3.1, 1.3, 2.2) * dt
		if stone.position.y < 0.2:
			host.ruin.burst(stone.position, 3.6)
			host.shake = 0.5
			stone.queue_free()
			stone = null

static func cave(h: Trojan3D, m: float) -> Node3D:
	var n := Node3D.new()
	h.world.add_child(n)
	n.position = Vector3(CAVE.x * m, 0, CAVE.y)
	n.rotation.y = PI if m < 0.0 else 0.0
	n.add_child(TrojanMap.piece("draft_cave", true))
	for lay in 2:                # the curtain: one thick sheet and a thinner one before it
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var wide := 2.5 - lay * 0.7
		for i in 17:
			var t := i / 16.0
			var x := -5.2 - 2.6 * sqrt(t) - lay * 0.3
			var y := 6.7 - 0.5 * t - 6.5 * t * t
			for j in 25:
				var a := TAU * j / 24.0
				st.set_normal(Vector3(-absf(cos(a)) - 0.2, 0.3, sin(a) * 0.6).normalized())
				st.set_uv(Vector2(j / 24.0 * 3.0, t * 7.5 + lay * 2.3))
				st.set_color(Color(t, 0.3 + lay * 0.4, 0))
				st.add_vertex(Vector3(x - cos(a) * (0.12 + 0.16 * t), y, sin(a) * wide * (0.9 + 0.16 * t)))
			if i < 16:
				for j in 24:
					var k := i * 25 + j
					for v: int in [k, k + 1, k + 25, k + 1, k + 26, k + 25]:
						st.add_index(v)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = TrojanWater._gush
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	var pool := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 3.0
	cy.bottom_radius = 3.0
	cy.height = 0.1
	pool.mesh = cy
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color("#1d5f6b")
	wm.roughness = 0.12
	wm.metallic_specular = 0.7
	pool.material_override = wm
	pool.position = Vector3(-8.5, 0.06, 0)
	pool.scale.z = 1.15
	n.add_child(pool)
	return n
