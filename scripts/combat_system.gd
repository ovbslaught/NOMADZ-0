extends Node3D
## Unified Beat 'Em Up Melee + Proton Blade + Sword + Blaster Gun + Arm Cannon
## Wires Brett's actual equipment/weapon assets (sword.tscn, templateweapons.glb,
## VultureProtonBlade, VultureArmCannon) with digitize materialization, hitstop,
## knockback, and combo escalation.

enum WeaponMode { MELEE, PROTON_BLADE, SWORD, GUN, ARM_CANNON }
const WEAPON_NAMES := ["BEAT 'EM UP", "PROTON BLADE", "CYBER SWORD", "BLASTER GUN", "ARM CANNON"]

const DAMAGE := preload("res://scripts/vulture_logic/damage_util.gd")
const PROJECTILE := preload("res://scripts/vulture_logic/energy_projectile.gd")

signal weapon_changed(mode: int, label: String)
signal combo_changed(step: int, target_name: String, damage: float)
signal charge_updated(level: int, fraction: float)

var weapon_mode: int = WeaponMode.MELEE
var combo_step: int = 0
var _combo_reset_t: float = 0.0
var _attack_cool: float = 0.0
var _gun_cool: float = 0.0
var _charging: bool = false

var _player: CharacterBody3D
var _blade: Node3D
var _cannon: Node3D
var _gear: Node3D
var _model_root: Node3D

var _sword_rig: Node3D
var _gun_rig: Node3D
var _cannon_rig: Node3D
var _proton_rig: Node3D
var _charge_orb: MeshInstance3D
var _swing_pivot: Node3D
var _swing_t: float = 0.0
var _air_slamming: bool = false
var _hitstop_t: float = 0.0
var _shake_trauma: float = 0.0
static var _spark_mesh: BoxMesh = null

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	_blade = _player.get_node_or_null("ProtonBlade") as Node3D if _player else null
	_cannon = _player.get_node_or_null("ArmCannon") as Node3D if _player else null
	_model_root = _player.get_node_or_null("Model") as Node3D if _player else null
	_gear = _player.get_node_or_null("Model/DigitizingGear") as Node3D if _player else null

	_swing_pivot = Node3D.new()
	_swing_pivot.name = "WeaponSwingPivot"
	_swing_pivot.position = Vector3(0.32, 0.22, -0.22)
	add_child(_swing_pivot)

	_build_sword_rig()
	_build_gun_rig()
	_upgrade_proton_blade_visual()
	_upgrade_arm_cannon_visual()

	if _cannon and _cannon.has_signal("charge_changed"):
		_cannon.connect("charge_changed", func(lvl: int, frac: float) -> void:
			charge_updated.emit(lvl, frac))
	set_weapon_mode(WeaponMode.MELEE)

func _build_sword_rig() -> void:
	_sword_rig = Node3D.new()
	_sword_rig.name = "RealSwordRig"
	var inst: Node3D = null
	if ResourceLoader.exists("res://player/equipment_system/equipment/sword.tscn"):
		var ps := ResourceLoader.load("res://player/equipment_system/equipment/sword.tscn") as PackedScene
		if ps != null:
			inst = ps.instantiate() as Node3D
	if inst != null:
		inst.set_script(null)
		for cs in inst.find_children("*", "CollisionShape3D", true, false):
			cs.free()
		inst.scale = Vector3.ONE * 1.9
		inst.rotation_degrees = Vector3(-75, 0, 0)
		_sword_rig.add_child(inst)
	else:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.06, 1.1, 0.12)
		mi.mesh = bm; mi.position.z = -0.55; mi.rotation_degrees.x = -90
		_sword_rig.add_child(mi)
	_sword_rig.visible = false
	_swing_pivot.add_child(_sword_rig)

