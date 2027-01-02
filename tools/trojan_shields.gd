extends SceneTree
## Does the shield cut through its owner? godot --headless --path . --script tools/trojan_shields.gd -- part/parts [raw] [only=id]
## Every move of every commander with a shield is stopped at 8 moments; some hundred points of his skin are looked
## at: how far does a limb that is also behind the plate stand out before it (in centimetres)?

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var a := OS.get_cmdline_user_args()
	var part := a[0].split("/")
	var raw := a.has("raw")
	var world := Node3D.new()
	root.add_child(world)
	var ids := Char3D.ids().filter(func(i): return (Char3D.def(i).get("attach", {}) as Dictionary).has("shield") and not Char3D.def(i).get("two_swords", false))
	for x in a:
		if x.begins_with("only="):
			ids = [x.trim_prefix("only=")]
	var worst := 0.0
	for k in ids.size():
		if k % int(part[1]) != int(part[0]):
			continue
		var f := Fighter3D.new(ids[k], world, Vector3.ZERO, 0.0)
		await process_frame
		if not TrojanShield.has(f.holder) or f.anim == null:
			continue
		var sk: Skeleton3D = f.holder.get_meta("skel")
		var piv: Node3D = f.holder.get_meta("attach_shield")
		var bi := Char3D.bone(sk, piv.get_parent().bone_name)
		var pv := piv.transform
		var inv := (sk.get_bone_global_rest(bi) * pv).affine_inverse()
		f.anim.stop(true)
		f.anim.play("idle")
		f.anim.seek(0.1, true)
		var ch := (sk.get_bone_global_pose(bi) * pv).affine_inverse() * sk.get_bone_global_pose(Char3D.bone(sk, "Spine2")).origin
		var pl := TrojanShield.plate(piv, ch)
		var m := 1.0 / pv.basis.get_scale().x       # a metre... in the pivot's space, over the bone's
		var metre := (Char3D._chain(sk, f.holder) * sk.get_bone_global_rest(bi) * pv).basis.get_scale().x
		# the skin
		var pts := []
		for mi: MeshInstance3D in sk.find_children("*", "MeshInstance3D", true, false):
			if mi.skin == null or mi.mesh == null:
				continue
			for s in mi.mesh.get_surface_count():
				var ar := mi.mesh.surface_get_arrays(s)
				var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
				var bs = ar[Mesh.ARRAY_BONES]
				var ws = ar[Mesh.ARRAY_WEIGHTS]
				if bs == null or vs.is_empty():
					continue
				var per: int = bs.size() / vs.size()
				for i in range(0, vs.size(), maxi(1, vs.size() / 1500)):
					var best := 0
					for q in per:
						if ws[i * per + q] > ws[i * per + best]:
							best = q
					var l := []
					for q in per:
						if ws[i * per + q] > 0.08:
							var bind: int = bs[i * per + q]
							var bone := mi.skin.get_bind_bone(bind)
							if bone < 0:
								bone = sk.find_bone(mi.skin.get_bind_name(bind))
							l.append([bone, mi.skin.get_bind_pose(bind) * vs[i], ws[i * per + q]])
							if q == best:
								l[-1].append(true)
					l.sort_custom(func(x, y): return x[2] > y[2])
					pts.append(l)
		var clips := []
		for n in f.anim.get_animation_list():
			if not "/" in n and n != "RESET":
				clips.append(n)
		for n: String in TrojanMotion.all():
			var full := TrojanMotion.of(f, n)
			if full != "" and not (n.begins_with("push") or n.begins_with("heal")):      # (on his back then)
				clips.append(full)
		var fix := TrojanShield.put(f.holder) if not raw else null
		if fix != null:
			fix.active = false
		var line := []
		var out_far := 0.0
		for c: String in clips:
			f.anim.stop(true)
			f.anim.play(c)
			var top := 0.0
			var who := ""
			var bad := 0
			for h in 8:
				f.anim.seek(f.anim.get_animation(c).length * (h + 0.5) / 8.0, true)
				if fix != null:
					fix.carried = 1.0 if c in TrojanShield.CARRIED else 0.0
					fix.hold(sk)
					fix.settle(sk)
					fix.off = minf(fix.need(sk), TrojanShield.MOST)
					out_far = maxf(out_far, fix.open)
					fix.lay()
				var gp := []
				for b in sk.get_bone_count():
					gp.append(sk.get_bone_global_pose(b))
				var to: Transform3D = (gp[bi] * piv.transform).affine_inverse()
				var front := {}
				var behind := {}
				for l: Array in pts:
					var p := Vector3.ZERO
					var w := 0.0
					for e: Array in l:
						p += ((gp[e[0]] as Transform3D) * (e[1] as Vector3)) * e[2]
						w += e[2]
					p = to * (p / w) - pl["o"]
					var r := Vector2(p.dot(pl["a"]) / pl["ra"], p.dot(pl["b"]) / pl["rb"]).length()
					if r > 0.95:
						continue
					var z := (p.dot(pl["n"]) - float(pl["out"][clampi(int(r * 6), 0, 5)])) * metre * 100.0
					var b: int = l[0][0]
					if z > 0.0:
						front[b] = maxf(front.get(b, 0.0), z)
					elif z > -35.0:
						behind[b] = true
				var here := 0.0
				for b in front:
					var nm := sk.get_bone_name(b)
					if behind.has(b) and front[b] > here and front[b] < 45.0:
						here = front[b]
						if here > top:
							top = here
							who = nm.get_slice(":", 1) if ":" in nm else nm
				if here > 1.0:
					bad += 1
			if top > 1.0:
				line.append("%s %.0f(%d) %s" % [c, top, bad, who])
			worst = maxf(worst, top)
		print("== %s r=%.2f open %.2f  %d of %d cut: %s" % [ids[k], float(pl["ra"]) * metre, out_far, line.size(), clips.size(), ", ".join(line)])
		f.holder.queue_free()
	quit()
