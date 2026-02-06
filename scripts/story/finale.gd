extends Control

## Final scene — cutscenes and multiple endings

var ending_type: String = "good"  # good, neutral, bad
var slide_index: int = 0
var slides: Array[Dictionary] = []
var text_revealed: float = 0.0
var text_speed: float = 40.0
var slide_text_done: bool = false

@onready var background: ColorRect = $Background
@onready var text_label: Label = $TextPanel/TextLabel
@onready var continue_label: Label = $ContinueLabel
@onready var title_label: Label = $TitleLabel
@onready var glitch_overlay: ColorRect = $GlitchOverlay

func _ready() -> void:
	# Determine ending type
	if GameState.has_meta("ending_type"):
		ending_type = GameState.get_meta("ending_type")
	
	continue_label.visible = false
	glitch_overlay.color = Color(0, 0, 0, 0)
	title_label.visible = false
	
	# Build slides based on ending type
	match ending_type:
		"good":
			setup_good_ending()
		"neutral":
			setup_neutral_ending()
		_:
			setup_good_ending()
	
	show_slide(0)

func setup_good_ending() -> void:
	slides = [
		{
			"text": "The retransmitter is shut down.\n\nThe waves that distorted reality begin to fade.\nThe world slowly returns to normal.",
			"bg_color": Color(0.05, 0.05, 0.1, 1),
			"glitch": 0.0
		},
		{
			"text": "The rules that were broken — work again.\nDoors lead where they should.\nCorridors have an end.\nInterfaces don't lie.",
			"bg_color": Color(0.05, 0.08, 0.12, 1),
			"glitch": 0.0
		},
		{
			"text": "But the question remains:\nif rules can be broken...\n\n...were they ever real?",
			"bg_color": Color(0.08, 0.05, 0.12, 1),
			"glitch": 0.1
		},
		{
			"text": "The engineer walks away.\nBehind him — the base, the city, the storage.\nAll the places where reality was broken.\n\nAhead — a world that needs fixing.",
			"bg_color": Color(0.1, 0.1, 0.15, 1),
			"glitch": 0.0
		},
		{
			"text": "",
			"bg_color": Color(0, 0, 0, 1),
			"glitch": 0.0,
			"title": "TU PRAVIDLA NE PLATIA"
		},
		{
			"text": "Thanks for playing!\n\nGame Jam 2026\n\nHere the rules don't apply.",
			"bg_color": Color(0, 0, 0, 1),
			"glitch": 0.05,
			"title": ""
		}
	]

func setup_neutral_ending() -> void:
	slides = [
		{
			"text": "Time ran out.\nThe retransmitter reached critical mass.\n\nThe waves are permanent now...",
			"bg_color": Color(0.1, 0.02, 0.02, 1),
			"glitch": 0.3
		},
		{
			"text": "The world keeps breaking.\nRules have ceased to exist.\n\nBut the engineer is alive. And he won't give up.",
			"bg_color": Color(0.08, 0.05, 0.08, 1),
			"glitch": 0.4
		},
		{
			"text": "Maybe next time...\n\nSomeday the rules will return.\nOr not.",
			"bg_color": Color(0.05, 0.05, 0.1, 1),
			"glitch": 0.2
		},
		{
			"text": "",
			"bg_color": Color(0, 0, 0, 1),
			"glitch": 0.3,
			"title": "TU PRAVIDLA NE PLATIA"
		},
		{
			"text": "THE END?\n\nGame Jam 2026",
			"bg_color": Color(0, 0, 0, 1),
			"glitch": 0.1
		}
	]

func show_slide(index: int) -> void:
	if index >= slides.size():
		return_to_menu()
		return
	
	slide_index = index
	var slide = slides[index]
	
	text_revealed = 0.0
	slide_text_done = false
	continue_label.visible = false
	
	# Background
	background.color = slide["bg_color"]
	
	# Text
	if slide["text"].length() > 0:
		text_label.text = ""
		text_label.visible = true
	else:
		text_label.visible = false
	
	# Title
	if slide.has("title") and slide["title"] != "":
		title_label.text = slide["title"]
		title_label.visible = true
	else:
		title_label.visible = false

func _process(delta: float) -> void:
	if slide_index >= slides.size():
		return
	
	var slide = slides[slide_index]
	
	# Gradual text reveal
	if not slide_text_done and slide["text"].length() > 0:
		text_revealed += delta * text_speed
		var chars = int(text_revealed)
		if chars >= slide["text"].length():
			text_label.text = slide["text"]
			slide_text_done = true
			continue_label.visible = true
		else:
			text_label.text = slide["text"].substr(0, chars)
	elif slide["text"].length() == 0:
		slide_text_done = true
		continue_label.visible = true
	
	# Glitch effect
	var glitch_level = slide.get("glitch", 0.0)
	if glitch_level > 0 and randi() % int(max(5, 30 - glitch_level * 50)) == 0:
		glitch_overlay.color = Color(randf() * 0.5, 0, randf() * 0.4, glitch_level)
	else:
		glitch_overlay.color.a = lerp(glitch_overlay.color.a, 0.0, 0.08)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		if not slide_text_done:
			# Skip text animation
			var slide = slides[slide_index]
			text_label.text = slide["text"]
			slide_text_done = true
			continue_label.visible = true
		else:
			# Next slide
			show_slide(slide_index + 1)
	
	if event.is_action_pressed("ui_cancel"):
		return_to_menu()

func return_to_menu() -> void:
	GameState.reset()
	SceneManager.change_scene("res://scenes/ui/main_menu.tscn")
