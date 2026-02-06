extends Area2D
class_name Interactable

## Base interactive object

@export var interaction_text: String = "Press E"
@export var one_time: bool = true

var was_interacted: bool = false
var is_player_near: bool = false
var prompt_label: Label = null

signal on_interact(player: TopDownPlayer)

func _ready() -> void:
	collision_layer = 16
	collision_mask = 1
	
	# Create prompt
	prompt_label = Label.new()
	prompt_label.text = interaction_text
	prompt_label.position = Vector2(-50, -50)
	prompt_label.visible = false
	prompt_label.add_theme_font_size_override("font_size", 12)
	prompt_label.add_theme_color_override("font_outline_color", Color.BLACK)
	prompt_label.add_theme_constant_override("outline_size", 2)
	add_child(prompt_label)
	
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(body: Node2D) -> void:
	if body is TopDownPlayer:
		is_player_near = true
		if not was_interacted or not one_time:
			prompt_label.visible = true

func _on_body_exited(body: Node2D) -> void:
	if body is TopDownPlayer:
		is_player_near = false
		prompt_label.visible = false

func interact(player: TopDownPlayer) -> void:
	if one_time and was_interacted:
		return
	
	was_interacted = true
	prompt_label.visible = false
	on_interact.emit(player)
