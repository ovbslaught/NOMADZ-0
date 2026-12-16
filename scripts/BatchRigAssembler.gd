@tool
extends SceneTree

const SCRIPTS_CORE_DIR = "res://scripts/core/"
const SCENES_CHAR_DIR = "res://scenes/characters/"
const MODELS_CHAR_DIR = "res://assets/models/characters/"

func _init() -> void:
print("[BUILDER] Scanning core entities for scene assembly...")
var dir := DirAccess.open(SCRIPTS_CORE_DIR)
if not dir:
t("[BUILDER] No core scripts directory found.")
uit(0)


if not DirAccess.dir_exists_absolute(SCENES_CHAR_DIR):
ES_CHAR_DIR)

dir.list_dir_begin()
var file_name = dir.get_next()

while file_name != "":
ot dir.current_is_dir() and file_name.ends_with(".gd"):
ame = file_name.get_basename()
SCRIPTS_CORE_DIR + file_name
e_path = SCENES_CHAR_DIR + base_name + ".tscn"
ot FileAccess.file_exists(out_scene_path):
erate_character_scene(script_res_path, base_name, out_scene_path)
ame = dir.get_next()

print("[BUILDER] Packaging sequence finished.")
quit(0)

func generate_character_scene(script_path: String, base_name: String, out_path: String) -> void:
var script_res = load(script_path)
var root := CharacterBody3D.new()
root.name = base_name.capitalize().replace(" ", "")
if script_res:
Attach Matching 3D Mesh if found
var matching_mesh_path = MODELS_CHAR_DIR + base_name + ".glb"
if FileAccess.file_exists(matching_mesh_path):
load(matching_mesh_path)
st = mesh_res.instantiate()
st.name = "Model"
st)
st.owner = root

# 2. Collision Capsule
var col := CollisionShape3D.new()
col.name = "CollisionShape3D"
var shape := CapsuleShape3D.new()
shape.radius = 0.5
shape.height = 1.8
col.shape = shape
col.position.y = 0.9
root.add_child(col)
col.owner = root

# 3. Third-Person Camera Rig
var spring_arm := SpringArm3D.new()
spring_arm.name = "SpringArm3D"
spring_arm.position.y = 1.5
spring_arm.spring_length = 3.5
spring_arm.add_excluded_object(root.get_rid())
root.add_child(spring_arm)
spring_arm.owner = root

var camera := Camera3D.new()
camera.name = "Camera3D"
camera.current = true
spring_arm.add_child(camera)
camera.owner = root

# 4. Pack and Save
var packed := PackedScene.new()
if packed.pack(root) == OK:
t("[BUILDER] -> SUCCESS: Created ", out_path)
