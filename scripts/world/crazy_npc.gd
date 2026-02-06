extends CharacterBody2D
class_name CrazyNPC

## Aggressive wave-affected NPC
## Uses CornBeater.png sprite — a guy swinging a corn cob
## Wanders randomly, chases player when in range, attacks on contact

enum State { WANDER, CHASE, ATTACK, STUNNED, FROZEN }

@export var move_speed: float = 100.0
@export var chase_speed: float = 180.0
@export var detection_range: float = 250.0
@export var attack_range: float = 45.0
@export var damage: float = 8.0
@export var attack_cooldown: float = 2.5

## After hitting, NPC staggers back for this long
var post_attack_stagger: float = 0.0

var state: State = State.WANDER
var player_ref: TopDownPlayer = null
var stun_timer: float = 0.0
var attack_timer: float = 0.0
var wander_dir: Vector2 = Vector2.ZERO
var wander_timer: float = 0.0
var frozen: bool = false

var aggro_label: Label = null
var npc_sprite: Sprite2D = null

func _ready() -> void:
	collision_layer = 8  # NPC layer
	collision_mask = 1 | 2  # Player + World
	
	add_to_group("crazy_npcs")
	
	# Build visual: CornBeater sprite
	npc_sprite = Sprite2D.new()
	npc_sprite.name = "NPCSprite"
	npc_sprite.texture = load("res://car_and_flight/CornBeater.png")
	npc_sprite.scale = Vector2(0.15, 0.15)  # Slightly shorter than the player (0.22)
	npc_sprite.offset = Vector2(0, -5)  # Center vertically
	add_child(npc_sprite)
	
	# Aggro indicator (red "!" above)
	aggro_label = Label.new()
	aggro_label.name = "AggroLabel"
	aggro_label.text = "!"
	aggro_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aggro_label.position = Vector2(-15, -55)
	aggro_label.size = Vector2(30, 25)
	aggro_label.add_theme_font_size_override("font_size", 22)
	aggro_label.add_theme_color_override("font_color", Color(1, 0.2, 0.2, 1))
	aggro_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	aggro_label.add_theme_constant_override("outline_size", 3)
	aggro_label.visible = false
	add_child(aggro_label)
	
	# Collision shape
	var col = CollisionShape2D.new()
	col.name = "CollisionShape"
	var shape = CapsuleShape2D.new()
	shape.radius = 16.0
	shape.height = 45.0
	col.shape = shape
	add_child(col)
	
	# Hit detection area
	var hit_area = Area2D.new()
	hit_area.name = "HitArea"
	hit_area.collision_layer = 0
	hit_area.collision_mask = 1
	
	var area_col = CollisionShape2D.new()
	var area_shape = CircleShape2D.new()
	area_shape.radius = 30.0
	area_col.shape = area_shape
	hit_area.add_child(area_col)
	add_child(hit_area)
	
	hit_area.body_entered.connect(_on_touch_player)
	
	# Start with random wander
	_new_wander_direction()

func _physics_process(delta: float) -> void:
	if frozen:
		velocity = Vector2.ZERO
		return
	
	# Find player if not set
	if player_ref == null or not is_instance_valid(player_ref):
		var players = get_tree().get_nodes_in_group("player")
		if players.size() > 0:
			player_ref = players[0]
	
	# Timers
	attack_timer -= delta
	
	match state:
		State.WANDER:
			_process_wander(delta)
		State.CHASE:
			_process_chase(delta)
		State.ATTACK:
			_process_attack(delta)
		State.STUNNED:
			_process_stunned(delta)
		State.FROZEN:
			velocity = Vector2.ZERO
	
	# Flip sprite based on movement direction
	if velocity.x != 0:
		npc_sprite.flip_h = velocity.x < 0
	
	move_and_slide()

func _process_wander(delta: float) -> void:
	wander_timer -= delta
	if wander_timer <= 0:
		_new_wander_direction()
	
	velocity = wander_dir * move_speed * 0.5
	aggro_label.visible = false
	
	# Normal tint
	npc_sprite.modulate = Color(1, 1, 1, 1)
	
	# Check if player is in detection range
	if player_ref and is_instance_valid(player_ref):
		var dist = global_position.distance_to(player_ref.global_position)
		if dist < detection_range:
			state = State.CHASE
			aggro_label.visible = true
			_flash_aggro()

func _process_chase(delta: float) -> void:
	if not player_ref or not is_instance_valid(player_ref):
		state = State.WANDER
		return
	
	var dist = global_position.distance_to(player_ref.global_position)
	
	# Lost player — give up at 1.3x detection range
	if dist > detection_range * 1.3:
		state = State.WANDER
		aggro_label.visible = false
		return
	
	# Post-attack stagger
	if post_attack_stagger > 0:
		post_attack_stagger -= delta
		velocity = Vector2.ZERO
		return
	
	# Chase
	var dir = (player_ref.global_position - global_position).normalized()
	velocity = dir * chase_speed
	
	aggro_label.visible = true
	npc_sprite.modulate = Color(1.3, 0.8, 0.8, 1)  # Red tint when aggro
	
	# In attack range
	if dist < attack_range and attack_timer <= 0:
		state = State.ATTACK
		attack_timer = attack_cooldown

func _process_attack(_delta: float) -> void:
	velocity = Vector2.ZERO
	
	# Short lunge
	if player_ref and is_instance_valid(player_ref):
		var dir = (player_ref.global_position - global_position).normalized()
		velocity = dir * chase_speed * 0.8
	
	state = State.CHASE

func _process_stunned(delta: float) -> void:
	stun_timer -= delta
	velocity = Vector2.ZERO
	
	# Visual: flash yellow
	if int(stun_timer * 6) % 2 == 0:
		npc_sprite.modulate = Color(1.5, 1.5, 0.5, 1)
	else:
		npc_sprite.modulate = Color(0.7, 0.7, 0.3, 1)
	
	if stun_timer <= 0:
		state = State.WANDER
		npc_sprite.modulate = Color(1, 1, 1, 1)
		aggro_label.visible = false

func _on_touch_player(body: Node2D) -> void:
	if body is TopDownPlayer and state != State.STUNNED and not frozen:
		if attack_timer <= 0:
			var knockback = (body.global_position - global_position).normalized() * 250
			body.take_damage(damage, knockback)
			attack_timer = attack_cooldown
			
			# NPC bounces back after hitting
			var self_knockback = (global_position - body.global_position).normalized() * 120
			global_position += self_knockback
			post_attack_stagger = 0.8

func stun(duration: float = 2.0) -> void:
	state = State.STUNNED
	stun_timer = duration
	aggro_label.visible = false

func set_frozen(is_frozen: bool) -> void:
	frozen = is_frozen
	if is_frozen:
		state = State.FROZEN
		velocity = Vector2.ZERO
		npc_sprite.modulate = Color(0.5, 0.5, 0.6, 1)  # Gray when frozen
		aggro_label.visible = false
	else:
		state = State.WANDER
		npc_sprite.modulate = Color(1, 1, 1, 1)

func _new_wander_direction() -> void:
	wander_dir = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
	wander_timer = randf_range(1.5, 4.0)

func _flash_aggro() -> void:
	var tween = create_tween()
	tween.tween_property(aggro_label, "modulate", Color(1, 1, 1, 0), 0.15)
	tween.tween_property(aggro_label, "modulate", Color(1, 1, 1, 1), 0.15)
	tween.tween_property(aggro_label, "modulate", Color(1, 1, 1, 0), 0.15)
	tween.tween_property(aggro_label, "modulate", Color(1, 1, 1, 1), 0.15)
