extends Node2D

## Return to basement — device assembly
## Auto-assembly: single E press — automatic sequence

var assembly_started: bool = false
var assembly_complete: bool = false
var assembly_in_progress: bool = false
var cutscene_playing: bool = false

var part_names: Array[String] = ["Coil", "Capacitor", "CopperWire", "BatteryCell", "ShieldPlate", "CircuitBoard"]
var part_names_ru: Dictionary = {
	"Coil": "Coil",
	"Capacitor": "Capacitor",
	"CopperWire": "Copper Wire",
	"BatteryCell": "Battery Cell",
	"ShieldPlate": "Shield Plate",
	"CircuitBoard": "Circuit Board"
}

@onready var player: TopDownPlayer = $Player
@onready var dialogue_panel: PanelContainer = $UI/DialoguePanel
@onready var dialogue_text: Label = $UI/DialoguePanel/DialogueText
@onready var objective_panel: PanelContainer = $UI/ObjectivePanel
@onready var objective_label: Label = $UI/ObjectivePanel/ObjectiveLabel
@onready var progress_panel: PanelContainer = $UI/ProgressPanel
@onready var progress_label: Label = $UI/ProgressPanel/ProgressLabel
@onready var assembly_sprite: Sprite2D = $AssemblySprite

# Cutscene
@onready var cutscene_layer: CanvasLayer = $CutsceneLayer
@onready var video_player: VideoStreamPlayer = $CutsceneLayer/VideoPlayer
@onready var subtitle_label: Label = $CutsceneLayer/SubtitleLabel

func _ready() -> void:
	GameState.set_chapter(GameState.Chapter.BASEMENT_ASSEMBLY)
	dialogue_panel.visible = false
	cutscene_layer.visible = false
	
	# === CAMERA RESET (may have remained rotated after warehouse) ===
	if player.has_node("Camera2D"):
		var cam = player.get_node("Camera2D")
		cam.rotation_degrees = 0.0
		cam.offset = Vector2.ZERO
		# Camera limits so it doesn't go outside the map
		cam.limit_smoothed = true
		cam.limit_left = -1200
		cam.limit_top = -700
		cam.limit_right = 1500
		cam.limit_bottom = 800
	
	# Reset inversion (in case it remained from warehouse)
	player.controls_inverted = false
	
	player.speed = 400.0
	var interact_shape = player.get_node("InteractionArea/CollisionShape2D")
	if interact_shape and interact_shape.shape is CircleShape2D:
		interact_shape.shape.radius = 100.0
	
	progress_label.text = "Parts: 0/6"
	
	if assembly_sprite:
		assembly_sprite.visible = false
	
	# Connect workbench and door
	$Interactables/Workbench.on_interact.connect(_on_workbench_interact)
	$Interactables/Door.on_interact.connect(_on_door_interact)
	
	# Connect video completion
	video_player.finished.connect(_on_cutscene_finished)
	
	# Initial dialogue
	_animate_objective_in("Build the device at the workbench")
	
	var verified_text = "You're back. Inventory has stabilized:\n\n"
	for item in part_names:
		if GameState.has_item(item):
			verified_text += "  ✓ " + part_names_ru[item] + "\n"
		else:
			verified_text += "  ✗ " + part_names_ru[item] + " — MISSING\n"
	verified_text += "\nApproach the workbench and press E to start assembly."
	show_dialogue(verified_text)

## === UI ANIMATIONS ===

func _animate_objective_in(text: String) -> void:
	objective_label.text = text
	objective_panel.modulate = Color(1, 1, 1, 0)
	var tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(objective_panel, "modulate", Color(1, 1, 1, 1), 0.5)

func set_objective(text: String) -> void:
	var tween = create_tween().set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(objective_panel, "modulate", Color(1, 1, 1, 0), 0.2)
	tween.tween_callback(func():
		objective_label.text = text
	)
	tween.tween_property(objective_panel, "modulate", Color(1, 1, 1, 1), 0.3)

## === CUTSCENE ===

func play_assembly_cutscene() -> void:
	cutscene_playing = true
	player.is_active = false
	dialogue_panel.visible = false
	
	cutscene_layer.visible = true
	subtitle_label.text = "Device assembled. Wave suppression unit is ready.\nNow I need to reach the military base."
	
	video_player.play()

func _on_cutscene_finished() -> void:
	if not cutscene_playing:
		return
	_end_cutscene()

