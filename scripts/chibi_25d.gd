extends Node
## Island-only 2.5D chibi treatment (Dec 14 2026). NOMADZ-0 real-world
## characters stay full size; only the *_chibi25d scenes carry this.
## Shorter/wider proportions are in each scene's model_base_scale;
## this adds the big-head read by scaling the head bone after animation.

var skel: Skeleton3D
var head := -1

func _ready() -> void:
	process_priority = 200
	call_deferred("_find")

func _find() -> void:
	var model := get_parent().get_node_or_null("Model")
	if model == null:
		return
	for n in model.find_children("*", "Skeleton3D", true, false):
		skel = n as Skeleton3D
		break
	if skel:
		for i in skel.get_bone_count():
			var b := skel.get_bone_name(i).to_lower()
			if b.ends_with("head") or b == "head":
				head = i
				break

func _process(_d: float) -> void:
	if skel and head >= 0:
		skel.set_bone_pose_scale(head, Vector3(1.35, 1.35, 1.35))
