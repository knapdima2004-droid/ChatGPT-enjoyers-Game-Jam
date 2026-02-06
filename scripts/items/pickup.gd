extends Area2D
class_name Pickup

enum PickupType { HEALTH, AMMO }

@export var pickup_type: PickupType = PickupType.HEALTH
@export var amount: float = 25.0

const COLORS = {
	PickupType.HEALTH: Color(0.2, 0.8, 0.2, 1.0),  # Green - health pack
	PickupType.AMMO: Color(0.8, 0.6, 0.2, 1.0),     # Orange - ammo
}

func _ready() -> void:
	# Visual
	var rect = ColorRect.new()
	rect.color = COLORS.get(pickup_type, Color.WHITE)
	rect.size = Vector2(20, 20)
	rect.position = Vector2(-10, -10)
	add_child(rect)
	
	# Icon
	var label = Label.new()
	label.text = "+" if pickup_type == PickupType.HEALTH else "A"
	label.position = Vector2(-6, -12)
	add_child(label)
	
	# Collision
	var collision = CollisionShape2D.new()
	var shape = CircleShape2D.new()
	shape.radius = 15
	collision.shape = shape
	add_child(collision)
	
	# Settings
	collision_layer = 32
	collision_mask = 2  # Players only
	
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if body is Player:
		match pickup_type:
			PickupType.HEALTH:
				body.heal(amount)
			PickupType.AMMO:
				body.add_ammo(int(amount))
		
		# Pickup effect
		var tween = create_tween()
		tween.tween_property(self, "scale", Vector2.ZERO, 0.1)
		tween.tween_callback(queue_free)
