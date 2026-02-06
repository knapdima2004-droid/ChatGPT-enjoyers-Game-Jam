extends Node2D

## Military Base — FINAL gameplay level
## The retransmitter is here. Waves at maximum.
## Player must find 3 code sources, enter code at console.
## Security alarms, HP system, escalating chaos, radio narration.
## After correct code → finale scene.

# ==== CODE SYSTEM ====
var correct_code: String = "4729"
var source_codes: Array[String] = []  # 3 codes: 2 correct, 1 incorrect
var sources_checked: Array[bool] = [false, false, false]
var code_entered: bool = false
var entered_code: String = ""
var input_active: bool = false
var _pending_finale: bool = false
var _finale_ending: String = ""

var alarm_active: bool = false
var alarm_timer: float = 0.0

# ==== RADIO NARRATION ====
var radio_messages: Array[Dictionary] = [
	{"trigger": "start", "text": "'...retransmitter signal at 94%... base systems failing...'", "color": Color(0.7, 0.9, 1, 1), "shown": false},
	{"trigger": "source1", "text": "'...security systems compromised... equipment malfunctioning...'", "color": Color(0.9, 0.8, 0.4, 1), "shown": false},
	{"trigger": "source2", "text": "'...wave interference distorting data... trust nothing...'", "color": Color(1, 0.6, 0.3, 1), "shown": false},
	{"trigger": "alarm", "text": "'...ALERT! Unauthorized access detected! Systems destabilizing...'", "color": Color(1, 0.3, 0.3, 1), "shown": false},
	{"trigger": "console", "text": "'...you're at the console... one chance... choose wisely...'", "color": Color(1, 0.5, 1, 1), "shown": false},
]
var radio_visible_timer: float = 0.0

# ==== TIMER ====
var level_timer: float = 180.0  # 3 minutes before retransmitter reaches critical
var timer_critical: bool = false
var timer_expired: bool = false

# ==== SCREEN SHAKE ====
var screen_shake: float = 0.0

# ==== SECURITY ZONES (areas that trigger alarm) ====
var security_zones: Array[Dictionary] = [
	{"pos": Vector2(1000, -200), "radius": 120.0},
	{"pos": Vector2(1600, 100), "radius": 100.0},
	{"pos": Vector2(2200, -100), "radius": 130.0},
]

# ==== UI ====
@onready var player: TopDownPlayer = $Player
@onready var dialogue_panel: Panel = $UI/DialoguePanel
@onready var dialogue_text: Label = $UI/DialoguePanel/DialogueText
@onready var objective_label: Label = $UI/ObjectiveLabel
@onready var glitch_overlay: ColorRect = $UI/GlitchOverlay
@onready var code_panel: Panel = $UI/CodePanel
@onready var code_input: Label = $UI/CodePanel/CodeInput
@onready var code_hint: Label = $UI/CodePanel/CodeHint
@onready var sources_label: Label = $UI/SourcesLabel
@onready var hp_bar: ProgressBar = $UI/HPBar
@onready var hp_label: Label = $UI/HPLabel
@onready var timer_label: Label = $UI/TimerLabel
@onready var radio_panel: PanelContainer = $UI/RadioPanel
@onready var radio_label: Label = $UI/RadioPanel/RadioLabel
@onready var death_screen: Control = $UI/DeathScreen
@onready var restart_level_btn: Button = $UI/DeathScreen/RestartLevelBtn
@onready var restart_game_btn: Button = $UI/DeathScreen/RestartGameBtn

