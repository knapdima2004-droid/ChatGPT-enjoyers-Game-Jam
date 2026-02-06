extends Node2D

## Engineer's basement — mini-tutorial
## Player explores the basement, interacts with radio/workbench
## Goal: understand that they need to go to storage for parts

var radio_checked: bool = false
var workbench_checked: bool = false
var door_unlocked: bool = false

var markers: Dictionary = {}

@onready var player: TopDownPlayer = $Player
@onready var dialogue_panel: PanelContainer = $UI/DialoguePanel
@onready var dialogue_text: Label = $UI/DialoguePanel/DialogueText
@onready var objective_panel: PanelContainer = $UI/ObjectivePanel
@onready var objective_label: Label = $UI/ObjectivePanel/ObjectiveLabel
@onready var hint_panel: PanelContainer = $UI/HintPanel
@onready var hint_label: Label = $UI/HintPanel/HintLabel

func _ready() -> void:
	dialogue_panel.visible = false
	
	# Map is large — increase speed and interaction radius
	player.speed = 400.0
	
	# Camera limits
	if player.has_node("Camera2D"):
		var cam = player.get_node("Camera2D")
		cam.rotation_degrees = 0.0
		cam.offset = Vector2.ZERO
		cam.limit_smoothed = true
		cam.limit_left = -1200
		cam.limit_top = -700
		cam.limit_right = 1500
		cam.limit_bottom = 800
	
	var interact_shape = player.get_node("InteractionArea/CollisionShape2D")
	if interact_shape and interact_shape.shape is CircleShape2D:
		interact_shape.shape.radius = 100.0
	
	# Connect interactive objects
	$Interactables/Radio.on_interact.connect(_on_radio_interact)
	$Interactables/Workbench.on_interact.connect(_on_workbench_interact)
	$Interactables/Door.on_interact.connect(_on_door_interact)
	
	# Add hint markers above objects
	_create_marker($Interactables/Radio, "radio", "♦ Radio", Color(0.3, 0.7, 1))
	_create_marker($Interactables/Workbench, "workbench", "♦ Workbench", Color(1, 0.9, 0.3))
	
	# UI appearance animation
	_animate_objective_in("Look around the basement")
	_animate_hint_in()

## === HINT MARKERS ===

func _create_marker(target: Node2D, id: String, text: String, color: Color) -> void:
	var marker = Label.new()
	marker.text = text
	marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	marker.position = Vector2(-70, -90)
	marker.size = Vector2(140, 40)
	marker.add_theme_font_size_override("font_size", 20)
	marker.add_theme_color_override("font_color", color)
	marker.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	marker.add_theme_constant_override("outline_size", 3)
	target.add_child(marker)
	markers[id] = marker
	
	# Pulsing animation
	_pulse_marker(marker, color)

func _pulse_marker(marker: Label, _color: Color) -> void:
	if not is_instance_valid(marker) or not marker.visible:
		return
	var tween = create_tween().set_loops(50)
	tween.tween_property(marker, "modulate", Color(1, 1, 1, 0.4), 0.8).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(marker, "modulate", Color(1, 1, 1, 1.0), 0.8).set_ease(Tween.EASE_IN_OUT)
	# Slight up-down swaying
	var tween2 = create_tween().set_loops(50)
	tween2.tween_property(marker, "position:y", marker.position.y - 5, 0.8).set_ease(Tween.EASE_IN_OUT)
	tween2.tween_property(marker, "position:y", marker.position.y + 5, 0.8).set_ease(Tween.EASE_IN_OUT)

func _remove_marker(id: String) -> void:
	if markers.has(id):
		var marker = markers[id]
		if is_instance_valid(marker):
			var tween = create_tween()
			tween.tween_property(marker, "modulate", Color(1, 1, 1, 0), 0.3)
			tween.tween_callback(marker.queue_free)
		markers.erase(id)

## === UI ANIMATIONS ===

