extends Node3D
## One-world merger glue (2026-12-16, Brett: all scenes merged safely
## into one scene, not pick-one). Minimal glue only: loads the existing
## project scenes as regions of norfolk_graybox.tscn at real offsets and
## strips duplicate players / cameras / lights / skies in the merged
## instance only. Original scene files are untouched and preserved.
## No new assets, no generated textures, no fake color added here.
##
## Already in this scene at origin: Norfolk GIS tile (10287x5502 m,
## proven to contain Ocean View and Naval Base building centroids, so
## the district DEM tiles are NOT stacked again), ocean, underground,
## NPCs, the one player (coat guy), one camera, one sky
## (Brett's deep-dark-space-with-stars EXR panorama, set in the .tscn).
##
## Blocked pieces, kept on disk, not faked:
## - random_metroidvania / spiral_descent / spiral chibi: cabinet games,
##   not levels. Their scripts spawn their own player+camera+environment
##   and lock global z=0 (metroidvania) / are Node2D (spiral), so wiring
##   a cabinet interaction needs its own proven pass.
## - vehicles_test: nomadz_vehicle.gd has no possession lock, every
##   vehicle pilots on one input. Parked real props only below.
## - soundtrack: D-Pad next/prev/pause conflicts with D-Pad movement.
## - arcade_city: duplicate island variant plus buildings Brett turned
##   off the island; sci_fi_district also teleports $Player.
## - skeleton / clip_voxel_test / game_cooper test room: placeholder
##   capsule ship, test wall, CSG test floor. Cooper is a second full
##   player controller stack, not stacked on the one player.
## - planetoid_gravity.gd: takes over $Player physics for the whole
##   scene, so the planetoid spheres/pads merge without that script.
## - volumetric nebula / space nursery: .blend files, not proven
##   Godot-ready. The EXR panorama is the proven sky.
## - Texture/google-photos-gamedev: not guessed onto materials here;
##   wiring waits on the texture reference map.

func _ready() -> void:
	_region_arcade_island()
	_region_vehicles()
	_region_spaceship()
	_region_simple("res://low_orbit.tscn", Vector3(0, 350, -1000), [])
	_region_simple("res://deep_space.tscn", Vector3(0, 700, -2200), ["RustProphet"])
	_region_planetoids()
	_report_player_bones()
	print("ONE_WORLD merge done regions=", get_child_count())

func _load(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("ONE_WORLD BLOCKED missing scene %s" % path)
		return null
	var ps := ResourceLoader.load(path) as PackedScene
	if ps == null:
		push_warning("ONE_WORLD BLOCKED load failed %s" % path)
		return null
	return ps.instantiate() as Node3D

func _strip_dupes(root: Node) -> int:
	# Duplicate skies, suns and cameras out of the merged instance only.
	var doomed: Array = []
	for n in root.find_children("*", "", true, false):
		if n is WorldEnvironment or n is DirectionalLight3D or n is Camera3D:
			doomed.append(n)
	for n in doomed:
		if is_instance_valid(n):
			n.free()
	return doomed.size()

func _free_named(root: Node, names: Array) -> void:
	for nm in names:
		var n := root.find_child(nm, true, false)
		if n:
			n.free()

func _region_arcade_island() -> void:
	var r := _load("res://arcade_island.tscn")
	if r == null:
		return
	_free_named(r, ["Player"])  # uncolored astronaut: one player only
	_strip_dupes(r)
	r.position = Vector3(600, 0, -4200)  # out in the ocean, north of Norfolk
	add_child(r)
	# Starter island script builds a procedural "DeepSpace" node (sphere
	# near-stars, pink RedWorld, Moon). Brett's sky is the EXR only.
	_free_named(r, ["DeepSpace"])
	_strip_dupes(r)
	print("ONE_WORLD arcade_island at ", r.position, " children=", r.get_child_count())

func _region_vehicles() -> void:
	var r := _load("res://vehicles.tscn")
	if r == null:
		return
	_strip_dupes(r)
	r.position = Vector3(40, 4, -260)  # parked inside Norfolk, near spawn
	add_child(r)
	# Keep the real files only: BattleSpaceship.obj crashed ship and
	# meka.glb mech (plus their colliders). The script's own labeled
	# placeholder hover bikes/board, ground plane and labels come out.
	var props := r.get_node_or_null("Props")
	var kept: Array = []
	if props:
		for c in props.get_children():
			if str(c.name) in ["CrashedShip", "MechSuit"] or c is StaticBody3D:
				kept.append(c.name)
			else:
				c.free()
	print("ONE_WORLD vehicles parked at ", r.position, " kept=", kept)

func _region_spaceship() -> void:
	var r := _load("res://stages/game_spaceship.tscn")
	if r == null:
		return
	var ship := r.get_node_or_null("Actors/Spaceship") as Node3D
	if ship == null:
		print("ONE_WORLD BLOCKED spaceship node missing")
		r.free()
		return
	# Real ship piece only; CSG test room and scale-reference player stay
	# in the original file. Script/camera off: parked, no piloting bug.
	var actors := r.get_node_or_null("Actors")
	if actors != null:
		r.remove_child(actors)
	if ship.get_parent() != null:
		ship.get_parent().remove_child(ship)
	_free_named(ship, ["ShipCamera"])
	ship.set_script(null)
	ship.position = Vector3(75, 4, -320)
	add_child(ship)
	r.free()
	print("ONE_WORLD spaceship parked at ", ship.position)

func _region_simple(path: String, at: Vector3, drop: Array) -> void:
	var r := _load(path)
	if r == null:
		return
	_strip_dupes(r)
	r.position = at
	add_child(r)
	_free_named(r, drop)  # e.g. unpicked procedural RustProphet ship
	_strip_dupes(r)  # script-built star_sky environment out
	print("ONE_WORLD ", path, " at ", at, " children=", r.get_child_count())

func _region_planetoids() -> void:
	var r := _load("res://stages/planetoids.tscn")
	if r == null:
		return
	r.set_script(null)  # gravity script would take over the one player
	_free_named(r, ["Player"])
	_strip_dupes(r)
	r.position = Vector3(900, 450, -4200)  # above / beyond Arcade Island
	add_child(r)
	print("ONE_WORLD planetoids at ", r.position, " children=", r.get_child_count())

func _report_player_bones() -> void:
	# Proof line for facing: coat-guy skeleton rest positions in Godot.
	var player := get_parent().get_node_or_null("Player")
	if player == null:
		return
	for n in player.find_children("*", "Skeleton3D", true, false):
		var sk := n as Skeleton3D
		var shown := 0
		for i in sk.get_bone_count():
			var bn := sk.get_bone_name(i)
			if ("master_eye" in bn or "DEF-spine" == bn or "DEF-toe" in bn) and shown < 6:
				print("ONE_WORLD bone ", bn, " rest=", sk.get_bone_global_rest(i).origin)
				shown += 1
		print("ONE_WORLD skeleton bones=", sk.get_bone_count())