func _ready() -> void:
	GameState.set_wave(GameState.WaveLevel.WAVE_HIGH)
	GameState.device_charge = 0  # Device discharged
	
	# Player setup — smaller on this map
	player.speed = 350.0
	player.scale = Vector2(0.7, 0.7)
	player.hp = 100.0
	player.max_hp = 100.0
	
	# Prevent getting stuck in tight map geometry
	player.safe_margin = 2.0  # Larger safe margin to escape tight corners
	var body_col = player.get_node("CollisionShape2D")
	if body_col and body_col.shape is CircleShape2D:
		body_col.shape.radius = 5.0  # Smaller collision (was 8) for tight corridors
	
	var interact_shape = player.get_node("InteractionArea/CollisionShape2D")
	if interact_shape and interact_shape.shape is CircleShape2D:
		interact_shape.shape.radius = 100.0
	
	# Camera setup
	if player.has_node("Camera2D"):
		var cam = player.get_node("Camera2D")
		cam.rotation_degrees = 0.0
		cam.offset = Vector2.ZERO
		cam.limit_smoothed = true
		cam.limit_left = -100
		cam.limit_top = -700
		cam.limit_right = 3000
		cam.limit_bottom = 800
	
	# Connect player signals
	player.hp_changed.connect(_on_hp_changed)
	player.died.connect(_on_player_died)
	
	dialogue_panel.visible = false
	code_panel.visible = false
	glitch_overlay.color = Color(0, 0, 0, 0)
	radio_panel.visible = false
	death_screen.visible = false
	
	# Death screen buttons
	restart_level_btn.pressed.connect(_on_restart_level)
	restart_game_btn.pressed.connect(_on_restart_game)
	
	# Generate codes: 2 correct + 1 fake
	var fake_code = str(randi() % 9000 + 1000)
	while fake_code == correct_code:
		fake_code = str(randi() % 9000 + 1000)
	
	var fake_index = randi() % 3
	for i in 3:
		if i == fake_index:
			source_codes.append(fake_code)
		else:
			source_codes.append(correct_code)
	
	objective_label.text = "Find the retransmitter shutdown code"
	update_sources_label()
	update_hp_ui(player.hp)
	
	# HP bar
	hp_bar.modulate = Color(0.9, 0.2, 0.2, 1)
	
	# Connect interactables
	$Interactables/Source1.on_interact.connect(_on_source1)
	$Interactables/Source2.on_interact.connect(_on_source2)
	$Interactables/Source3.on_interact.connect(_on_source3)
	$Interactables/Console.on_interact.connect(_on_console)
	
	# No guards — the base is empty, only wave interference remains
	
	# Create security zone visuals
	_create_security_zones()
	
	# Create alarm lights (red pulsing)
	_create_alarm_lights()
	
	# Initial radio after short delay
	await get_tree().create_timer(0.3).timeout
	show_dialogue("Military base. The retransmitter is here.\nI need the shutdown code — 3 terminals hold fragments.\nBut one of them is corrupted by the waves.\nThe interference is overwhelming... I must hurry.")
	
	await get_tree().create_timer(2.0).timeout
	_show_radio_by_trigger("start")

# =============================================
#  PROCESS
# =============================================

func _process(delta: float) -> void:
	if death_screen.visible or code_entered:
		return
	
	# === TIMER ===
	if not timer_expired:
		level_timer -= delta
		_update_timer_display()
		
		if level_timer <= 60 and not timer_critical:
			timer_critical = true
			timer_label.add_theme_color_override("font_color", Color(1, 0.3, 0.3, 1))
			_show_radio({"text": "'...ONE MINUTE! Retransmitter approaching critical mass!...'", "color": Color(1, 0, 0, 1)})
		
		if level_timer <= 0:
			timer_expired = true
			_on_timer_expired()
			return
	
	# === GLITCH ===
	_process_glitch(delta)
	
	# === SCREEN SHAKE ===
	_process_screen_shake(delta)
	
	# === ALARM ===
	if alarm_active:
		alarm_timer -= delta
		if alarm_timer <= 0:
			alarm_active = false
	
	# === SECURITY ZONE CHECK ===
	_check_security_zones()
	
	# === RADIO HIDE ===
	if radio_panel.visible:
		radio_visible_timer -= delta
		if radio_visible_timer <= 0:
			_hide_radio()

# =============================================
#  TIMER
# =============================================

func _update_timer_display() -> void:
	var mins = int(level_timer) / 60
	var secs = int(level_timer) % 60
	timer_label.text = "RETRANSMITTER: %d:%02d" % [mins, secs]
	
	# Pulse when critical
	if timer_critical:
		if int(level_timer * 2) % 2 == 0:
			timer_label.modulate = Color(1, 0.3, 0.3, 1)
		else:
			timer_label.modulate = Color(1, 1, 1, 1)

