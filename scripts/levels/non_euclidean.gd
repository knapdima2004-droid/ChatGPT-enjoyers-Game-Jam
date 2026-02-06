extends Node2D

## Non-Euclidean geometry
## Loop room: exit through door → entrance from ceiling
## Infinite corridor: going forward endlessly; solution — go backward

enum RoomState { LOOP_ROOM, INFINITE_CORRIDOR, EXIT }

var current_state: RoomState = RoomState.LOOP_ROOM
var loop_count: int = 0
var corridor_attempts: int = 0
var went_backward: bool = false
var loop_hint_shown: bool = false
var corridor_hint_shown: bool = false
var _pending_military: bool = false

@onready var player: TopDownPlayer = $Player
@onready var dialogue_panel: Panel = $UI/DialoguePanel
@onready var dialogue_text: Label = $UI/DialoguePanel/DialogueText
@onready var objective_label: Label = $UI/ObjectiveLabel
@onready var glitch_overlay: ColorRect = $UI/GlitchOverlay
@onready var device_label: Label = $UI/DeviceLabel

## Loop room
@onready var room_group: Node2D = $LoopRoom
@onready var door_trigger: Area2D = $LoopRoom/DoorTrigger
@onready var ceiling_spawn: Marker2D = $LoopRoom/CeilingSpawn

## Infinite corridor
@onready var corridor_group: Node2D = $InfiniteCorridor
@onready var corridor_end: Area2D = $InfiniteCorridor/CorridorEnd
@onready var corridor_start: Area2D = $InfiniteCorridor/CorridorStart
@onready var corridor_back: Area2D = $InfiniteCorridor/CorridorBack

func _ready() -> void:
	GameState.set_wave(GameState.WaveLevel.WAVE_HIGH)
	
	# Map is large — increase speed and interaction radius
	player.speed = 400.0
	var interact_shape = player.get_node("InteractionArea/CollisionShape2D")
	if interact_shape and interact_shape.shape is CircleShape2D:
		interact_shape.shape.radius = 100.0
	
	dialogue_panel.visible = false
	glitch_overlay.color = Color(0, 0, 0, 0)
	
	# Hide corridor
	corridor_group.visible = false
	corridor_group.process_mode = Node.PROCESS_MODE_DISABLED
	
	objective_label.text = "Find the exit"
	update_device_label()
	
	# Connect triggers
	door_trigger.body_entered.connect(_on_door_entered)
	corridor_end.body_entered.connect(_on_corridor_end)
	corridor_back.body_entered.connect(_on_corridor_back)
	
	show_dialogue("Something is wrong with this place...\nSpace behaves strangely.\nFind the exit!")

func _process(_delta: float) -> void:
	# Constant glitch
	if randi() % 30 == 0:
		glitch_overlay.color = Color(randf() * 0.5, 0, randf() * 0.4, 0.25)
	else:
		glitch_overlay.color.a = lerp(glitch_overlay.color.a, 0.0, 0.1)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("use_device") and GameState.device_assembled:
		use_device()
	
	if dialogue_panel.visible and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		hide_dialogue()
		get_viewport().set_input_as_handled()
		if _pending_military:
			_pending_military = false
			go_to_military_base()
		return

func use_device() -> void:
	if GameState.device_charge <= 0:
		show_dialogue("Device is discharged!")
		return
	
	GameState.use_device_charge(10.0)
	update_device_label()
	
	# Hint
	if current_state == RoomState.LOOP_ROOM:
		show_dialogue("[Device] Anomaly: spatial loop.\nExiting through the door brings you back here.\nNeed to find another way...")
		if loop_count >= 2:
			show_dialogue("[Device] Hint: try using the device near the door.\nIt might stabilize the loop.")
	elif current_state == RoomState.INFINITE_CORRIDOR:
		show_dialogue("[Device] Anomaly: infinite corridor.\nForward movement is looped.\nTry... the opposite direction?")

## === LOOP ROOM ===

