extends Node3D
# Mercenary Astronaut locomotion (Brett's spaceman): Mixamo Idle/Walk/Run FBXs
# already in the project, wired at runtime onto Model/Astronaut/Skeleton3D.
# Non-skeleton tracks are dropped; clips loop; speed picks the clip.
const CLIPS := {
	"Idle": "res://assets/roster/mercenary_astronaut/animations/astronaut_MixamoIdle.fbx",
	"Walk": "res://assets/roster/mercenary_astronaut/animations/astronaut_MixamoWalk.fbx",
	"Run": "res://assets/roster/mercenary_astronaut/animations/astronaut_MixamoRunning.fbx",
}
var _ap: AnimationPlayer
var _body: CharacterBody3D
var _cur := ""

func _ready() -> void:
	_body = get_parent() as CharacterBody3D
	var astro: Node = get_node_or_null("../Model/Astronaut")
	if astro == null:
		return
	_ap = AnimationPlayer.new()
	_ap.name = "AnimationPlayer"
	astro.add_child(_ap)
	var lib := AnimationLibrary.new()
	for clip_name in CLIPS:
		var ps: PackedScene = load(CLIPS[clip_name])
		if ps == null:
			continue
		var inst: Node = ps.instantiate()
		var src: AnimationPlayer = inst.get_node_or_null("AnimationPlayer")
		if src and src.get_animation_list().size() > 0:
			var an: Animation = src.get_animation(src.get_animation_list()[0]).duplicate()
			for i in range(an.get_track_count() - 1, -1, -1):
				if not String(an.track_get_path(i)).begins_with("Skeleton3D"):
					an.remove_track(i)
			an.loop_mode = Animation.LOOP_LINEAR
			lib.add_animation(clip_name, an)
		inst.free()
	_ap.add_animation_library("", lib)
	_play("Idle")

func _play(n: String) -> void:
	if _ap and _cur != n and _ap.has_animation(n):
		_cur = n
		_ap.play(n, 0.18)

func _process(_d: float) -> void:
	if not _body:
		return
	var walk_v = _body.get("walk_speed")
	var run_v = _body.get("run_speed")
	var walk_spd := float(walk_v) if walk_v != null else 9.0
	var run_spd := float(run_v) if run_v != null else 20.0
	var run_at := (walk_spd + run_spd) * 0.5
	var s := Vector2(_body.velocity.x, _body.velocity.z).length()
	if s < 0.4:
		_play("Idle")
	elif s < run_at:
		_play("Walk")
	else:
		_play("Run")
