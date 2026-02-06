extends Node2D
class_name ZombieSpawner

@export var zombie_scene: PackedScene
@export var spawn_interval: float = 5.0
@export var max_zombies: int = 15
@export var spawn_radius: float = 50.0
@export var enabled: bool = true

var spawn_timer: float = 0.0
var spawned_zombies: int = 0

func _ready() -> void:
	if not zombie_scene:
		zombie_scene = preload("res://scenes/enemies/zombie.tscn")
	
	# Spawner visual (for debugging, can be removed)
	var marker = ColorRect.new()
	marker.color = Color(0.8, 0.2, 0.8, 0.3)
	marker.size = Vector2(20, 20)
	marker.position = Vector2(-10, -10)
	add_child(marker)

func _process(delta: float) -> void:
	if not enabled:
		return
	
	# Count alive zombies
	var alive_zombies = get_tree().get_nodes_in_group("zombies").size()
	
	if alive_zombies >= max_zombies:
		return
	
	spawn_timer += delta
	if spawn_timer >= spawn_interval:
		spawn_timer = 0.0
		spawn_zombie()

func spawn_zombie() -> void:
	var zombie = zombie_scene.instantiate()
	
	# Random position within radius
	var angle = randf() * TAU
	var distance = randf() * spawn_radius
	var offset = Vector2(cos(angle), sin(angle)) * distance
	
	zombie.global_position = global_position + offset
	get_tree().current_scene.add_child(zombie)
	spawned_zombies += 1