func _build_gun_rig() -> void:
	_gun_rig = Node3D.new()
	_gun_rig.name = "RealBlasterRig"
	var loaded: Node3D = null
	var res_path := "res://assets/templateweapons.glb"
	if ResourceLoader.exists(res_path):
		var ps := ResourceLoader.load(res_path) as PackedScene
		if ps != null:
			loaded = ps.instantiate() as Node3D
	if loaded == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		if FileAccess.file_exists(abs_path):
			var doc := GLTFDocument.new(); var st := GLTFState.new()
			if doc.append_from_file(abs_path, st) == OK:
				loaded = doc.generate_scene(st) as Node3D
	if loaded != null:
		# Keep only one compact firearm/weapon submesh if multiple exist
		loaded.scale = Vector3.ONE * 0.45
		loaded.rotation_degrees = Vector3(0, 180, 0)
		_gun_rig.add_child(loaded)
	else:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.05; cm.bottom_radius = 0.08; cm.height = 0.55
		mi.mesh = cm; mi.rotation_degrees.x = 90
		_gun_rig.add_child(mi)
	_gun_rig.position = Vector3(0.38, 0.25, -0.35)
	_gun_rig.visible = false
	add_child(_gun_rig)

func _upgrade_proton_blade_visual() -> void:
	_proton_rig = Node3D.new()
	_proton_rig.name = "ProtonBladePlasmaRig"
	# Articulated hilt + glowing dual-core plasma blade + light
	var hilt := MeshInstance3D.new()
	var hc := CylinderMesh.new(); hc.top_radius = 0.045; hc.bottom_radius = 0.05; hc.height = 0.28
	var hm := StandardMaterial3D.new(); hm.albedo_color = Color(0.12, 0.14, 0.2); hm.metallic = 0.9; hm.roughness = 0.2
	hc.material = hm; hilt.mesh = hc; hilt.rotation_degrees.x = 90
	_proton_rig.add_child(hilt)

	var core := MeshInstance3D.new()
	var pm := PrismMesh.new(); pm.size = Vector3(0.035, 1.55, 0.09)
	var cm := StandardMaterial3D.new()
	cm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cm.albedo_color = Color(0.92, 1.0, 1.0)
	pm.material = cm; core.mesh = pm
	core.rotation_degrees = Vector3(-90, 0, 0); core.position = Vector3(0, 0, -0.88)
	_proton_rig.add_child(core)

	var sheath := MeshInstance3D.new()
	var sm := PrismMesh.new(); sm.size = Vector3(0.085, 1.65, 0.20)
	var shm := StandardMaterial3D.new()
	shm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shm.albedo_color = Color(0.15, 0.92, 1.0, 0.48)
	shm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.material = shm; sheath.mesh = sm
	sheath.rotation_degrees = Vector3(-90, 0, 0); sheath.position = Vector3(0, 0, -0.90)
	_proton_rig.add_child(sheath)

	var glow := OmniLight3D.new()
	glow.light_color = Color(0.2, 0.95, 1.0)
	glow.light_energy = 1.8
	glow.omni_range = 6.5
	glow.position = Vector3(0, 0, -0.8)
	_proton_rig.add_child(glow)

	_proton_rig.visible = false
	_swing_pivot.add_child(_proton_rig)
	if _blade != null:
		var old_mi := _blade.get_child(0) as MeshInstance3D
		if old_mi != null:
			old_mi.mesh = pm
			old_mi.rotation_degrees = Vector3(-90, 0, 0)
			old_mi.position = Vector3(0, 0, -0.78)

func _upgrade_arm_cannon_visual() -> void:
	if _cannon == null:
		return
	_cannon_rig = Node3D.new()
	_cannon_rig.name = "ArmCannonSleek"
	var barrel := MeshInstance3D.new()
	var cyl := CylinderMesh.new(); cyl.top_radius = 0.09; cyl.bottom_radius = 0.15; cyl.height = 0.68
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.14, 0.22); mat.metallic = 0.85; mat.roughness = 0.2
	mat.emission_enabled = true; mat.emission = Color(0.1, 0.82, 1.0); mat.emission_energy_multiplier = 1.4
	cyl.material = mat; barrel.mesh = cyl; barrel.rotation_degrees.x = 90
	_cannon_rig.add_child(barrel)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.10; tm.outer_radius = 0.15
	var rm := StandardMaterial3D.new(); rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.25, 0.95, 1.0)
	tm.material = rm; ring.mesh = tm; ring.rotation_degrees.x = 90; ring.position.z = -0.30
	_cannon_rig.add_child(ring)
	var old_mi := _cannon.get_child(0) as MeshInstance3D
	if old_mi != null:
		old_mi.visible = false
	_charge_orb = MeshInstance3D.new()
	var csp := SphereMesh.new(); csp.radius = 0.18; csp.height = 0.36; csp.radial_segments = 14; csp.rings = 8
	var cmat := StandardMaterial3D.new(); cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = Color(0.2, 0.95, 1.0, 0.85); cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	csp.material = cmat; _charge_orb.mesh = csp; _charge_orb.position = Vector3(0, 0, -0.45)
	_charge_orb.visible = false
	_cannon_rig.add_child(_charge_orb)
	_cannon.add_child(_cannon_rig)

