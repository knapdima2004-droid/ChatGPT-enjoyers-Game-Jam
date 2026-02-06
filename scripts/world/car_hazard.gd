extends CharacterBody2D
class_name CarHazard

## Fast-moving car obstacle that damages OR heals player on contact
## Uses ALL car PNGs from car_and_flight folder
## Green cars = healing (chaos mechanic: rules don't apply)

@export var car_speed: float = 450.0
@export var direction: float = 1.0  # 1.0 = right, -1.0 = left
@export var damage: float = 18.0  # Negative = healing
@export var despawn_margin: float = 300.0

var map_min_x: float = -800.0
var map_max_x: float = 4200.0
var slowed: bool = false
var original_speed: float = 450.0
var is_healing_car: bool = false

## Side-view damage cars (direction-specific)
var damage_cars_left: Array[String] = [
	"res://car_and_flight/red_car_left.png",
	"res://car_and_flight/blue_car_left.png",
]
var damage_cars_right: Array[String] = [
	"res://car_and_flight/red_car_right.png",
	"res://car_and_flight/blue_car_right.png",
]

## Top-down damage cars (CarRed, CarYellow — horizontal, front points left)
var topdown_cars: Array[String] = [
	"res://car_and_flight/CarRed.png",
	"res://car_and_flight/CarYellow.png",
]

## Healing cars (green)
var healing_car_left: String = "res://car_and_flight/green_car_left.png"
var healing_car_right: String = "res://car_and_flight/green_car_right.png"

func _ready() -> void:
	collision_layer = 4  # Car layer
	collision_mask = 1   # Collide with player
	
	original_speed = car_speed
	
	# Build sprite visual
	var sprite = Sprite2D.new()
	sprite.name = "CarSprite"
	
	if is_healing_car:
		# Green healing car
		if direction < 0:
			sprite.texture = load(healing_car_left)
		else:
			sprite.texture = load(healing_car_right)
		sprite.scale = Vector2(1.2, 1.2)
		
		# Green glow behind car
		var glow = ColorRect.new()
		glow.name = "HealGlow"
		glow.size = Vector2(120, 70)
		glow.position = Vector2(-60, -35)
		glow.color = Color(0.2, 0.9, 0.3, 0.2)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.z_index = -1
		add_child(glow)
		
		# "+" label above car
		var plus_label = Label.new()
		plus_label.text = "+"
		plus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plus_label.position = Vector2(-15, -50)
		plus_label.size = Vector2(30, 25)
		plus_label.add_theme_font_size_override("font_size", 24)
		plus_label.add_theme_color_override("font_color", Color(0.3, 1, 0.3, 1))
		plus_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
		plus_label.add_theme_constant_override("outline_size", 3)
		add_child(plus_label)
	else:
		# 75% side-view, 25% top-down for variety
		if randf() < 0.75:
			# Side-view car (direction-specific)
			if direction < 0:
				sprite.texture = load(damage_cars_left[randi() % damage_cars_left.size()])
			else:
				sprite.texture = load(damage_cars_right[randi() % damage_cars_right.size()])
			sprite.scale = Vector2(1.2, 1.2)
		else:
			# Top-down car (front points left in image)
			sprite.texture = load(topdown_cars[randi() % topdown_cars.size()])
			if direction > 0:
				sprite.flip_h = true  # Flip so front points right
			sprite.scale = Vector2(0.5, 0.5)
	
	add_child(sprite)
	
	# Collision shape
	var col = CollisionShape2D.new()
	col.name = "CollisionShape"
	var shape = RectangleShape2D.new()
	shape.size = Vector2(130, 60)
	col.shape = shape
	add_child(col)
	
	# Detection area for player hit
	var hit_area = Area2D.new()
	hit_area.name = "HitArea"
	hit_area.collision_layer = 0
	hit_area.collision_mask = 1
	
	var area_col = CollisionShape2D.new()
	var area_shape = RectangleShape2D.new()
	area_shape.size = Vector2(140, 70)
	area_col.shape = area_shape
	hit_area.add_child(area_col)
	add_child(hit_area)
	
	hit_area.body_entered.connect(_on_hit_player)

func _physics_process(_delta: float) -> void:
	var current_speed = car_speed
	if slowed:
		current_speed = car_speed * 0.15
	
	velocity = Vector2(current_speed * direction, 0)
	move_and_slide()
	
	# Despawn when off-screen
	if direction > 0 and global_position.x > map_max_x + despawn_margin:
		queue_free()
	elif direction < 0 and global_position.x < map_min_x - despawn_margin:
		queue_free()

func _on_hit_player(body: Node2D) -> void:
	if body is TopDownPlayer:
		if is_healing_car:
			body.heal(abs(damage))
			body.modulate = Color(0.5, 1.5, 0.5, 1)
			var heal_tween = create_tween()
			heal_tween.tween_property(body, "modulate", Color(1, 1, 1, 1), 0.4)
		else:
			var knockback = Vector2(direction * 200, -100)
			body.take_damage(damage, knockback)

func set_slow(is_slow: bool) -> void:
	slowed = is_slow
