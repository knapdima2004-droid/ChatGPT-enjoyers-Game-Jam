extends CharacterBody2D
class_name Player

## Player movement speed
@export var speed: float = 200.0

## Character type
enum CharacterType { SOLDIER, MEDIC, SCIENTIST }
@export var character_type: CharacterType = CharacterType.SOLDIER

## Health
@export var max_health: float = 150.0
var current_health: float = max_health

## Ammo (for soldier and medic)
@export var max_ammo: int = 50
var current_ammo: int = max_ammo

## Shooting
@export var fire_rate: float = 0.3
@export var base_damage: float = 25.0
var can_shoot: bool = true
var aim_direction: Vector2 = Vector2.RIGHT

## Whether this character is active (controlled by player)
var is_active: bool = false

## Bullet scene
var bullet_scene: PackedScene = preload("res://scenes/weapons/bullet.tscn")

## Signals
signal health_changed(new_health: float, max_health: float)
signal ammo_changed(current: int, max: int)
signal character_died()

## Sprite references
@onready var soldier_sprite: Sprite2D = $SoldierSprite
@onready var medic_sprite: Sprite2D = $MedicSprite
@onready var scientist_sprite: Sprite2D = $ScientistSprite
@onready var shoot_timer: Timer = $ShootTimer
@onready var animation_timer: Timer = $AnimationTimer

## Current active sprite
var current_sprite: Sprite2D = null
var is_moving: bool = false
var facing_right: bool = true
var idle_frame: int = 0  # Frame for standing

func _ready() -> void:
	current_health = max_health
	current_ammo = max_ammo
	add_to_group("players")
	
	# Choose sprite based on character type
	setup_sprite()
	
	# Shoot timer
	if shoot_timer:
		shoot_timer.timeout.connect(_on_shoot_timer_timeout)
	
	# Animation timer
	if animation_timer:
		animation_timer.timeout.connect(_on_animation_timer_timeout)
	
	# Scientist cannot shoot
	if character_type == CharacterType.SCIENTIST:
		current_ammo = 0
		max_ammo = 0

## Setup sprite based on character type
func setup_sprite() -> void:
	# Hide all sprites
	if soldier_sprite:
		soldier_sprite.visible = false
	if medic_sprite:
		medic_sprite.visible = false
	if scientist_sprite:
		scientist_sprite.visible = false
	
	# Show the correct one
	match character_type:
		CharacterType.SOLDIER:
			current_sprite = soldier_sprite
		CharacterType.MEDIC:
			current_sprite = medic_sprite
		CharacterType.SCIENTIST:
			current_sprite = scientist_sprite
	
	if current_sprite:
		current_sprite.visible = true
		current_sprite.frame = idle_frame

func _physics_process(_delta: float) -> void:
	if not is_active:
		return
	
	# Get movement input
	var input_direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	
	# Aim direction - towards mouse cursor
	var mouse_pos = get_global_mouse_position()
	aim_direction = (mouse_pos - global_position).normalized()
	
	# Update sprite direction
	if aim_direction.x < 0 and facing_right:
		facing_right = false
		if current_sprite:
			current_sprite.flip_h = true
	elif aim_direction.x > 0 and not facing_right:
		facing_right = true
		if current_sprite:
			current_sprite.flip_h = false
	
	# Track movement for animation
	var was_moving = is_moving
	is_moving = input_direction.length() > 0.1
	
	# If stopped - reset to idle frame
	if was_moving and not is_moving and current_sprite:
		current_sprite.frame = idle_frame
	
	# Set velocity
	velocity = input_direction * speed
	
	# Move
	move_and_slide()
	
	# Shoot with Space or LMB
	if (Input.is_action_pressed("shoot") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) and can_shoot:
		shoot()

## Sprite animation - only when moving
func _on_animation_timer_timeout() -> void:
	if current_sprite and is_moving and is_active:
		var total_frames = current_sprite.hframes
		if current_sprite.vframes > 1:
			total_frames = current_sprite.hframes * current_sprite.vframes
		current_sprite.frame = (current_sprite.frame + 1) % total_frames

## Shooting
func shoot() -> void:
	# Scientist cannot shoot
	if character_type == CharacterType.SCIENTIST:
		return
	
	# Check ammo
	if current_ammo <= 0:
		return
	
	can_shoot = false
	shoot_timer.start(fire_rate)
	
	# Spend ammo
	current_ammo -= 1
	ammo_changed.emit(current_ammo, max_ammo)
	
	# Calculate damage
	var damage = calculate_damage()
	
	# Create bullet
	var bullet = bullet_scene.instantiate() as Bullet
	bullet.global_position = global_position + aim_direction * 30
	bullet.setup(aim_direction, damage, self)
	get_tree().current_scene.add_child(bullet)

## Damage calculation (soldier's unique mechanic)
func calculate_damage() -> float:
	if character_type == CharacterType.SOLDIER:
		# SOLDIER: The less ammo - the more damage!
		var ammo_ratio = float(current_ammo) / float(max_ammo) if max_ammo > 0 else 0.0
		var damage_multiplier = 1.0 + (1.0 - ammo_ratio) * 2.0  # from 1x to 3x
		return base_damage * damage_multiplier
	else:
		return base_damage

func _on_shoot_timer_timeout() -> void:
	can_shoot = true

## Activate/deactivate character
func set_active(active: bool) -> void:
	is_active = active
	if active:
		modulate = Color.WHITE
		health_changed.emit(current_health, max_health)
		ammo_changed.emit(current_ammo, max_ammo)
	else:
		modulate = Color(0.6, 0.6, 0.6, 1.0)  # Dim inactive characters
		# Reset to idle on deactivation
		if current_sprite:
			current_sprite.frame = idle_frame

## Take damage
func take_damage(amount: float) -> void:
	current_health -= amount
	health_changed.emit(current_health, max_health)
	
	# Visual feedback
	modulate = Color.RED
	var tween = create_tween()
	tween.tween_property(self, "modulate", Color.WHITE if is_active else Color(0.6, 0.6, 0.6, 1.0), 0.2)
	
	if current_health <= 0:
		die()

## Heal
func heal(amount: float) -> void:
	current_health = min(current_health + amount, max_health)
	health_changed.emit(current_health, max_health)

## Add ammo
func add_ammo(amount: int) -> void:
	if character_type == CharacterType.SCIENTIST:
		return
	current_ammo = min(current_ammo + amount, max_ammo)
	ammo_changed.emit(current_ammo, max_ammo)

## Character death
func die() -> void:
	character_died.emit()
	is_active = false
	visible = false
	set_physics_process(false)

## Get character name
func get_character_name() -> String:
	match character_type:
		CharacterType.SOLDIER:
			return "Soldier"
		CharacterType.MEDIC:
			return "Medic"
		CharacterType.SCIENTIST:
			return "Scientist"
	return "Unknown"
