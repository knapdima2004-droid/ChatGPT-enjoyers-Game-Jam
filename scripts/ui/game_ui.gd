extends CanvasLayer
class_name GameUI

@onready var health_bar: ProgressBar = $HealthBar
@onready var health_label: Label = $HealthLabel
@onready var ammo_label: Label = $AmmoLabel
@onready var character_label: Label = $CharacterLabel
@onready var damage_label: Label = $DamageLabel

var current_player: Player = null

func _ready() -> void:
	# Connect to GameManager
	var game_manager = get_node_or_null("/root/Main/GameManager")
	if game_manager:
		game_manager.character_switched.connect(_on_character_switched)

func _on_character_switched(player: Player) -> void:
	# Disconnect old signals
	if current_player and is_instance_valid(current_player):
		if current_player.health_changed.is_connected(_on_health_changed):
			current_player.health_changed.disconnect(_on_health_changed)
		if current_player.ammo_changed.is_connected(_on_ammo_changed):
			current_player.ammo_changed.disconnect(_on_ammo_changed)
	
	current_player = player
	
	# Connect new signals
	if current_player:
		current_player.health_changed.connect(_on_health_changed)
		current_player.ammo_changed.connect(_on_ammo_changed)
		
		# Update UI
		character_label.text = current_player.get_character_name()
		_on_health_changed(current_player.current_health, current_player.max_health)
		_on_ammo_changed(current_player.current_ammo, current_player.max_ammo)
		
		# Show/hide damage for soldier
		update_damage_display()

func _on_health_changed(current: float, maximum: float) -> void:
	if health_bar:
		health_bar.max_value = maximum
		health_bar.value = current
	if health_label:
		health_label.text = "HP: %d/%d" % [int(current), int(maximum)]

func _on_ammo_changed(current: int, maximum: int) -> void:
	if ammo_label:
		if maximum == 0:
			ammo_label.text = "No weapon"
		else:
			ammo_label.text = "Ammo: %d/%d" % [current, maximum]
	update_damage_display()

func update_damage_display() -> void:
	if not damage_label or not current_player:
		return
	
	if current_player.character_type == Player.CharacterType.SOLDIER:
		var damage = current_player.calculate_damage()
		damage_label.text = "Damage: %.0f" % damage
		damage_label.visible = true
	else:
		damage_label.visible = false
