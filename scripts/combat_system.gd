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
var _swing_pivot: Node3D
var _swing_t: float = 0.0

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
	if _blade == null:
		return
	var core := MeshInstance3D.new()
	var pm := PrismMesh.new(); pm.size = Vector3(0.06, 1.45, 0.16)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.15, 0.95, 1.0)
	m.emission_enabled = true; m.emission = Color(0.25, 0.95, 1.0); m.emission_energy_multiplier = 3.0
	pm.material = m; core.mesh = pm
	core.rotation_degrees = Vector3(-90, 0, 0); core.position = Vector3(0, 0, -0.78)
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
	_cannon.add_child(_cannon_rig)

func current_weapon_name() -> String:
	return WEAPON_NAMES[clampi(weapon_mode, 0, WEAPON_NAMES.size() - 1)]

func cycle_weapon(step: int = 1) -> int:
	return set_weapon_mode((weapon_mode + step) % WEAPON_NAMES.size())

func set_weapon_mode(mode: int) -> int:
	weapon_mode = clampi(mode, 0, WEAPON_NAMES.size() - 1)
	_sword_rig.visible = (weapon_mode == WeaponMode.SWORD)
	_gun_rig.visible = (weapon_mode == WeaponMode.GUN)
	var vis_node: Node3D = null
	if weapon_mode == WeaponMode.SWORD:
		vis_node = _sword_rig
	elif weapon_mode == WeaponMode.GUN:
		vis_node = _gun_rig
	if _gear and _gear.has_method("trigger_digitize_fx"):
		_gear.call("trigger_digitize_fx", current_weapon_name(), vis_node)
	weapon_changed.emit(weapon_mode, current_weapon_name())
	return weapon_mode

func trigger_light_attack() -> bool:
	if _attack_cool > 0.0:
		return false
	match weapon_mode:
		WeaponMode.MELEE:
			return _do_beatemup_strike(false)
		WeaponMode.PROTON_BLADE:
			if _blade and _blade.has_method("swing"):
				if bool(_blade.call("swing")):
					_attack_cool = 0.32
					_forward_lunge(5.0)
					_spawn_arc_vfx(Color(0.2, 0.95, 1.0), 2.5)
					return true
			return _do_beatemup_strike(false)
		WeaponMode.SWORD:
			return _do_sword_slash()
		WeaponMode.GUN:
			return fire_blaster()
		WeaponMode.ARM_CANNON:
			return fire_blaster() # quick shot on tap
	return false

func trigger_heavy_attack() -> bool:
	if _attack_cool > 0.0:
		return false
	match weapon_mode:
		WeaponMode.GUN:
			return _fire_plasma_cannon_burst()
		WeaponMode.ARM_CANNON:
			return _fire_plasma_cannon_burst()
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
		combo_changed.emit(maxi(1, combo_step + 1), String(target.name), dealt)

func _spawn_arc_vfx(col: Color, radius: float) -> void:
	if _player == null or get_tree().current_scene == null:
		return
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.55; tm.outer_radius = radius * 0.72
	tm.rings = 18; tm.ring_segments = 6
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col, 0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.material = m; mi.mesh = tm
	get_tree().current_scene.add_child(mi)
	mi.global_position = _player.global_position + _facing_dir() * 0.8 + Vector3(0, 0.2, 0)
	mi.rotation.x = randf_range(-0.35, 0.35)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 1.45, 0.16)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.16)
	tw.tween_callback(mi.queue_free)

func _process(delta: float) -> void:
	_attack_cool = maxf(0.0, _attack_cool - delta)
	_gun_cool = maxf(0.0, _gun_cool - delta)
	if _combo_reset_t > 0.0:
		_combo_reset_t -= delta
		if _combo_reset_t <= 0.0:
			combo_step = 0
	if _swing_t > 0.0:
		_swing_t = maxf(0.0, _swing_t - delta)
		_swing_pivot.rotation.y = lerpf(-1.6, 1.4, 1.0 - _swing_t / 0.24)
	else:
		_swing_pivot.rotation.y = lerpf(_swing_pivot.rotation.y, 0.0, minf(1.0, delta * 14.0))
	if _cannon_rig:
		_cannon_rig.visible = _charging or (weapon_mode == WeaponMode.ARM_CANNON)