func _end_cutscene() -> void:
	cutscene_playing = false
	
	# CanvasLayer doesn't have modulate — animate child elements
	var tween = create_tween().set_parallel(true)
	tween.tween_property(video_player, "modulate", Color(1, 1, 1, 0), 0.5)
	tween.tween_property(subtitle_label, "modulate", Color(1, 1, 1, 0), 0.5)
	
	tween.chain().tween_callback(func():
		cutscene_layer.visible = false
		video_player.modulate = Color(1, 1, 1, 1)
		subtitle_label.modulate = Color(1, 1, 1, 1)
		video_player.stop()
		
		player.is_active = false
		set_objective("Go to the door — exit to the city")
		show_dialogue("Device ready! Press Q to activate.\nCharge is limited — use it wisely!\n\nReach the military base and shut down the retransmitter.")
	)

## === AUTOMATIC ASSEMBLY ===

func _on_workbench_interact(_player_ref: TopDownPlayer) -> void:
	if assembly_complete:
		show_dialogue("Device already assembled! Go to the door.")
		return
	
	if assembly_in_progress:
		return
	
	# Single E press — start full auto-assembly
	assembly_started = true
	assembly_in_progress = true
	player.is_active = false
	
	set_objective("Assembling device...")
	
	# Show assembly sprite next to workbench (player remains visible!)
	if assembly_sprite:
		assembly_sprite.visible = true
		assembly_sprite.position = $Interactables/Workbench.position + Vector2(0, -30)
	
	# Start sequential auto-assembly
	_auto_assemble_sequence()

func _auto_assemble_sequence() -> void:
	for i in part_names.size():
		var part = part_names[i]
		var part_ru = part_names_ru[part]
		
		# Update progress
		progress_label.text = "Parts: " + str(i + 1) + "/6"
		
		# Visual effect on progress panel
		var glow = create_tween()
		glow.tween_property(progress_panel, "modulate", Color(1.3, 1.5, 1.3, 1), 0.15)
		glow.tween_property(progress_panel, "modulate", Color(1, 1, 1, 1), 0.2)
		
		# Flash on assembly sprite
		if assembly_sprite:
			var flash = create_tween()
			flash.tween_property(assembly_sprite, "modulate", Color(1.5, 1.5, 1, 1), 0.1)
			flash.tween_property(assembly_sprite, "modulate", Color(1, 1, 1, 1), 0.2)
		
		# Show installation text (without blocking — just update)
		objective_label.text = "Installing: " + part_ru + "..."
		
		# Wait before next part
		await get_tree().create_timer(0.8).timeout
	
	# All parts installed
	_finish_assembly()

func _finish_assembly() -> void:
	assembly_complete = true
	assembly_in_progress = false
	GameState.device_assembled = true
	GameState.device_charge = GameState.device_max_charge
	
	if assembly_sprite:
		# Final flash
		var final_flash = create_tween()
		final_flash.tween_property(assembly_sprite, "modulate", Color(2, 2, 1.5, 1), 0.3)
		final_flash.tween_property(assembly_sprite, "modulate", Color(1, 1, 1, 0), 0.5)
		final_flash.tween_callback(func():
			assembly_sprite.visible = false
		)
	
	progress_label.text = "Parts: 6/6 ✓"
	
	if has_node("Interactables/Door"):
		$Interactables/Door.one_time = false
	
	# Short pause before cutscene
	await get_tree().create_timer(0.5).timeout
	play_assembly_cutscene()

func _on_door_interact(_player_ref: TopDownPlayer) -> void:
	if assembly_complete:
		go_to_city()
	else:
		show_dialogue("First, build the device at the workbench.")

## === DIALOGUES ===

func show_dialogue(text: String) -> void:
	dialogue_text.text = text
	dialogue_panel.visible = true
	dialogue_panel.modulate = Color(1, 1, 1, 0)
	player.is_active = false
	
	var tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(dialogue_panel, "modulate", Color(1, 1, 1, 1), 0.25)

func hide_dialogue() -> void:
	var tween = create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(dialogue_panel, "modulate", Color(1, 1, 1, 0), 0.15)
	tween.tween_callback(func():
		dialogue_panel.visible = false
		if not assembly_in_progress:
			player.is_active = true
	)

func _input(event: InputEvent) -> void:
	# Skip cutscene
	if cutscene_playing and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		get_viewport().set_input_as_handled()
		_end_cutscene()
		return
	
	# Close dialogue
	if dialogue_panel.visible and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		hide_dialogue()
		get_viewport().set_input_as_handled()

func go_to_city() -> void:
	GameState.set_chapter(GameState.Chapter.CITY)
	SceneManager.change_scene_glitch("res://scenes/levels/city.tscn")
