extends Area2D
class_name Bullet

## Bullet settings
@export var speed: float = 700.0
@export var damage: float = 25.0
@export var lifetime: float = 2.0

## Flight direction
var direction: Vector2 = Vector2.RIGHT

## Who fired (for medic mechanic)
var shooter: Node = null

func _ready() -> void:
	# Auto-delete after time
	var timer = get_tree().create_timer(lifetime)
	timer.timeout.connect(queue_free)
	
	# Connect collision signals
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)

func _physics_process(delta: float) -> void:
	position += direction * speed * delta

func _on_body_entered(body: Node2D) -> void:
	# Hit a zombie or wall
	if body.has_method("take_damage"):
		body.take_damage(damage, shooter)
	queue_free()

func _on_area_entered(_area: Area2D) -> void:
	# Hit other areas
	queue_free()

## Set bullet parameters
func setup(dir: Vector2, dmg: float, owner_node: Node) -> void:
	direction = dir.normalized()
	damage = dmg
	shooter = owner_node
	rotation = direction.angle()
