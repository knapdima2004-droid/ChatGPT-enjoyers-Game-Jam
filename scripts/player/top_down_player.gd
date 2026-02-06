extends CharacterBody2D
class_name TopDownPlayer

@export var speed: float = 150.0

var is_active: bool = true
var is_moving: bool = false
var controls_inverted: bool = false

## Health system
var hp: float = 100.0
var max_hp: float = 100.0
var invincible: bool = false

enum Dir { DOWN, UP, LEFT, RIGHT }
var facing: Dir = Dir.DOWN

## Walking bob (simulating animation with a single frame)
var bob_timer: float = 0.0
var bob_speed: float = 8.0  # Bobbing speed
var bob_amount: float = 3.0  # Amplitude in pixels
var base_sprite_y: float = -30.0  # Base Y position of the sprite

## Anti-stuck: track when player tries to move but can't
var _stuck_timer: float = 0.0
var _last_position: Vector2 = Vector2.ZERO

## Directional sprites
@onready var sprite_idle: Sprite2D = $SpriteIdle
@onready var sprite_down: Sprite2D = $SpriteWalkDown
@onready var sprite_up: Sprite2D = $SpriteWalkUp
@onready var sprite_left: Sprite2D = $SpriteWalkLeft
@onready var sprite_right: Sprite2D = $SpriteWalkRight
@onready var collision: CollisionShape2D = $CollisionShape2D
@onready var interaction_area: Area2D = $InteractionArea

signal interacted_with(body: Node2D)
signal hp_changed(new_hp: float)
signal died()

func _ready() -> void:
	add_to_group("player")
	_show("idle")

func _physics_process(delta: float) -> void:
	if not is_active:
		velocity = Vector2.ZERO
		return

	var input = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if controls_inverted:
		input = -input

	var was_moving = is_moving
	is_moving = input.length() > 0.1

	if is_moving:
		# Determine direction
		if abs(input.x) > abs(input.y):
			if input.x > 0:
				facing = Dir.RIGHT
			else:
				facing = Dir.LEFT
		else:
			if input.y > 0:
				facing = Dir.DOWN
			else:
				facing = Dir.UP

		# Show sprite for the current direction
		match facing:
			Dir.DOWN:  _show("down")
			Dir.UP:    _show("up")
			Dir.LEFT:  _show("left")
			Dir.RIGHT: _show("right")

		# Walking bob
		bob_timer += delta * bob_speed
		var bob_offset = sin(bob_timer) * bob_amount
		_set_sprite_y(base_sprite_y + bob_offset)
	else:
		# Standing — show idle
		if was_moving or not sprite_idle.visible:
			_show("idle")
			bob_timer = 0.0
			_set_sprite_y(base_sprite_y)

	velocity = input * speed
	move_and_slide()
	
	# Anti-stuck: if player is trying to move but position barely changes
	if is_moving:
		var moved_dist = global_position.distance_to(_last_position)
		if moved_dist < 0.5:
			_stuck_timer += delta
			# After 1.5 seconds of being stuck, try to push out
			if _stuck_timer > 1.5:
				_stuck_timer = 0.0
				# Try pushing perpendicular to movement direction
				var perp = Vector2(-input.y, input.x).normalized() * 20.0
				global_position += perp
		else:
			_stuck_timer = 0.0
	else:
		_stuck_timer = 0.0
	_last_position = global_position

## Set Y position of all sprites (for bobbing effect)
func _set_sprite_y(y: float) -> void:
	var sprites = [sprite_idle, sprite_down, sprite_up, sprite_left, sprite_right]
	for spr in sprites:
		if spr:
			spr.position.y = y

## Show one sprite, hide the rest
func _show(which: String) -> void:
	var sprites = [sprite_idle, sprite_down, sprite_up, sprite_left, sprite_right]
	var names = ["idle", "down", "up", "left", "right"]
	for i in sprites.size():
		if sprites[i]:
			sprites[i].visible = (names[i] == which)

func _input(event: InputEvent) -> void:
	if not is_active:
		return
	if event.is_action_pressed("interact"):
		try_interact()
		get_viewport().set_input_as_handled()

func try_interact() -> void:
	if not interaction_area:
		return
	var areas = interaction_area.get_overlapping_areas()
	for area in areas:
		if area.has_method("interact"):
			area.interact(self)
			interacted_with.emit(area)
			return
	var bodies = interaction_area.get_overlapping_bodies()
	for body in bodies:
		if body.has_method("interact"):
			body.interact(self)
			interacted_with.emit(body)
			return

## Take damage with brief invincibility
func take_damage(amount: float, knockback_dir: Vector2 = Vector2.ZERO) -> void:
	if invincible or hp <= 0:
		return
	
	hp = max(0, hp - amount)
	hp_changed.emit(hp)
	
	# Knockback
	if knockback_dir.length() > 0:
		velocity = knockback_dir.normalized() * 400.0
		move_and_slide()
	
	# Brief invincibility
	invincible = true
	
	# Red flash
	var sprites = [sprite_idle, sprite_down, sprite_up, sprite_left, sprite_right]
	for spr in sprites:
		if spr:
			spr.modulate = Color(1, 0.3, 0.3, 1)
	
	if hp <= 0:
		died.emit()
		return
	
	# Invincibility blink effect
	var tween = create_tween()
	tween.tween_interval(0.15)
	tween.tween_callback(func():
		for spr in sprites:
			if spr: spr.modulate = Color(1, 1, 1, 0.4)
	)
	tween.tween_interval(0.15)
	tween.tween_callback(func():
		for spr in sprites:
			if spr: spr.modulate = Color(1, 0.3, 0.3, 1)
	)
	tween.tween_interval(0.15)
	tween.tween_callback(func():
		for spr in sprites:
			if spr: spr.modulate = Color(1, 1, 1, 0.4)
	)
	tween.tween_interval(0.15)
	tween.tween_callback(func():
		for spr in sprites:
			if spr: spr.modulate = Color(1, 1, 1, 1)
		invincible = false
	)

## Heal player
func heal(amount: float) -> void:
	hp = min(max_hp, hp + amount)
	hp_changed.emit(hp)
