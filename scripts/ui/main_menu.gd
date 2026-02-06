extends Control

## Menu: "the rules don't work anymore"
## After 3 seconds Start and Exit swap places

@onready var start_button: Button = $VBox/StartButton
@onready var settings_button: Button = $VBox/SettingsButton
@onready var exit_button: Button = $VBox/ExitButton
@onready var title_label: Label = $TitleLabel
@onready var background: VideoStreamPlayer = $Background

var swap_timer: float = 0.0
var buttons_swapped: bool = false
var title_glitch_timer: float = 0.0

func _ready() -> void:
	GameState.reset()
	start_button.pressed.connect(_on_start)
	settings_button.pressed.connect(_on_settings)
	exit_button.pressed.connect(_on_exit)
	
	# Loop background video
	if background:
		background.finished.connect(func(): background.play())
		background.play()

func _process(delta: float) -> void:
	if not buttons_swapped:
		swap_timer += delta
		if swap_timer >= 3.0:
			swap_buttons()
	
	title_glitch_timer += delta
	if title_glitch_timer >= 4.0:
		title_glitch_timer = 0.0
		glitch_title()

func swap_buttons() -> void:
	buttons_swapped = true
	var tween = create_tween()
	for i in 3:
		tween.tween_callback(func():
			start_button.modulate = Color(1, 0.3, 0.3, 1)
			exit_button.modulate = Color(0.3, 1, 0.3, 1)
		)
		tween.tween_interval(0.05)
		tween.tween_callback(func():
			start_button.modulate = Color.WHITE
			exit_button.modulate = Color.WHITE
		)
		tween.tween_interval(0.05)
	tween.tween_callback(func():
		start_button.text = "EXIT"
		exit_button.text = "START"
	)

func glitch_title() -> void:
	var original = "TU PRAVIDLA NE PLATIA"
	var glitched = ""
	for c in original:
		if randf() > 0.7:
			glitched += ["#", "@", "!", "?", "*", "&", "%"].pick_random()
		else:
			glitched += c
	title_label.text = glitched
	await get_tree().create_timer(0.15).timeout
	title_label.text = original

func _on_start() -> void:
	background.stop()
	SceneManager.change_scene("res://scenes/story/prologue.tscn")

func _on_settings() -> void:
	settings_button.text = "BROKEN"
	await get_tree().create_timer(0.5).timeout
	settings_button.text = "SETTINGS"

func _on_exit() -> void:
	get_tree().quit()
