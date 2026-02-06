extends CharacterBody2D
class_name CornShooter

## Giant corn-wielding NPC that SHOOTS corn projectiles at the player
## 2x bigger than the player, doesn't move — just stands and fires
## Uses CornBeater.png sprite scaled up

@export var detection_range: float = 500.0
@export var shoot_cooldown: float = 2.0
@export var projectile_speed: float = 350.0
@export var projectile_damage: float = 12.0

var player_ref: TopDownPlayer = null
var shoot_timer: float = 0.0
var frozen: bool = false
var npc_sprite: Sprite2D = null
var aggro_label: Label = null

func _ready() -> void:
	collision_layer = 8  # NPC layer
	collision_mask = 2   # Only world (doesn't chase, no player collision needed)
	
	add_to_group("crazy_npcs")
	
	# Build visual: CornBeater sprite (half of previous size)
	npc_sprite = Sprite2D.new()
	npc_sprite.name = "ShooterSprite"
	npc_sprite.texture = load("res://car_and_flight/CornBeater.png")
	npc_sprite.scale = Vector2(0.66, 0.66)  # Half of 1.32
	npc_sprite.offset = Vector2(0, -8)
	add_child(npc_sprite)
	
	# Aggro indicator
	aggro_label = Label.new()
	aggro_label.name = "AggroLabel"
	aggro_label.text = "!!!"
	aggro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aggro_label.position = Vector2(-12, -140)
	aggro_label.size = Vector2(50, 30)
	aggro_label.add_theme_font_size_override("font_size", 26)
	aggro_label.add_theme_color_override("font_color", Color(1, 0.8, 0, 1))
	aggro_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	aggro_label.add_theme_constant_override("outline_size", 4)
	aggro_label.visible = false
	add_child(aggro_label)
	
	# Name label
	var name_label = Label.new()
	name_label.text = "CORN LORD"
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.position = Vector2(-25, 60)
	name_label.size = Vector2(100, 25)
	name_label.add_theme_font_size_override("font_size", 12)
	name_label.add_theme_color_override("font_color", Color(1, 0.9, 0.2, 1))
	name_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	name_label.add_theme_constant_override("outline_size", 3)
	add_child(name_label)
	
	# Collision shape (smaller body)
	var col = CollisionShape2D.new()
	col.name = "CollisionShape"
	var shape = CapsuleShape2D.new()
	shape.radius = 15.0
	shape.height = 40.0
	col.shape = shape
	add_child(col)
	
	# Randomize initial shoot timer
	shoot_timer = randf_range(0.5, shoot_cooldown)

func _physics_process(delta: float) -> void:
	if frozen:
		return
	
	# Find player
	if player_ref == null or not is_instance_valid(player_ref):
		var players = get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			player_ref = players[0]
	
	if not player_ref or not is_instance_valid(player_ref):
		return
	
	var dist = global_position.distance_to(player_ref.global_position)
	
	# Flip sprite to face player
	if player_ref.global_position.x < global_position.x:
		npc_sprite.flip_h = true
	else:
		npc_sprite.flip_h = false
	
	# Detect player
	if dist < detection_range:
		aggro_label.visible = true
		npc_sprite.modulate = Color(1.2, 1, 0.8, 1)  # Slight warm tint
		
		shoot_timer -= delta
		if shoot_timer <= 0:
			_shoot_at_player()
			shoot_timer = shoot_cooldown
	else:
		aggro_label.visible = false
		npc_sprite.modulate = Color(1, 1, 1, 1)

func _shoot_at_player() -> void:
	if not player_ref or not is_instance_valid(player_ref):
		return
	
	# Shoot recoil animation
	var recoil = create_tween()
	recoil.tween_property(npc_sprite, "scale", Vector2(0.72, 0.60), 0.1)
	recoil.tween_property(npc_sprite, "scale", Vector2(0.66, 0.66), 0.2)
	
	# Create corn projectile
	var projectile = Area2D.new()
	projectile.name = "CornProjectile"
	projectile.collision_layer = 0
	projectile.collision_mask = 1  # Hit player
	projectile.global_position = global_position + Vector2(0, -10)
	projectile.z_index = 5
	
	# Corn visual: tiny CornBeater sprite as projectile
	var corn_sprite = Sprite2D.new()
	corn_sprite.texture = load("res://car_and_flight/CornBeater.png")
	corn_sprite.scale = Vector2(0.07, 0.07)  # Very small spinning corn
	corn_sprite.modulate = Color(1.2, 1.1, 0.5, 1)  # Yellow tint
	projectile.add_child(corn_sprite)
	
	# Collision
	var col = CollisionShape2D.new()
	var shape = CircleShape2D.new()
	shape.radius = 12.0
	col.shape = shape
	projectile.add_child(col)
	
	# Direction toward player
	var dir = (player_ref.global_position - global_position).normalized()
	
	# Rotate projectile to face direction
	projectile.rotation = dir.angle()
	
	get_parent().add_child(projectile)
	
	# Connect hit detection
	projectile.body_entered.connect(func(body: Node2D):
		if body is TopDownPlayer:
			var knockback = dir * 150
			body.take_damage(projectile_damage, knockback)
			projectile.queue_free()
	)
	
	# Move projectile via tween
	var end_pos = projectile.global_position + dir * 700
	var travel_time = 700.0 / projectile_speed
	
	var move_tween = create_tween()
	move_tween.tween_property(projectile, "global_position", end_pos, travel_time)
	move_tween.tween_callback(projectile.queue_free)

func set_frozen(is_frozen: bool) -> void:
	frozen = is_frozen
	if is_frozen:
		npc_sprite.modulate = Color(0.5, 0.5, 0.6, 1)
		aggro_label.visible = false
	else:
		npc_sprite.modulate = Color(1, 1, 1, 1)

func stun(duration: float = 3.0) -> void:
	frozen = true
	aggro_label.visible = false
	npc_sprite.modulate = Color(1.5, 1.5, 0.5, 1)
	
	await get_tree().create_timer(duration).timeout
	if is_instance_valid(self):
		frozen = false
		npc_sprite.modulate = Color(1, 1, 1, 1)