func current_weapon_name() -> String:
	return WEAPON_NAMES[clampi(weapon_mode, 0, WEAPON_NAMES.size() - 1)]

func cycle_weapon(step: int = 1) -> int:
	return set_weapon_mode((weapon_mode + step) % WEAPON_NAMES.size())

func set_weapon_mode(mode: int) -> int:
	var n := WEAPON_NAMES.size()
	weapon_mode = ((mode % n) + n) % n
	_sword_rig.visible = (weapon_mode == WeaponMode.SWORD)
	_gun_rig.visible = (weapon_mode == WeaponMode.GUN)
	if _proton_rig:
		_proton_rig.visible = (weapon_mode == WeaponMode.PROTON_BLADE)
	var vis_node: Node3D = null
	if weapon_mode == WeaponMode.SWORD:
		vis_node = _sword_rig
	elif weapon_mode == WeaponMode.GUN:
		vis_node = _gun_rig
	elif weapon_mode == WeaponMode.PROTON_BLADE:
		vis_node = _proton_rig
	if _gear and _gear.has_method("trigger_digitize_fx"):
		_gear.call("trigger_digitize_fx", current_weapon_name(), vis_node)
	weapon_changed.emit(weapon_mode, current_weapon_name())
	return weapon_mode

func trigger_light_attack() -> bool:
	if weapon_mode in [WeaponMode.GUN, WeaponMode.ARM_CANNON]:
		return fire_blaster()
	if _attack_cool > 0.0:
		return false
	match weapon_mode:
		WeaponMode.MELEE:
			return _do_beatemup_strike(false)
		WeaponMode.PROTON_BLADE:
			return _do_proton_blade_combo(false)
		WeaponMode.SWORD:
			return _do_sword_slash()
	return false

func trigger_heavy_attack() -> bool:
	if weapon_mode in [WeaponMode.GUN, WeaponMode.ARM_CANNON]:
		return _fire_plasma_cannon_burst()
	if _attack_cool > 0.0:
		return false
	# Midair heavy melee / sword / proton slam -> Meteor Ground Slam!
	if _player and not _player.is_on_floor() and not bool(_player.get("is_in_water")) and weapon_mode in [WeaponMode.MELEE, WeaponMode.PROTON_BLADE, WeaponMode.SWORD]:
		return _start_air_meteor_slam()
	match weapon_mode:
		WeaponMode.PROTON_BLADE:
			return _do_proton_blade_combo(true)
		WeaponMode.SWORD:
			return _fire_sword_energy_wave()
		_:
			return _do_beatemup_strike(true)

func begin_ranged_charge() -> void:
	if weapon_mode == WeaponMode.GUN:
		fire_blaster()
		return
	if _cannon and _cannon.has_method("begin_charge"):
		_charging = true
		_cannon.call("begin_charge")
		if _cannon_rig:
			_cannon_rig.visible = true

func release_ranged_charge(aim_dir: Vector3) -> void:
	if _charging and _cannon and _cannon.has_method("release"):
		_charging = false
		_cannon.call("release", aim_dir)
		charge_updated.emit(0, 0.0)

func fire_blaster() -> bool:
	if _gun_cool > 0.0 or _player == null:
		return false
	_gun_cool = 0.16
	var aim := _aim_dir()
	var p: Area3D = PROJECTILE.new()
	p.setup(aim, 54.0, 22.0, _player, Color(0.25, 0.92, 1.0))
	if get_tree().current_scene:
		get_tree().current_scene.add_child(p)
		p.global_position = _player.global_position + Vector3(0, 0.35, 0) + aim * 0.75
	_spawn_arc_vfx(Color(0.25, 0.95, 1.0), 0.7)
	return true

