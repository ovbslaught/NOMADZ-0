extends SceneTree
func _init():
    print("--- RUST GDEXTENSION VERIFY START ---")
    var exists = ClassDB.class_exists("Player")
    print("ClassDB.class_exists('Player'): ", exists)
    if exists:
        var inst = ClassDB.instantiate("Player")
        print("Instantiated Rust Player node: ", inst)
        if inst:
            inst.free()
    print("--- RUST GDEXTENSION VERIFY END ---")
    quit(0 if exists else 1)