func _on_door_entered(body: Node2D) -> void:
	if not body is TopDownPlayer:
		return
	if current_state != RoomState.LOOP_ROOM:
		return
	
	loop_count += 1
	
	if loop_count <= 3:
		# Teleport "from the ceiling"
		teleport_from_ceiling()
	elif loop_count >= 7:
		# Emergency exit — space is unstable, breaking apart
		show_dialogue("Space is too unstable...\nThe loop is breaking apart!")
		await get_tree().create_timer(1.0).timeout
		switch_to_corridor()
	else:
		# After 3 attempts — transition to corridor if device is available
		if GameState.device_active or GameState.device_charge > 0:
			switch_to_corridor()
		else:
			teleport_from_ceiling()
			if not loop_hint_shown:
				loop_hint_shown = true
				show_dialogue("This door keeps bringing you back...\nMaybe the device (Q) can help?\n(Or keep going — the loop is unstable)")

func teleport_from_ceiling() -> void:
	# Visual effect
	var flash = create_tween()
	flash.tween_property(glitch_overlay, "color", Color(0, 0, 0, 1), 0.15)
	flash.tween_callback(func():
		player.global_position = ceiling_spawn.global_position
		player.velocity = Vector2.ZERO
	)
	flash.tween_property(glitch_overlay, "color", Color(0, 0, 0, 0), 0.3)
	
	if loop_count == 1:
		await flash.finished
		show_dialogue("What?! I'm back here again... But I went through the door!")
	elif loop_count == 2:
		await flash.finished
		show_dialogue("Again... Space is looped.")
	elif loop_count == 3:
		await flash.finished
		show_dialogue("The door doesn't work normally.\nMaybe the device can stabilize the anomaly?")

func switch_to_corridor() -> void:
	# Visual transition
	var flash = create_tween()
	flash.tween_property(glitch_overlay, "color", Color(0.5, 0, 0.5, 1), 0.3)
	flash.tween_callback(func():
		current_state = RoomState.INFINITE_CORRIDOR
		room_group.visible = false
		room_group.process_mode = Node.PROCESS_MODE_DISABLED
		corridor_group.visible = true
		corridor_group.process_mode = Node.PROCESS_MODE_INHERIT
		player.global_position = Vector2(-800, 500)
	)
	flash.tween_property(glitch_overlay, "color", Color(0, 0, 0, 0), 0.5)
	
	await flash.finished
	
	objective_label.text = "Cross the corridor"
	show_dialogue("New space... An infinite corridor.\nNeed to find the exit.")

## === INFINITE CORRIDOR ===

func _on_corridor_end(body: Node2D) -> void:
	if not body is TopDownPlayer:
		return
	if current_state != RoomState.INFINITE_CORRIDOR:
		return
	
	corridor_attempts += 1
	
	# Loop — teleport to start
	player.global_position = Vector2(-800, 500)
	
	if corridor_attempts == 1:
		show_dialogue("End of the corridor... but you're back at the start.")
	elif corridor_attempts == 2:
		show_dialogue("Going forward is pointless.\nMaybe try something different?")
	elif corridor_attempts >= 3 and not corridor_hint_shown:
		corridor_hint_shown = true
		show_dialogue("Forward — infinity.\nWhat if... you go BACKWARD?")

func _on_corridor_back(body: Node2D) -> void:
	if not body is TopDownPlayer:
		return
	if current_state != RoomState.INFINITE_CORRIDOR:
		return
	
	went_backward = true
	
	# Exit found!
	objective_label.text = "Exit found!"
	
	var flash = create_tween()
	flash.tween_property(glitch_overlay, "color", Color(1, 1, 1, 1), 0.5)
	flash.tween_callback(func():
		show_dialogue("Rules broken... in our favor.\nAhead — the military base.\n\n[Press E]")
		_pending_military = true
	)
	flash.tween_property(glitch_overlay, "color", Color(0, 0, 0, 0), 0.8)

func update_device_label() -> void:
	device_label.text = "Device: " + str(int(GameState.device_charge)) + "%"

func show_dialogue(text: String) -> void:
	dialogue_panel.visible = true
	dialogue_text.text = text
	player.is_active = false

func hide_dialogue() -> void:
	dialogue_panel.visible = false
	player.is_active = true

func go_to_military_base() -> void:
	GameState.set_chapter(GameState.Chapter.MILITARY_BASE)
	SceneManager.change_scene_glitch("res://scenes/levels/military_base.tscn")
