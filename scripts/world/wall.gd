extends StaticBody2D
class_name Wall

@export var wall_color: Color = Color(0.3, 0.3, 0.35, 1.0)
@export var wall_size: Vector2 = Vector2(64, 64)

func _ready() -> void:
	# Create visual
	var rect = ColorRect.new()
	rect.color = wall_color
	rect.size = wall_size
	rect.position = -wall_size / 2
	add_child(rect)
	
	# Create collision
	var collision = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = wall_size
	collision.shape = shape
	add_child(collision)