func _fire_plasma_cannon_burst() -> bool:
	if _gun_cool > 0.0 or _player == null:
		return false
	_gun_cool = 0.52
	var aim := _aim_dir()
	for spread in [-0.07, 0.0, 0.07]:
		var dir := aim.rotated(Vector3.UP, spread)
		var p: Area3D = PROJECTILE.new()
		p.setup(dir, 48.0, 28.0, _player, Color(1.0, 0.42, 0.15))
		if get_tree().current_scene:
			get_tree().current_scene.add_child(p)
			p.global_position = _player.global_position + Vector3(0, 0.35, 0) + dir * 0.85
	_spawn_arc_vfx(Color(1.0, 0.45, 0.12), 1.6)
	return true

func _do_proton_blade_combo(whirlwind: bool) -> bool:
	if _blade and _blade.has_method("swing"):
		_blade.call("swing")
	_attack_cool = 0.42 if whirlwind else 0.24
	_swing_t = 0.26
	combo_step = 3 if whirlwind else ((combo_step + 1) % 3)
	_combo_reset_t = 0.85
	_forward_lunge(7.5 if whirlwind else 6.0)
	var col: Color = Color(1.0, 0.25, 0.88) if whirlwind else [Color(0.15, 0.95, 1.0), Color(0.35, 0.85, 1.0), Color(0.85, 0.3, 1.0)][combo_step]
	var reach: float = 4.2 if whirlwind else (3.1 + combo_step * 0.25)
	var arc: float = 360.0 if whirlwind else 155.0
	var dmg: float = 58.0 if whirlwind else (32.0 + combo_step * 10.0)
	_spawn_arc_vfx(col, reach * 0.9)
	_trigger_voxel_shatter(_player.global_position + _facing_dir() * 2.4, 4.6 if whirlwind else 3.2, 18.0 if whirlwind else 13.0, col)
	_melee_sweep(dmg, reach, arc, 14.0 if whirlwind else 8.5, 6.0 if whirlwind else 2.8)
	return true

func _fire_sword_energy_wave() -> bool:
	if _player == null:
		return false
	_attack_cool = 0.46
	_swing_t = 0.26
	_forward_lunge(5.0)
	var aim := _aim_dir()
	var col := Color(0.55, 0.92, 1.0)
	_spawn_arc_vfx(col, 3.2)
	var p: Area3D = PROJECTILE.new()
	p.setup(aim, 44.0, 48.0, _player, col)
	if get_tree().current_scene:
		get_tree().current_scene.add_child(p)
		p.global_position = _player.global_position + Vector3(0, 0.4, 0) + aim * 1.1
		p.scale = Vector3(5.5, 0.65, 2.2) # Wide glowing horizontal crescent sword wave!
	_trigger_voxel_shatter(_player.global_position + _facing_dir() * 2.5, 3.5, 14.0, col)
	_melee_sweep(40.0, 3.4, 150.0, 12.0, 4.0)
	return true

func _start_air_meteor_slam() -> bool:
	if _player == null:
		return false
	_attack_cool = 0.55
	_air_slamming = true
	_player.velocity.y = -34.0
	_spawn_arc_vfx(Color(1.0, 0.45, 0.12), 2.4)
	return true

func _finish_air_meteor_slam() -> void:
	_air_slamming = false
	if _player == null:
		return
	var col := Color(1.0, 0.35, 0.15)
	_spawn_arc_vfx(col, 5.5)
	_add_camera_shake(0.85)
	_spawn_impact_sparks(_player.global_position + Vector3(0, 0.4, 0), col, 10)
	_trigger_voxel_shatter(_player.global_position, 6.5, 24.0, col)
	_melee_sweep(72.0, 5.8, 360.0, 20.0, 10.5)
	combo_changed.emit(4, "METEOR SLAM", 72.0)

func _do_sword_slash() -> bool:
	_attack_cool = 0.28
	_swing_t = 0.24
	combo_step = (combo_step + 1) % 3
	_combo_reset_t = 0.75
	_forward_lunge(6.5)
	_spawn_arc_vfx(Color(0.7, 0.9, 1.0), 2.8)
	_melee_sweep(34.0 + combo_step * 8.0, 3.2, 130.0, 9.0, 3.2)
	_trigger_voxel_shatter(_player.global_position + _facing_dir() * 2.3, 3.0, 12.0, Color(0.55, 0.9, 1.0))
	return true

