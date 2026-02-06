extends Node
class_name GameManager

## Character paths
@export_node_path("CharacterBody2D") var soldier_path: NodePath
@export_node_path("CharacterBody2D") var medic_path: NodePath
@export_node_path("CharacterBody2D") var scientist_path: NodePath

## Character references (filled in _ready)
var soldier: Player
var medic: Player
var scientist: Player

## Current active character
var current_character_index: int = 0
var characters: Array[Player] = []

## Game state
var alive_characters: int = 3
var evacuated_characters: Array[Player] = []
var game_ended: bool = false

## Signals
signal character_switched(new_character: Player)
signal character_evacuated(player: Player)
signal game_won(survivors: int)
signal game_lost()

## UI elements
@onready var health_bar: ProgressBar = get_node_or_null("../UI/HealthBar")
@onready var health_label: Label = get_node_or_null("../UI/HealthLabel")
@onready var ammo_label: Label = get_node_or_null("../UI/AmmoLabel")
@onready var character_label: Label = get_node_or_null("../UI/CharacterLabel")
@onready var damage_label: Label = get_node_or_null("../UI/DamageLabel")
@onready var status_label: Label = get_node_or_null("../UI/StatusLabel")
@onready var end_screen: Control = get_node_or_null("../UI/EndScreen")

func _ready() -> void:
	# Get character references
	soldier = get_node(soldier_path) as Player
	medic = get_node(medic_path) as Player
	scientist = get_node(scientist_path) as Player
	
	# Collect characters into array
	characters = [soldier, medic, scientist]
	
	# Connect death and UI signals
	for character in characters:
		if character:
			character.character_died.connect(_on_character_died.bind(character))
			character.health_changed.connect(_on_health_changed)
			character.ammo_changed.connect(_on_ammo_changed)
	
	# Connect extraction points
	for extraction in get_tree().get_nodes_in_group("extraction_points"):
		if extraction is ExtractionPoint:
			extraction.player_reached.connect(_on_player_reached_extraction)
	
	# Activate first character
	switch_to_character(0)
	update_status_label()
	print("GameManager ready, active character: ", current_character_index)

func _input(event: InputEvent) -> void:
	if game_ended:
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("shoot"):
			get_tree().reload_current_scene()
		return
	
	# Switch characters with keys 1, 2, 3
	if event.is_action_pressed("switch_soldier"):
		switch_to_character(0)
	elif event.is_action_pressed("switch_medic"):
		switch_to_character(1)
	elif event.is_action_pressed("switch_scientist"):
		switch_to_character(2)
	
	# Or Tab - next character
	if event.is_action_pressed("switch_next"):
		switch_to_next_character()
	
	# Pause
	if event.is_action_pressed("ui_cancel"):
		get_tree().paused = not get_tree().paused

## Switch to a specific character
func switch_to_character(index: int) -> void:
	if index < 0 or index >= characters.size():
		return
	
	var target_character = characters[index]
	
	# Check that the character is alive and not evacuated
	if not target_character or not target_character.visible:
		return
	if target_character in evacuated_characters:
		return
	
	# Deactivate all
	for character in characters:
		if character:
			character.set_active(false)
	
	# Activate selected
	current_character_index = index
	target_character.set_active(true)
	character_switched.emit(target_character)
	update_ui_for_character(target_character)

## Switch to next alive character
func switch_to_next_character() -> void:
	var start_index = current_character_index
	var next_index = (current_character_index + 1) % characters.size()
	
	# Find next alive character
	while next_index != start_index:
		var character = characters[next_index]
		if character and character.visible and character not in evacuated_characters:
			switch_to_character(next_index)
			return
		next_index = (next_index + 1) % characters.size()

## When a character dies
func _on_character_died(character: Player) -> void:
	alive_characters -= 1
	print("Character died: ", character.get_character_name(), ". Remaining: ", alive_characters)
	
	# If current character died - switch
	if character == characters[current_character_index]:
		switch_to_next_character()
	
	update_status_label()
	
	# Check game end
	check_game_end()

## When a character reaches evacuation
func _on_player_reached_extraction(player: Player) -> void:
	if player in evacuated_characters:
		return
	
	evacuated_characters.append(player)
	player.set_active(false)
	player.modulate = Color(0.5, 1.0, 0.5, 0.5)  # Green semi-transparent
	character_evacuated.emit(player)
	
	print("Character evacuated: ", player.get_character_name())
	
	# Switch to another if this was the active one
	if player == characters[current_character_index]:
		switch_to_next_character()
	
	update_status_label()
	check_game_end()

## Check game end
func check_game_end() -> void:
	var remaining = 0
	for character in characters:
		if character and character.visible and character not in evacuated_characters:
			remaining += 1
	
	# All dead or evacuated
	if remaining == 0:
		end_game()

## End game
func end_game() -> void:
	game_ended = true
	var survivors = evacuated_characters.size()
	
	print("Game over! Survivors: ", survivors)
	
	if survivors == 0:
		game_lost.emit()
		show_ending(0)
	else:
		game_won.emit(survivors)
		show_ending(survivors)

## Show ending
func show_ending(survivors: int) -> void:
	if end_screen:
		end_screen.visible = true
		var title_label = end_screen.get_node_or_null("TitleLabel")
		var desc_label = end_screen.get_node_or_null("DescriptionLabel")
		
		if title_label and desc_label:
			match survivors:
				0:
					title_label.text = "FAILURE"
					desc_label.text = "Nobody survived...\nThe rules didn't work, but it didn't help."
				1:
					title_label.text = "SURVIVOR"
					desc_label.text = "Only one managed to escape.\nLoneliness — the price of survival."
				2:
					title_label.text = "HOPE"
					desc_label.text = "Two survived.\nTogether they will find a new home."
				3:
					title_label.text = "VICTORY"
					desc_label.text = "Everyone survived!\nWhen the rules don't apply — only teamwork matters."

## Get survivors count
func get_survivors_count() -> int:
	return evacuated_characters.size()

## Update status
func update_status_label() -> void:
	if status_label:
		var alive = 0
		var evac = evacuated_characters.size()
		for c in characters:
			if c and c.visible and c not in evacuated_characters:
				alive += 1
		status_label.text = "Alive: %d | Evacuated: %d/3" % [alive, evac]

## Update health UI
func _on_health_changed(current: float, maximum: float) -> void:
	var active_char = characters[current_character_index]
	if not active_char or not active_char.is_active:
		return
	
	if health_bar:
		health_bar.max_value = maximum
		health_bar.value = current
	if health_label:
		health_label.text = "HP: %d/%d" % [int(current), int(maximum)]

## Update ammo UI
func _on_ammo_changed(current: int, maximum: int) -> void:
	var active_char = characters[current_character_index]
	if not active_char or not active_char.is_active:
		return
	
	if ammo_label:
		if maximum == 0:
			ammo_label.text = "No weapon"
		else:
			ammo_label.text = "Ammo: %d/%d" % [current, maximum]
	
	# Update damage for soldier
	if damage_label and active_char.character_type == Player.CharacterType.SOLDIER:
		var damage = active_char.calculate_damage()
		damage_label.text = "Damage: %.0f" % damage
		damage_label.visible = true
	elif damage_label:
		damage_label.visible = false

## Update all UI when switching
func update_ui_for_character(player: Player) -> void:
	if not player:
		return
	
	if character_label:
		character_label.text = player.get_character_name()
	
	_on_health_changed(player.current_health, player.max_health)
	_on_ammo_changed(player.current_ammo, player.max_ammo)
