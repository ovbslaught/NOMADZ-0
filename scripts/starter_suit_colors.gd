extends Node
## Brett Dec 12 2026: suit dark grey / silver / orange lights, head stays.
## Runtime material duplicates only; the GLB on disk is never edited.
## Textured suit materials are tinted (albedo_color multiplies the texture),
## helmet goes silver, FORGE7 emissives go orange, head/hair/eyes/emblem kept.

var applied := {"dark": 0, "silver": 0, "orange": 0, "kept": 0}

func _ready() -> void:
	call_deferred("_apply")

func _apply() -> void:
	var model := get_parent().get_node_or_null("Model")
	if model == null:
		return
	_walk(model)
	print("SUIT_COLORS dark=", applied.dark, " silver=", applied.silver,
		" orange=", applied.orange, " kept=", applied.kept)

func _walk(n: Node) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh:
			for s in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D:
					_recolor(mi, s, mat as StandardMaterial3D)
	for c in n.get_children():
		_walk(c)

func _recolor(mi: MeshInstance3D, surface: int, src: StandardMaterial3D) -> void:
	var key := (src.resource_name + " " + String(mi.name)).to_lower()
	if "head" in key or "face" in key or "hair" in key or "iris" in key \
			or "pupil" in key or "emblem" in key or "eye" in key:
		applied.kept += 1
		return
	var m := src.duplicate() as StandardMaterial3D
	if "cyan" in key or "screen" in key:
		m.emission_enabled = true
		m.emission = Color(1.0, 0.35, 0.05)
		m.emission_energy_multiplier = 2.0
		applied.orange += 1
	elif "helmet" in key and "glass" not in key and "windshield" not in key:
		m.albedo_color = Color(0.75, 0.78, 0.82)
		m.metallic = 0.8
		m.roughness = 0.3
		applied.silver += 1
	elif "glass" in key or "windshield" in key:
		applied.kept += 1
		return
	else:
		m.albedo_color = Color(0.38, 0.40, 0.44)
		m.metallic = 0.55
		m.roughness = 0.45
		applied.dark += 1
	mi.set_surface_override_material(surface, m)