func _do_beatemup_strike(heavy: bool) -> bool:
	_attack_cool = 0.44 if heavy else 0.24
	if not heavy:
		combo_step = (combo_step + 1) % 3
		_combo_reset_t = 0.70
	else:
		combo_step = 3
		_combo_reset_t = 0.45
	var dmg: float = 52.0 if heavy else [18.0, 26.0, 42.0][combo_step]
	var reach: float = 3.6 if heavy else (2.6 + combo_step * 0.35)
	var arc: float = 180.0 if heavy else 125.0
	var kb: float = 16.0 if heavy else (5.5 + combo_step * 4.5)
	var lift: float = 7.5 if heavy else (1.5 + combo_step * 2.0)
	_forward_lunge(9.0 if heavy else 5.5)
	var col: Color = Color(1.0, 0.35, 0.12) if heavy else [Color(0.2, 0.9, 1.0), Color(0.5, 0.75, 1.0), Color(1.0, 0.3, 0.85)][combo_step]
	_spawn_arc_vfx(col, reach * 0.85)
	var hit_pos := _player.global_position + _facing_dir() * 2.2
	_trigger_voxel_shatter(hit_pos, 4.2 if heavy else 2.6, 16.0 if heavy else 10.0, col)
	_melee_sweep(dmg, reach, arc, kb, lift)
	return true

func _trigger_voxel_shatter(at: Vector3, rad: float, force: float, col: Color) -> void:
	for vw in get_tree().get_nodes_in_group(&"voxel_world"):
		if vw.has_method("explode_at"):
			vw.call("explode_at", at, rad, force, col)

func _forward_lunge(speed: float) -> void:
	if _player == null:
		return
	var fwd := _facing_dir()
	_player.velocity.x = fwd.x * speed
	_player.velocity.z = fwd.z * speed
	if _player.has_signal("action_triggered"):
		_player.action_triggered.emit(&"attack")

func _facing_dir() -> Vector3:
	if _model_root != null:
		# Model faces +Z rotated by _model.rotation.y
		return _model_root.global_basis.z.normalized()
	return _aim_dir()

func _aim_dir() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return -cam.global_basis.z.normalized() if cam else -_player.global_basis.z.normalized()

func _melee_sweep(dmg: float, reach: float, arc_deg: float, kb: float, lift: float) -> void:
	if _player == null:
		return
	var origin := _player.global_position
	var fwd := Vector3(_facing_dir().x, 0.0, _facing_dir().z).normalized()
	if fwd.length() < 0.01:
		fwd = Vector3.FORWARD
	for n in get_tree().get_nodes_in_group(&"damageable"):
		if not (n is Node3D) or n == _player:
			continue
		var target := n as Node3D
		var to := target.global_position - origin
		var dist := Vector2(to.x, to.z).length()
		if dist > reach or absf(to.y) > 2.8:
			continue
		var flat_to := Vector3(to.x, 0.0, to.z)
		if flat_to.length() > 0.05 and rad_to_deg(fwd.angle_to(flat_to.normalized())) > arc_deg * 0.5:
			continue
		var dealt := DAMAGE.apply(target, dmg, _player)
		if target.has_method("apply_knockback"):
			var push_dir := flat_to.normalized() if flat_to.length() > 0.05 else fwd
			target.call("apply_knockback", push_dir * kb + Vector3.UP * lift)
		if dealt > 0.0:
			var is_crit := dmg >= 42.0
			_hitstop_t = 0.042 if is_crit else 0.026
			Engine.time_scale = 0.16
			_add_camera_shake(0.55 if is_crit else 0.28)
			var hit_pt := target.global_position + Vector3(0.0, 1.35, 0.0)
			var fx_col := Color(1.0, 0.32, 0.85) if is_crit else Color(0.22, 0.98, 1.0)
			_spawn_damage_popup(hit_pt, dealt, is_crit)
			_spawn_impact_sparks(hit_pt, fx_col, 8 if is_crit else 5)
		combo_changed.emit(maxi(1, combo_step + 1), String(target.name), dealt)

func _add_camera_shake(amount: float) -> void:
	_shake_trauma = minf(1.0, _shake_trauma + amount)