func _on_timer_expired() -> void:
	# Time's up — neutral ending (retransmitter reached critical, but player survives)
	player.is_active = false
	
	# Big screen shake + red flash
	screen_shake = 15.0
	var flash = create_tween()
	flash.tween_property(glitch_overlay, "color", Color(1, 0, 0, 0.8), 0.5)
	flash.tween_interval(1.0)
	flash.tween_property(glitch_overlay, "color", Color(0.1, 0, 0, 0.7), 1.0)
	flash.tween_callback(func():
		show_dialogue("Too late... The retransmitter reached critical mass.\nThe waves are permanent now. But you're still alive.\nSomehow.\n\n[Press E]")
		_pending_finale = true
		_finale_ending = "neutral"
	)

# =============================================
#  SECURITY ZONES (red light areas)
# =============================================

func _create_security_zones() -> void:
	for zone in security_zones:
		# Visual: red circle on floor
		var visual = ColorRect.new()
		visual.size = Vector2(zone["radius"] * 2, zone["radius"] * 2)
		visual.position = zone["pos"] - Vector2(zone["radius"], zone["radius"])
		visual.color = Color(1, 0, 0, 0.08)
		visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
		visual.z_index = -1
		add_child(visual)

func _check_security_zones() -> void:
	if alarm_active:
		return
	for zone in security_zones:
		var dist = player.global_position.distance_to(zone["pos"])
		if dist < zone["radius"]:
			_trigger_alarm()
			break

func _trigger_alarm() -> void:
	if alarm_active:
		return
	alarm_active = true
	alarm_timer = 8.0
	
	# Red flash
	screen_shake = 5.0
	var flash = create_tween()
	flash.tween_property(glitch_overlay, "color", Color(1, 0, 0, 0.5), 0.2)
	flash.tween_property(glitch_overlay, "color", Color(0, 0, 0, 0), 0.8)
	
	_show_radio_by_trigger("alarm")

# =============================================
#  ALARM LIGHTS (visual atmosphere)
# =============================================

func _create_alarm_lights() -> void:
	var light_positions = [
		Vector2(300, -300), Vector2(700, -400), Vector2(1100, -350),
		Vector2(1600, -300), Vector2(2100, -200), Vector2(400, 500),
		Vector2(900, 550), Vector2(1400, 100), Vector2(2000, 400),
	]
	
	for i in light_positions.size():
		var light = ColorRect.new()
		light.size = Vector2(12, 12)
		light.position = light_positions[i] - Vector2(6, 6)
		light.color = Color(1, 0.1, 0.1, 0.7)
		light.mouse_filter = Control.MOUSE_FILTER_IGNORE
		light.z_index = 3
		add_child(light)
		
		# Pulse animation (staggered)
		var tween = create_tween().set_loops(40)
		tween.tween_interval(i * 0.15)  # Stagger
		tween.tween_property(light, "color:a", 0.9, 0.5)
		tween.tween_property(light, "color:a", 0.2, 0.5)

# =============================================
#  SOURCE INTERACTIONS
# =============================================

func _on_source1(_player_node: TopDownPlayer) -> void:
	sources_checked[0] = true
	update_sources_label()
	
	var display_code = source_codes[0]
	if GameState.wave_pulse_active:
		display_code = glitch_code(display_code)
	
	show_dialogue("Wall screen flickering:\nAccess code — " + display_code + "\n\n[Source 1 checked]")
	_show_radio_by_trigger("source1")

func _on_source2(_player_node: TopDownPlayer) -> void:
	sources_checked[1] = true
	update_sources_label()
	
	var display_code = source_codes[1]
	if GameState.wave_pulse_active:
		display_code = glitch_code(display_code)
	
	show_dialogue("A crumpled note on the floor:\n'If you're reading this — code is " + display_code + "'\n'Don't trust the terminal.'\n\n[Source 2 checked]")
	_show_radio_by_trigger("source2")

func _on_source3(_player_node: TopDownPlayer) -> void:
	sources_checked[2] = true
	update_sources_label()
	
	var display_code = source_codes[2]
	if GameState.wave_pulse_active:
		display_code = glitch_code(display_code)
	
	show_dialogue("Terminal log (last entry):\n> RETRANSMITTER_CODE = " + display_code + "\n> WARNING: data integrity compromised\n\n[Source 3 checked]")

func glitch_code(code: String) -> String:
	var result = ""
	for c in code:
		if randf() > 0.7:
			result += str(randi() % 10)
		else:
			result += c
	return result

