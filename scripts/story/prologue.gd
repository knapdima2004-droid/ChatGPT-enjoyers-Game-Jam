extends Control

## Prologue: cutscenes with video (OGV) and escalating glitch

var slides: Array[Dictionary] = [
	{"video": "res://animated-screen/retranslator-after-menu.ogv", "text": "Military base 'Object-7'. A secret experiment with a frequency retransmitter.", "glitch": 0.0},
	{"video": "res://animated-screen/retranslator_experiment.ogv", "text": "Scientists tried to create a perception control device.\nThe frequencies were supposed to suppress aggression.", "glitch": 0.0},
	{"video": "res://animated-screen/Retranslator_boom.ogv", "text": "But something went wrong. The resonance spiraled out of control.", "glitch": 0.2},
	{"video": "res://animated-screen/military_after_boom.ogv", "text": "An explosion. The retransmitter began broadcasting waves at maximum power.", "glitch": 0.4},
	{"video": "res://animated-screen/Chaos_in_street.ogv", "text": "The waves spread to nearby cities.\nPeople began to behave... differently.", "glitch": 0.5},
	{"video": "res://animated-screen/guys_run.ogv", "text": "Aggression. Panic. Looting. Chaos.\nThe world is going insane.", "glitch": 0.7},
	{"video": "res://animated-screen/Profesor_work_first.ogv", "text": "But one man knew what to do.", "glitch": 0.3},
	{"video": "res://animated-screen/profesor_work_show_tv.ogv", "text": "Breaking news: 'Do not leave your shelters.\nWe repeat — do not trust your senses.'", "glitch": 0.5},
	{"video": "res://animated-screen/profesor_Show_on_map.ogv", "text": "Engineer Alexei Volkov.\nFormer employee of 'Object-7'.", "glitch": 0.1},
	{"video": "res://animated-screen/profesor_open_dor.ogv", "text": "He could hear the waves. Feel their influence.\nBut he knew how the retransmitter worked.", "glitch": 0.2},
	{"video": "res://animated-screen/posle_otkritia_dveri_pered_nachalom_game.ogv", "text": "Alexei slammed the door. Waves rage outside.\n'I need to build a device... suppress these frequencies.\nThe parts are in the storage. I must act now.'", "glitch": 0.1},
]

var current_slide: int = -1
var text_revealing: bool = false
var text_speed: float = 35.0
var revealed_chars: float = 0.0
var current_text: String = ""

@onready var background: VideoStreamPlayer = $Background
@onready var text_label: Label = $TextPanel/TextLabel
@onready var glitch_overlay: ColorRect = $GlitchOverlay
@onready var continue_label: Label = $ContinueLabel
@onready var skip_button: Button = $SkipButton

func _ready() -> void:
	glitch_overlay.color = Color(0, 0, 0, 0)
	background.finished.connect(_on_video_finished)
	skip_button.pressed.connect(go_to_next_scene)
	show_next_slide()

func _on_video_finished() -> void:
	background.play()

func _process(delta: float) -> void:
	if text_revealing:
		revealed_chars += text_speed * delta
		var chars = int(revealed_chars)
		if chars >= current_text.length():
			text_label.text = current_text
			text_revealing = false
			continue_label.visible = true
		else:
			text_label.text = current_text.substr(0, chars)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		go_to_next_scene()
		return
	
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		if text_revealing:
			text_label.text = current_text
			text_revealing = false
			continue_label.visible = true
		else:
			show_next_slide()

func show_next_slide() -> void:
	current_slide += 1
	
	if current_slide >= slides.size():
		go_to_next_scene()
		return
	
	var slide = slides[current_slide]
	
	# Load and play video
	var stream = load(slide["video"])
	if stream:
		background.stream = stream
		background.play()
	
	# Text
	current_text = slide["text"]
	revealed_chars = 0.0
	text_label.text = ""
	text_revealing = true
	continue_label.visible = false
	
	# Glitch
	var glitch = slide.get("glitch", 0.0)
	if glitch > 0:
		apply_glitch(glitch)

func apply_glitch(intensity: float) -> void:
	var tween = create_tween()
	var count = int(intensity * 8) + 1
	for i in count:
		tween.tween_callback(func():
			glitch_overlay.color = Color(randf() * 0.5, 0, randf() * 0.4, intensity * 0.5)
		)
		tween.tween_interval(0.03 + randf() * 0.04)
	
	tween.tween_callback(func():
		glitch_overlay.color = Color(0, 0, 0, 0)
	)

func go_to_next_scene() -> void:
	background.stop()
	GameState.set_chapter(GameState.Chapter.BASEMENT_INTRO)
	SceneManager.change_scene("res://scenes/levels/basement_intro.tscn")
