extends Control
class_name CutscenePlayer

## Cutscene system: slides with text and glitch effects

@export var slides: Array[CutsceneSlide] = []
@export var next_scene_path: String = ""
@export var auto_advance_time: float = 0.0  # 0 = wait for click

var current_slide: int = -1
var text_revealing: bool = false
var text_speed: float = 30.0  # Characters per second
var revealed_chars: float = 0.0
var current_text: String = ""

@onready var background: TextureRect = $Background
@onready var text_label: RichTextLabel = $TextPanel/TextLabel
@onready var glitch_overlay: ColorRect = $GlitchOverlay
@onready var continue_label: Label = $ContinueLabel

func _ready() -> void:
	# Start with the first slide
	show_next_slide()

func _process(delta: float) -> void:
	# Print text character by character
	if text_revealing:
		revealed_chars += text_speed * delta
		var chars = int(revealed_chars)
		if chars >= current_text.length():
			text_label.text = current_text
			text_revealing = false
			continue_label.visible = true
		else:
			text_label.text = current_text.substr(0, chars)
	
	# Glitch effect during wave
	if GameState.wave_state != GameState.WaveLevel.NORMAL:
		var intensity = 0.1 if GameState.wave_state == GameState.WaveLevel.WAVE_LOW else 0.3
		if randi() % 30 == 0:
			glitch_overlay.color = Color(randf() * 0.3, 0, randf() * 0.3, intensity)
		else:
			glitch_overlay.color = Color(0, 0, 0, 0)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") or (event is InputEventMouseButton and event.pressed):
		if text_revealing:
			# Show all text instantly
			text_label.text = current_text
			text_revealing = false
			continue_label.visible = true
		else:
			show_next_slide()

func show_next_slide() -> void:
	current_slide += 1
	
	if current_slide >= slides.size():
		# End of cutscene
		finish()
		return
	
	var slide = slides[current_slide]
	
	# Background
	if slide.background:
		background.texture = slide.background
	
	# Text
	current_text = slide.text
	revealed_chars = 0.0
	text_label.text = ""
	text_revealing = true
	continue_label.visible = false
	
	# Glitch on specific slides
	if slide.glitch_intensity > 0:
		apply_glitch(slide.glitch_intensity)

func apply_glitch(intensity: float) -> void:
	# Brief glitch effect
	var tween = create_tween()
	for i in int(intensity * 5):
		tween.tween_callback(func():
			glitch_overlay.color = Color(randf() * 0.5, 0, randf() * 0.3, 0.4)
		)
		tween.tween_interval(0.03)
		tween.tween_callback(func():
			glitch_overlay.color = Color(0, 0, 0, 0)
		)
		tween.tween_interval(0.05)

func finish() -> void:
	if next_scene_path != "":
		SceneManager.change_scene(next_scene_path)
	else:
		print("[CutscenePlayer] No next scene set!")