# =============================================
#  CONSOLE
# =============================================

func _on_console(_player_node: TopDownPlayer) -> void:
	if code_entered:
		return
	
	var checked = sources_checked.count(true)
	if checked < 2:
		show_dialogue("Console requires authorization.\nFind at least 2 code sources first!\nSearch the terminals around the base.")
		return
	
	_show_radio_by_trigger("console")
	open_console()

func open_console() -> void:
	code_panel.visible = true
	entered_code = ""
	code_input.text = "_ _ _ _"
	input_active = true
	player.is_active = false
	
	# Form the hint
	var hint = "=== FOUND CODES ===\n"
	for i in 3:
		if sources_checked[i]:
			hint += "Source " + str(i + 1) + ": " + source_codes[i] + "\n"
		else:
			hint += "Source " + str(i + 1) + ": ???\n"
	hint += "\n⚠ ONE SOURCE IS CORRUPTED ⚠\nEnter 4-digit code. ESC to close."
	code_hint.text = hint

func close_console() -> void:
	code_panel.visible = false
	input_active = false
	player.is_active = true

func check_code() -> void:
	input_active = false
	
	if entered_code == correct_code:
		# Correct code — GOOD ENDING
		code_entered = true
		code_panel.visible = false
		
		objective_label.text = "RETRANSMITTER SHUTTING DOWN"
		timer_label.text = "RETRANSMITTER: OFFLINE"
		timer_label.add_theme_color_override("font_color", Color(0.3, 1, 0.3, 1))
		
		# Waves subside
		GameState.set_wave(GameState.WaveLevel.NORMAL)
		
		# Epic shutdown sequence
		var shutdown = create_tween()
		shutdown.tween_property(glitch_overlay, "color", Color(0, 0.3, 0.1, 0.4), 0.5)
		shutdown.tween_interval(1.0)
		shutdown.tween_property(glitch_overlay, "color", Color(0, 0, 0, 0), 1.5)
		shutdown.tween_callback(func():
			show_dialogue("CODE ACCEPTED.\n\nRetransmitter shutting down...\nWaves subsiding. Reality stabilizing.\nThe interference is fading...\n\nYou did it.\n\n[Press E]")
			_pending_finale = true
			_finale_ending = "good"
		)
		
		screen_shake = 8.0
	else:
		# Wrong code — punishment
		entered_code = ""
		code_input.text = "ERROR"
		
		# Trigger alarm
		_trigger_alarm()
		
		# Damage player slightly
		player.take_damage(10.0, Vector2.ZERO)
		
		# Glitch punishment
		var flash = create_tween()
		flash.tween_property(glitch_overlay, "color", Color(1, 0, 0, 0.6), 0.2)
		flash.tween_property(glitch_overlay, "color", Color(0, 0, 0, 0), 0.5)
		
		# Lose 10 seconds
		level_timer = max(0, level_timer - 10.0)
		
		await get_tree().create_timer(1.0).timeout
		code_input.text = "_ _ _ _"
		input_active = true

# =============================================
#  INPUT
# =============================================

func _input(event: InputEvent) -> void:
	if death_screen.visible:
		return
	
	if dialogue_panel.visible and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		hide_dialogue()
		get_viewport().set_input_as_handled()
		if _pending_finale:
			_pending_finale = false
			go_to_finale(_finale_ending)
		return
	
	# Code input on console
	if input_active and code_panel.visible:
		if event is InputEventKey and event.pressed and not event.is_echo():
			var key = event.keycode
			# Digits 0-9
			if key >= KEY_0 and key <= KEY_9:
				var digit = str(key - KEY_0)
				entered_code += digit
				code_input.text = entered_code
				
				if entered_code.length() >= 4:
					check_code()
			elif key == KEY_BACKSPACE and entered_code.length() > 0:
				entered_code = entered_code.substr(0, entered_code.length() - 1)
				code_input.text = entered_code if entered_code.length() > 0 else "_ _ _ _"
			elif key == KEY_ESCAPE:
				close_console()

# =============================================
#  GLITCH / VISUAL
# =============================================