func _spawn_damage_popup(pos: Vector3, amount: float, is_crit: bool) -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	var lbl := Label3D.new()
	lbl.text = ("CRIT -%d!" % int(roundf(amount))) if is_crit else ("-%d" % int(roundf(amount)))
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.font_size = 56 if is_crit else 42
	lbl.pixel_size = 0.0085
	lbl.modulate = Color(1.0, 0.82, 0.18) if is_crit else Color(0.25, 0.98, 1.0)
	lbl.outline_size = 10
	lbl.outline_modulate = Color(0.04, 0.01, 0.08)
	get_tree().current_scene.add_child(lbl)
	lbl.global_position = pos + Vector3(randf_range(-0.35, 0.35), 0.25, randf_range(-0.35, 0.35))
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y + 1.45, 0.62)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.62)
	tw.tween_callback(lbl.queue_free)

func _spawn_impact_sparks(pos: Vector3, col: Color, count: int) -> void:
	if get_tree() == null or get_tree().current_scene == null:
		return
	if _spark_mesh == null:
		_spark_mesh = BoxMesh.new()
		_spark_mesh.size = Vector3(0.09, 0.09, 0.36)
	for _i in count:
		var mi := MeshInstance3D.new()
		mi.mesh = _spark_mesh
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(col.r, col.g, col.b, 0.95)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mi.material_override = m
		get_tree().current_scene.add_child(mi)
		mi.global_position = pos
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.2), randf_range(-1.0, 1.0)).normalized()
		mi.look_at(pos + dir, Vector3.UP)
		var tw := mi.create_tween()
		tw.tween_property(mi, "global_position", pos + dir * randf_range(1.4, 3.2), 0.28)
		tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.28)
		tw.tween_callback(mi.queue_free)

static var _arc_torus: TorusMesh = null

func _spawn_arc_vfx(col: Color, radius: float) -> void:
	if _player == null or get_tree() == null or get_tree().current_scene == null:
		return
	if _arc_torus == null:
		_arc_torus = TorusMesh.new()
		_arc_torus.inner_radius = 0.55; _arc_torus.outer_radius = 0.72
		_arc_torus.rings = 16; _arc_torus.ring_segments = 6
	var mi := MeshInstance3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.mesh = _arc_torus
	mi.material_override = m
	mi.scale = Vector3.ONE * radius
	get_tree().current_scene.add_child(mi)
	mi.global_position = _player.global_position + _facing_dir() * 0.8 + Vector3(0, 0.2, 0)
	mi.rotation.x = randf_range(-0.35, 0.35)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * (radius * 1.45), 0.16)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.16)
	tw.tween_callback(mi.queue_free)

func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	_attack_cool = maxf(0.0, _attack_cool - real_dt)
	_gun_cool = maxf(0.0, _gun_cool - real_dt)
	if _hitstop_t > 0.0:
		_hitstop_t -= real_dt
		if _hitstop_t <= 0.0:
			Engine.time_scale = 1.0
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - real_dt * 2.4)
		var cam := get_viewport().get_camera_3d() if get_viewport() != null else null
		if cam != null:
			var mag := _shake_trauma * _shake_trauma * 0.28
			cam.h_offset = randf_range(-mag, mag) if mag > 0.001 else 0.0
			cam.v_offset = randf_range(-mag, mag) if mag > 0.001 else 0.0
	if _air_slamming and _player != null:
		if _player.is_on_floor() or bool(_player.get("is_in_water")):
			_finish_air_meteor_slam()
	if _combo_reset_t > 0.0:
		_combo_reset_t -= delta
		if _combo_reset_t <= 0.0:
			combo_step = 0
	if _swing_t > 0.0:
		_swing_t = maxf(0.0, _swing_t - delta)
		var dir_sign := -1.0 if (combo_step % 2 == 1) else 1.0
		_swing_pivot.rotation.y = lerpf(-1.65 * dir_sign, 1.55 * dir_sign, 1.0 - _swing_t / 0.26)
	else:
		_swing_pivot.rotation.y = lerpf(_swing_pivot.rotation.y, 0.0, minf(1.0, delta * 14.0))
	if _cannon_rig:
		_cannon_rig.visible = _charging or (weapon_mode == WeaponMode.ARM_CANNON)
	if _charge_orb and _cannon:
		_charge_orb.visible = _charging
		if _charging:
			var lvl: int = int(_cannon.call("charge_level"))
			_charge_orb.scale = Vector3.ONE * (0.7 + float(lvl) * 0.55)
