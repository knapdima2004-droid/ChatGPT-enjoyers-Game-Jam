extends Area2D
class_name ItemContainer

## Container with item (crate in storage)
## Opens with animation, shows item

@export var item_name: String = ""
@export var order_number: int = 0
@export var is_fake: bool = false

var was_opened: bool = false
var is_player_near: bool = false
var is_opening: bool = false

@onready var prompt_label: Label = $PromptLabel
@onready var visual: Sprite2D = $Visual
@onready var order_label: Label = $OrderLabel

func _ready() -> void:
	collision_layer = 16
	collision_mask = 1
	add_to_group("containers")
	
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	
	# Connect to wave pulse
	GameState.wave_pulse_triggered.connect(_on_wave_pulse)
	
	if order_label:
		order_label.visible = false
	if prompt_label:
		prompt_label.visible = false

func _on_body_entered(body: Node2D) -> void:
	if body is TopDownPlayer:
		is_player_near = true
		if not was_opened and not is_opening:
			prompt_label.text = "E — Open crate"
			prompt_label.visible = true

func _on_body_exited(body: Node2D) -> void:
	if body is TopDownPlayer:
		is_player_near = false
		prompt_label.visible = false

func interact(_player: TopDownPlayer) -> void:
	if was_opened or is_opening:
		return
	
	is_opening = true
	prompt_label.visible = false
	
	# === OPENING ANIMATION ===
	
	# 1. Crate shaking
	var shake_tween = create_tween()
	for i in 3:
		shake_tween.tween_property(visual, "position:x", visual.position.x + 3, 0.04)
		shake_tween.tween_property(visual, "position:x", visual.position.x - 3, 0.04)
	shake_tween.tween_property(visual, "position:x", visual.position.x, 0.02)
	
	await shake_tween.finished
	
	# 2. Crate "opens up"
	var open_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	open_tween.set_parallel(true)
	open_tween.tween_property(visual, "scale", visual.scale * 1.15, 0.25)
	open_tween.tween_property(visual, "modulate", Color(1.3, 1.3, 1, 1), 0.25)
	
	await open_tween.finished
	
	was_opened = true
	is_opening = false
	
	if is_fake:
		_open_fake()
	else:
		_open_real()

func _open_fake() -> void:
	# Fake container — red flash
	var tween = create_tween()
	tween.tween_property(visual, "modulate", Color(1, 0.3, 0.3, 0.9), 0.15)
	
	# Show "empty"
	order_label.text = "Empty..."
	order_label.add_theme_color_override("font_color", Color(1, 0.4, 0.4, 1))
	order_label.visible = true
	
	await get_tree().create_timer(1.5).timeout
	
	# Fade out
	var fade = create_tween()
	fade.set_parallel(true)
	fade.tween_property(visual, "modulate:a", 0.3, 0.5)
	fade.tween_property(order_label, "modulate:a", 0.0, 0.5)

func _open_real() -> void:
	# Real container — green flash + show item
	var tween = create_tween()
	tween.tween_property(visual, "modulate", Color(0.5, 1.2, 0.5, 1), 0.15)
	
	# Show item name (with possible glitch)
	var display_name = item_name
	if GameState.wave_state != GameState.WaveLevel.NORMAL and randf() > 0.5:
		display_name = _glitch_name(item_name)
	
	order_label.text = "✓ " + display_name
	order_label.add_theme_color_override("font_color", Color(0.3, 1, 0.3, 1))
	order_label.visible = true
	
	# Text float-up animation
	order_label.position.y += 15
	var text_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	text_tween.tween_property(order_label, "position:y", order_label.position.y - 15, 0.3)
	
	# Collect the item
	GameState.collect_item(item_name)
	
	await get_tree().create_timer(2.0).timeout
	
	# Crate stays open but fades
	var fade = create_tween()
	fade.tween_property(visual, "modulate:a", 0.4, 0.5)

func _glitch_name(name: String) -> String:
	var glitched = ""
	var glitch_chars = ["@", "!", "#", "?", "*", "0", "$", "%"]
	for c in name:
		if randf() > 0.6:
			glitched += glitch_chars.pick_random()
		else:
			glitched += c
	return glitched

func set_fake(fake: bool) -> void:
	is_fake = fake
	if fake:
		add_to_group("fake_containers")

## Reset container (for non-Euclidean door)
func reset_container() -> void:
	was_opened = false
	is_opening = false
	visual.modulate = Color(1, 1, 1, 1)
	visual.scale = Vector2(0.12, 0.12)
	order_label.visible = false
	order_label.modulate = Color(1, 1, 1, 1)
	prompt_label.visible = false

func _on_wave_pulse() -> void:
	if not was_opened and order_number > 0 and not is_fake:
		order_label.text = _roman(order_number)
		order_label.add_theme_color_override("font_color", Color(1, 1, 0.4, 1))
		order_label.visible = true
		
		await get_tree().create_timer(0.5).timeout
		if not was_opened:
			order_label.visible = false

func _roman(num: int) -> String:
	match num:
		1: return "I"
		2: return "II"
		3: return "III"
		4: return "IV"
		5: return "V"
		6: return "VI"
	return str(num)
