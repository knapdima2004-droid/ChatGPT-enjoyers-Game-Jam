extends Node

## Scene transition manager

signal transition_started()
signal transition_finished()

var transition_overlay: ColorRect = null

func _ready() -> void:
	# Create overlay for transitions
	var canvas = CanvasLayer.new()
	canvas.layer = 100
	add_child(canvas)
	
	transition_overlay = ColorRect.new()
	transition_overlay.color = Color(0, 0, 0, 0)
	transition_overlay.anchors_preset = Control.PRESET_FULL_RECT
	transition_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(transition_overlay)

## Smooth transition to scene
func change_scene(scene_path: String, duration: float = 0.5) -> void:
	transition_started.emit()
	
	# Fade out
	var tween = create_tween()
	tween.tween_property(transition_overlay, "color:a", 1.0, duration)
	await tween.finished
	
	# Change scene
	get_tree().change_scene_to_file(scene_path)
	
	# Fade in
	await get_tree().process_frame
	await get_tree().process_frame
	var tween2 = create_tween()
	tween2.tween_property(transition_overlay, "color:a", 0.0, duration)
	await tween2.finished
	
	transition_finished.emit()

## Transition with glitch effect
func change_scene_glitch(scene_path: String) -> void:
	transition_started.emit()
	
	# Quick flickers
	for i in 3:
		transition_overlay.color = Color(1, 0, 0, 0.3)
		await get_tree().create_timer(0.05).timeout
		transition_overlay.color = Color(0, 0, 0, 0)
		await get_tree().create_timer(0.05).timeout
	
	# Fade out
	var tween = create_tween()
	tween.tween_property(transition_overlay, "color", Color(0, 0, 0, 1), 0.3)
	await tween.finished
	
	get_tree().change_scene_to_file(scene_path)
	
	await get_tree().process_frame
	await get_tree().process_frame
	var tween2 = create_tween()
	tween2.tween_property(transition_overlay, "color:a", 0.0, 0.3)
	await tween2.finished
	
	transition_finished.emit()
