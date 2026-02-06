extends Area2D
class_name ExtractionPoint

signal player_reached(player: Player)

@export var point_color: Color = Color(0.2, 0.8, 0.2, 0.5)
@export var point_size: Vector2 = Vector2(100, 100)

var players_inside: Array[Player] = []

func _ready() -> void:
	# Visual
	var rect = ColorRect.new()
	rect.color = point_color
	rect.size = point_size
	rect.position = -point_size / 2
	add_child(rect)
	
	# Label
	var label = Label.new()
	label.text = "EVACUATION"
	label.position = Vector2(-40, -point_size.y / 2 - 25)
	add_child(label)
	
	# Collision
	var collision = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = point_size
	collision.shape = shape
	add_child(collision)
	
	# Signals
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	
	# Layers
	collision_layer = 16
	collision_mask = 2  # Players

func _on_body_entered(body: Node2D) -> void:
	if body is Player and body not in players_inside:
		players_inside.append(body)
		player_reached.emit(body)
		print("Player reached evacuation: ", body.get_character_name())

func _on_body_exited(body: Node2D) -> void:
	if body is Player and body in players_inside:
		players_inside.erase(body)
