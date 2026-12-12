extends CharacterBody3D
## Synapse owns WHAT state (Idle/Wander). Beehave owns HOW (movement leaf).
## One driver each - they never both move the body.
var brain: SynapseSequenceState
var _t := 0.0
func _ready() -> void:
    brain = SynapseSequenceState.new(&"npc", [SynapseState.new(&"Idle"), SynapseState.new(&"Wander")])
    brain.enter()
    if has_node("/root/Console"):
        get_node("/root/Console").add_command("ai_state", func() -> void: print("AI state: ", current_state()), 0, 0, "Print test NPC Synapse state.")
func current_state() -> StringName:
    return brain.selected_state.name if brain else &"Idle"
func _physics_process(delta: float) -> void:
    _t += delta
    if _t >= 3.0:
        _t = 0.0
        brain.advance()
