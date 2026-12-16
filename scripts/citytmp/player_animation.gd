extends Node3D
# Coat guy locomotion: idle / walk / run from the rig's own clips, by body speed.
var _ap: AnimationPlayer
var _body: CharacterBody3D
var _cur := ""

func _ready() -> void:
    _body = get_parent() as CharacterBody3D
    _ap = get_node_or_null("../Model/CyberpunkSkin/AnimationPlayer")
    if _ap:
        for n in ["Hard stand", "Walk (1_24)", "Run (1_18)"]:
            if _ap.has_animation(n):
                _ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
        _play("Hard stand")

func _play(n: String) -> void:
    if _ap and _cur != n and _ap.has_animation(n):
        _cur = n
        _ap.play(n, 0.18)

func _process(_d: float) -> void:
    if not _body: return
    var s := Vector2(_body.velocity.x, _body.velocity.z).length()
    if s < 0.4: _play("Hard stand")
    elif s < 6.0: _play("Walk (1_24)")
    else: _play("Run (1_18)")