func _animate_objective_in(text: String) -> void:
	objective_label.text = text
	objective_panel.modulate = Color(1, 1, 1, 0)
	objective_panel.position.y -= 10
	var tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.set_parallel(true)
	tween.tween_property(objective_panel, "modulate", Color(1, 1, 1, 1), 0.5)
	tween.tween_property(objective_panel, "position:y", objective_panel.position.y + 10, 0.5)

func _animate_hint_in() -> void:
	hint_panel.modulate = Color(1, 1, 1, 0)
	var tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_interval(1.0)
	tween.tween_property(hint_panel, "modulate", Color(1, 1, 1, 0.9), 0.8)
	# Smoothly hide hint after 6 seconds
	tween.tween_interval(6.0)
	tween.tween_property(hint_panel, "modulate", Color(1, 1, 1, 0), 1.0)

func set_objective(text: String) -> void:
	# Smooth objective change
	var tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(objective_panel, "modulate", Color(1, 1, 1, 0), 0.2)
	tween.tween_callback(func():
		objective_label.text = text
	)
	tween.tween_property(objective_panel, "modulate", Color(1, 1, 1, 1), 0.3)
	# Highlight when changing objective
	tween.tween_property(objective_panel, "modulate", Color(1.3, 1.2, 0.8, 1), 0.15)
	tween.tween_property(objective_panel, "modulate", Color(1, 1, 1, 1), 0.3)

## === DIALOGUES ===

func show_dialogue(text: String, duration: float = 0.0) -> void:
	dialogue_text.text = text
	dialogue_panel.visible = true
	dialogue_panel.modulate = Color(1, 1, 1, 0)
	player.is_active = false
	
	var tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(dialogue_panel, "modulate", Color(1, 1, 1, 1), 0.25)
	
	if duration > 0:
		await get_tree().create_timer(duration).timeout
		hide_dialogue()

func hide_dialogue() -> void:
	var tween = create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(dialogue_panel, "modulate", Color(1, 1, 1, 0), 0.15)
	tween.tween_callback(func():
		dialogue_panel.visible = false
		player.is_active = true
	)

## === INPUT ===

func _input(event: InputEvent) -> void:
	if dialogue_panel.visible and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		if door_unlocked and radio_checked and workbench_checked:
			hide_dialogue()
			get_viewport().set_input_as_handled()
			await get_tree().create_timer(0.2).timeout
			go_to_storage()
			return
		hide_dialogue()
		get_viewport().set_input_as_handled()

## === INTERACTIONS ===

func _on_radio_interact(_player: TopDownPlayer) -> void:
	radio_checked = true
	_remove_marker("radio")
	show_dialogue("Radio: '...explosion at the military base... waves spreading...\ndo not trust your senses... I repeat...'")
	check_progress()

func _on_workbench_interact(_player: TopDownPlayer) -> void:
	workbench_checked = true
	_remove_marker("workbench")
	show_dialogue("Workbench. A wave suppression device can be built here.\nBut I need the parts...")
	check_progress()

func _on_door_interact(_player: TopDownPlayer) -> void:
	if not door_unlocked:
		if radio_checked and workbench_checked:
			door_unlocked = true
			show_dialogue("I need to go to the storage for device parts.\nBe careful — beyond the door, waves may affect perception.\n\n[Press E to exit]")
			set_objective("Go to the storage")
			_remove_marker("door")
		else:
			show_dialogue("First, look around the basement.\nCheck the radio and the workbench.")
	else:
		go_to_storage()

func check_progress() -> void:
	if radio_checked and workbench_checked:
		set_objective("Go to the door — exit to storage")
		# Show door marker
		_create_marker($Interactables/Door, "door", "♦ Exit", Color(0.2, 1, 0.2))

func go_to_storage() -> void:
	GameState.set_chapter(GameState.Chapter.STORAGE)
	SceneManager.change_scene("res://scenes/levels/storage.tscn")
