extends VBoxContainer

const CosmicLLMClient := preload("res://scripts/cosmic_key/LLMClient.gd")

@onready var prompt_box: TextEdit = $PromptBox
@onready var send_button: Button = $SendButton
@onready var output_box: TextEdit = $OutputBox

var llm_client: Node

func _ready() -> void:
    output_box.readonly = true
    llm_client = CosmicLLMClient.new()
    add_child(llm_client)
    send_button.pressed.connect(_on_send_pressed)

func _on_send_pressed() -> void:
    var prompt := prompt_box.text.strip_edges()
    if prompt.is_empty():
        return
    output_box.text += "\n[You]\n" + prompt + "\n"
    output_box.text += "[LLM]\n...thinking...\n"
    llm_client.complete(prompt, func(reply: String) -> void:
        # replace last placeholder with real reply
        output_box.text = output_box.text.rsplit("[LLM]\n", false, 1)[0] + "[LLM]\n" + reply + "\n"
        output_box.scroll_vertical = output_box.get_line_count()
    )
