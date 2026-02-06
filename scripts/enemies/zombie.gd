extends CharacterBody2D
class_name Zombie

## Zombie settings
@export var speed: float = 80.0
@export var damage: float = 10.0
@export var attack_cooldown: float = 1.0
@export var max_health: float = 50.0
@export var detection_range: float = 400.0

## State
var current_health: float
var target: Node2D = null
var can_attack: bool = true
var is_dead: bool = false
var facing_right: bool = false  # Sprite initially faces left
var is_moving: bool = false
var idle_frame: int = 0

## References
@onready var attack_timer: Timer = $AttackTimer
@onready var animation_timer: Timer = $AnimationTimer
@onready var sprite: Sprite2D = $Sprite

## Signals
signal died()

func _ready() -> void:
	current_health = max_health
	add_to_group("zombies")
	
	# Initial frame
	if sprite:
		sprite.frame = idle_frame
	
	# Attack timer
	if attack_timer:
		attack_timer.timeout.connect(_on_attack_timer_timeout)
	
	# Animation timer
	if animation_timer:
		animation_timer.timeout.connect(_on_animation_timer_timeout)

func _physics_process(_delta: float) -> void:
	if is_dead:
		return
	
	# Find nearest target
	find_target()
	
	var was_moving = is_moving
	
	if target and is_instance_valid(target):
		# Move towards target
		var direction = (target.global_position - global_position).normalized()
		velocity = direction * speed
		move_and_slide()
		
		is_moving = velocity.length() > 10
		
		# Flip sprite depending on direction
		# Sprite initially faces left, so flip when going right
		if direction.x > 0 and not facing_right:
			facing_right = true
			if sprite:
				sprite.flip_h = true
		elif direction.x < 0 and facing_right:
			facing_right = false
			if sprite:
				sprite.flip_h = false
		
		# Check distance for attack
		var distance = global_position.distance_to(target.global_position)
		if distance < 50 and can_attack:
			attack()
	else:
		# No target - stand still
		velocity = Vector2.ZERO
		is_moving = false
	
	# Reset to idle when stopping
	if was_moving and not is_moving and sprite:
		sprite.frame = idle_frame

## Sprite animation - only when moving
func _on_animation_timer_timeout() -> void:
	if sprite and not is_dead and is_moving:
		# For 2x2 grid: hframes * vframes = 4 frames
		var total_frames = sprite.hframes * sprite.vframes
		sprite.frame = (sprite.frame + 1) % total_frames

## Find nearest target (player)
func find_target() -> void:
	var players = get_tree().get_nodes_in_group("players")
	var closest_distance = detection_range
	target = null
	
	for player in players:
		if not player.visible:  # Dead players are invisible
			continue
		
		# Scientist is invisible to zombies (unique ability)
		if player is Player and player.character_type == Player.CharacterType.SCIENTIST:
			continue
		
		var distance = global_position.distance_to(player.global_position)
		if distance < closest_distance:
			closest_distance = distance
			target = player

## Attack
func attack() -> void:
	if not target or not is_instance_valid(target):
		return
	
	can_attack = false
	attack_timer.start(attack_cooldown)
	
	if target.has_method("take_damage"):
		target.take_damage(damage)

func _on_attack_timer_timeout() -> void:
	can_attack = true

## Take damage
func take_damage(amount: float, attacker: Node = null) -> void:
	if is_dead:
		return
	
	current_health -= amount
	
	# Visual feedback
	modulate = Color.RED
	var tween = create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.2)
	
	if current_health <= 0:
		die(attacker)

## Zombie death
func die(killer: Node = null) -> void:
	is_dead = true
	is_moving = false
	died.emit()
	
	# Disable collision
	set_collision_layer_value(1, false)
	set_collision_mask_value(1, false)
	
	# If killed by medic - medic heals
	if killer is Player and killer.character_type == Player.CharacterType.MEDIC:
		killer.heal(20.0)  # Medic heals on kill
	
	# Death animation
	var tween = create_tween()
	tween.tween_property(self, "scale", scale * 0.5, 0.2)
	tween.parallel().tween_property(self, "modulate:a", 0.0, 0.3)
	tween.tween_callback(queue_free)