func _process_glitch(_delta: float) -> void:
	if GameState.wave_state != GameState.WaveLevel.NORMAL:
		if GameState.wave_pulse_active:
			glitch_overlay.color = Color(randf() * 0.5, 0, randf() * 0.4, 0.35)
		elif alarm_active:
			# Red flicker during alarm
			if randi() % 10 == 0:
				glitch_overlay.color = Color(0.8, 0, 0, 0.3)
			else:
				glitch_overlay.color.a = lerp(glitch_overlay.color.a, 0.0, 0.05)
		elif randi() % 40 == 0:
			glitch_overlay.color = Color(randf() * 0.3, 0, randf() * 0.2, 0.2)
		else:
			glitch_overlay.color.a = lerp(glitch_overlay.color.a, 0.0, 0.08)
	else:
		glitch_overlay.color.a = lerp(glitch_overlay.color.a, 0.0, 0.15)

func _process_screen_shake(delta: float) -> void:
	var target_shake = 1.5
	if alarm_active:
		target_shake = 4.0
	if timer_critical:
		target_shake = max(target_shake, 2.5)
	
	screen_shake = lerp(screen_shake, target_shake, delta * 2.0)
	
	if player.has_node("Camera2D") and screen_shake > 0.3:
		var cam = player.get_node("Camera2D")
		cam.offset = Vector2(
			randf_range(-screen_shake, screen_shake),
			randf_range(-screen_shake, screen_shake)
		)

# =============================================
#  RADIO
# =============================================

func _show_radio_by_trigger(trigger: String) -> void:
	for msg in radio_messages:
		if msg["trigger"] == trigger and not msg["shown"]:
			msg["shown"] = true
			_show_radio(msg)
			break

func _show_radio(msg: Dictionary) -> void:
	radio_label.text = "📻 " + msg["text"]
	radio_label.add_theme_color_override("font_color", msg["color"])
	radio_panel.visible = true
	radio_panel.modulate = Color(1, 1, 1, 0)
	radio_visible_timer = 5.0
	
	var tween = create_tween()
	tween.tween_property(radio_panel, "modulate:a", 1.0, 0.4)

func _hide_radio() -> void:
	var tween = create_tween()
	tween.tween_property(radio_panel, "modulate:a", 0.0, 0.5)
	tween.tween_callback(func(): radio_panel.visible = false)

# =============================================
#  HP / DEATH
# =============================================

func _on_hp_changed(new_hp: float) -> void:
	update_hp_ui(new_hp)

func _on_player_died() -> void:
	player.is_active = false
	
	death_screen.visible = true
	death_screen.modulate = Color(1, 1, 1, 0)
	var fade = create_tween()
	fade.tween_property(death_screen, "modulate:a", 1.0, 0.6)

func _on_restart_level() -> void:
	SceneManager.change_scene("res://scenes/levels/military_base.tscn")

func _on_restart_game() -> void:
	GameState.reset()
	SceneManager.change_scene("res://scenes/ui/main_menu.tscn")

func update_hp_ui(hp_val: float) -> void:
	hp_bar.value = hp_val
	hp_bar.max_value = player.max_hp
	hp_label.text = "HP: " + str(int(hp_val))
	
	if hp_val > 60:
		hp_bar.modulate = Color(0.3, 0.8, 0.3, 1)
	elif hp_val > 30:
		hp_bar.modulate = Color(0.9, 0.7, 0.2, 1)
	else:
		hp_bar.modulate = Color(0.9, 0.2, 0.2, 1)

# =============================================
#  SOURCES UI
# =============================================

func update_sources_label() -> void:
	var checked = sources_checked.count(true)
	sources_label.text = "Sources: " + str(checked) + "/3"

# =============================================
#  DIALOGUE
# =============================================

func show_dialogue(text: String) -> void:
	dialogue_panel.visible = true
	dialogue_text.text = text
	player.is_active = false

func hide_dialogue() -> void:
	dialogue_panel.visible = false
	# Only keep player locked if code console is actually open
	if not code_panel.visible:
		player.is_active = true
		input_active = false  # Safety reset

# =============================================
#  TRANSITION
# =============================================

func go_to_finale(ending_type: String) -> void:
	if player.has_node("Camera2D"):
		player.get_node("Camera2D").offset = Vector2.ZERO
	
	GameState.set_chapter(GameState.Chapter.FINALE)
	GameState.set_meta("ending_type", ending_type)
	SceneManager.change_scene("res://scenes/story/finale.tscn")
