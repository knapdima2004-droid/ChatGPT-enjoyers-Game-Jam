extends Node2D

## Storage: "The rules don't apply here"
## Mechanics: timer (waves destabilize objects), inventory glitch,
## non-Euclidean door, radio narrative, inversion, camera rotation,
## crate teleportation, speed changes, screen shake

# ==== ITEMS ====
var items_to_collect: Array[String] = ["Coil", "Capacitor", "CopperWire", "BatteryCell", "ShieldPlate", "CircuitBoard"]
var items_russian: Dictionary = {
	"Coil": "Coil",
	"Capacitor": "Capacitor",
	"CopperWire": "Copper Wire",
	"BatteryCell": "Battery Cell",
	"ShieldPlate": "Shield Plate",
	"CircuitBoard": "Circuit Board"
}
var items_collected: int = 0

# ==== ROUND TIMER ====
var round_time_max: float = 90.0    # Seconds per round
var round_time: float = 90.0
var round_number: int = 1
var timer_active: bool = false

# ==== WAVES ====
var wave_timer: float = 0.0
var wave_escalation: int = 0
var pressure_meter: float = 0.0
var pressure_max: float = 100.0

# ==== NON-EUCLIDEAN DOOR ====
var door_loop_count: int = 0
var is_looping: bool = false

# ==== RADIO ====
var radio_messages: Array[Dictionary] = [
	{"time": 8.0,   "text": "'...wave activity in the storage zone — 47%... rising...'", "color": Color(0.7, 0.9, 1, 1)},
	{"time": 22.0,  "text": "'...warning: unstable objects are subject to phase reset...'", "color": Color(0.9, 0.8, 0.4, 1)},
	{"time": 38.0,  "text": "'...72%... spatial anomalies detected within the perimeter...'", "color": Color(1, 0.7, 0.3, 1)},
	{"time": 55.0,  "text": "'...do not trust your senses... controls may be disrupted...'", "color": Color(1, 0.5, 0.3, 1)},
	{"time": 70.0,  "text": "'...89%... the laws of physics are losing stability in this zone...'", "color": Color(1, 0.3, 0.3, 1)},
	{"time": 82.0,  "text": "'...a̷n̸y̶o̷n̸e̵ ̵l̴i̷s̸t̷e̸n̷i̵n̶g̵?̶ ̵t̸h̸e̷ ̵r̸u̷l̶e̵s̷ ̶d̸o̵n̶'̵t̷ ̸a̵p̶p̸l̵y̷...'", "color": Color(1, 0.2, 0.2, 1)},
]
var radio_index: int = 0
var radio_visible_timer: float = 0.0
var radio_display_duration: float = 5.0

# ==== INVENTORY GLITCH ====
var glitch_timer: float = 0.0
var glitch_interval: float = 4.0
var inventory_is_glitched: bool = false

# ==== "THE RULES DON'T APPLY" ====
var rules_broken: bool = false
var camera_rotation: float = 0.0
var camera_target_rotation: float = 0.0
var color_shift_active: bool = false
var inversion_active: bool = false
var rule_break_events: Array[Dictionary] = []
var rule_event_index: int = 0
var rule_break_label_timer: float = 0.0

# ==== CRATE TELEPORTATION ====
var container_teleport_timer: float = 0.0
var container_teleport_interval: float = 15.0  # Every 15s one crate jumps

# ==== SPEED / SHAKE ====
var speed_change_timer: float = 0.0
var original_speed: float = 450.0
var screen_shake_amount: float = 0.0

# ==== INTRO DIALOGUES ====
var intro_dialogues: Array[String] = [
	"Storage of 'Object-7'. The waves have already penetrated here...\nI can feel the air trembling.",
	"The device parts are somewhere in the crates on the shelves.\nBut the waves destabilize matter — objects 'phase out'.",
	"If I don't collect everything in one cycle —\nthe wave will reset unsecured objects to their original positions.",
	"Time is limited. With each wave — there's less of it.\nI must hurry. And not trust what I see."
]
var intro_index: int = 0
var intro_phase: bool = true

# ==== SAVING INITIAL POSITIONS ====
var container_start_positions: Dictionary = {}

# ==== UI ====
@onready var player: TopDownPlayer = $Player
@onready var objective_panel: PanelContainer = $UI/ObjectivePanel
@onready var objective_label: Label = $UI/ObjectivePanel/ObjectiveLabel
@onready var item_list_panel: PanelContainer = $UI/ItemListPanel
@onready var item_list_label: Label = $UI/ItemListPanel/ItemList
@onready var timer_bar: ProgressBar = $UI/TimerBar
@onready var timer_label: Label = $UI/TimerLabel
@onready var wave_indicator: Label = $UI/WaveIndicator
@onready var dialogue_panel: PanelContainer = $UI/DialoguePanel
@onready var dialogue_text: Label = $UI/DialoguePanel/DialogueText
@onready var glitch_overlay: ColorRect = $UI/GlitchOverlay
@onready var radio_panel: PanelContainer = $UI/RadioPanel
@onready var radio_label: Label = $UI/RadioPanel/RadioLabel
@onready var rule_break_label: Label = $UI/RuleBreakLabel

func _ready() -> void:
	GameState.set_wave(GameState.WaveLevel.NORMAL)
	GameState.item_collected.connect(_on_item_collected)
	
	original_speed = 450.0
	player.speed = original_speed
	
	# Camera limits to stay within the storage map
	if player.has_node("Camera2D"):
		var cam = player.get_node("Camera2D")
		cam.rotation_degrees = 0.0
		cam.offset = Vector2.ZERO
		cam.limit_smoothed = true
		cam.limit_left = 0
		cam.limit_top = 0
		cam.limit_right = 2500
		cam.limit_bottom = 1600
	
	var interact_shape = player.get_node("InteractionArea/CollisionShape2D")
	if interact_shape and interact_shape.shape is CircleShape2D:
		interact_shape.shape.radius = 100.0
	
	# Save initial container positions
	for container in get_tree().get_nodes_in_group("containers"):
		container_start_positions[container.name] = container.global_position
	
	update_item_list()
	set_objective("Search the storage — find 6 parts")
	wave_indicator.text = ""
	glitch_overlay.color = Color(0, 0, 0, 0)
	radio_panel.visible = false
	rule_break_label.visible = false
	
	# Timer (hidden until intro ends)
	round_time = round_time_max
	timer_bar.max_value = round_time_max
	timer_bar.value = round_time_max
	timer_bar.visible = false
	timer_label.visible = false
	timer_active = false
	
	# Door — always visible
	if has_node("ExitDoor"):
		$ExitDoor.visible = true
		$ExitDoor.on_interact.connect(_on_exit_interact)
	
	# Set up "rule break" events
	_setup_rule_break_events()
	
	# Intro dialogue sequence (explaining the timer through the story)
	await get_tree().create_timer(0.5).timeout
	intro_index = 0
	intro_phase = true
	show_dialogue(intro_dialogues[0])

func _setup_rule_break_events() -> void:
	# "Rule break" events — tied to remaining time
	# The more rounds — the earlier the chaos begins
	var offset = min((round_number - 1) * 5.0, 20.0)  # Accelerate each round
	
	rule_break_events = [
		{"time_left": 65.0 + offset, "type": "hint", "text": "Waves intensifying..."},
		{"time_left": 55.0 + offset, "type": "camera_tilt", "angle": 5.0},
		{"time_left": 50.0 + offset, "type": "speed_chaos", "text": "SPEED UNSTABLE"},
		{"time_left": 45.0 + offset, "type": "invert_controls", "duration": 8.0, "text": "CONTROLS INVERTED"},
		{"time_left": 38.0 + offset, "type": "camera_tilt", "angle": -12.0},
		{"time_left": 33.0 + offset, "type": "teleport_all", "text": "CRATES RELOCATING"},
		{"time_left": 28.0 + offset, "type": "color_shift"},
		{"time_left": 25.0 + offset, "type": "camera_flip", "text": "UP IS DOWN"},
		{"time_left": 20.0 + offset, "type": "invert_controls", "duration": 6.0, "text": "← IS → , ↑ IS ↓"},
		{"time_left": 15.0, "type": "camera_tilt", "angle": 180.0},
		{"time_left": 10.0, "type": "everything", "text": "THE RULES DON'T APPLY HERE"},
	]
	
	# Filter: remove events whose time exceeds the max round time
	rule_break_events = rule_break_events.filter(func(e): return e["time_left"] <= round_time)

func _process(delta: float) -> void:
	wave_timer += delta
	
	# === ROUND TIMER ===
	if timer_active:
		round_time -= delta
		timer_bar.value = round_time
		_update_timer_display()
		
		if round_time <= 0:
			_on_timer_expired()
	
	# === WAVE ESCALATION ===
	if wave_escalation == 0 and (wave_timer > 25.0 or items_collected >= 2):
		trigger_wave_low()
	elif wave_escalation == 1 and (wave_timer > 55.0 or items_collected >= 4):
		trigger_wave_high()
	
	# === PRESSURE ===
	if GameState.wave_state == GameState.WaveLevel.WAVE_HIGH:
		pressure_meter += delta * 3.0
		if pressure_meter >= pressure_max:
			pressure_meter = 0.0
			stun_player()
	
	# === INVENTORY GLITCH ===
	if GameState.wave_state != GameState.WaveLevel.NORMAL:
		glitch_timer += delta
		if glitch_timer >= glitch_interval:
			glitch_timer = 0.0
			glitch_inventory()
	
	# === THE RULES DON'T APPLY ===
	_process_rule_breaks(delta)
	
	# === CRATE TELEPORTATION ===
	_process_container_teleport(delta)
	
	# === PLAYER SPEED ===
	_process_speed_changes(delta)
	
	# === SHAKE ===
	_process_screen_shake(delta)
	
	# === RADIO ===
	_process_radio(delta)
	
	# === GLITCH OVERLAY ===
	update_glitch(delta)
	
	# === SMOOTH CAMERA ROTATION ===
	if player.has_node("Camera2D"):
		var cam = player.get_node("Camera2D")
		cam.rotation_degrees = lerp(cam.rotation_degrees, camera_target_rotation, delta * 2.0)
		# Shake
		if screen_shake_amount > 0.1:
			cam.offset = Vector2(randf_range(-screen_shake_amount, screen_shake_amount), randf_range(-screen_shake_amount, screen_shake_amount))
		else:
			cam.offset = Vector2.ZERO

func _update_timer_display() -> void:
	var minutes = int(round_time) / 60
	var seconds = int(round_time) % 60
	timer_label.text = "%d:%02d" % [minutes, seconds]
	
	# Timer color based on remaining time
	if round_time > 60:
		timer_label.add_theme_color_override("font_color", Color(0.7, 1, 0.7, 1))
		timer_bar.modulate = Color(0.3, 0.8, 0.3, 1)
	elif round_time > 30:
		timer_label.add_theme_color_override("font_color", Color(1, 1, 0.4, 1))
		timer_bar.modulate = Color(1, 0.8, 0.2, 1)
	else:
		timer_label.add_theme_color_override("font_color", Color(1, 0.3, 0.3, 1))
		timer_bar.modulate = Color(1, 0.2, 0.2, 1)
		# Pulsation at critical time
		if int(round_time * 2) % 2 == 0:
			timer_label.modulate.a = 0.6
		else:
			timer_label.modulate.a = 1.0

# =============================================
#  TIMER — TIME'S UP
# =============================================

func _on_timer_expired() -> void:
	timer_active = false
	player.is_active = false
	player.controls_inverted = false
	camera_target_rotation = 0.0
	
	# Failure visual effect
	var flash = create_tween()
	flash.tween_property(glitch_overlay, "color", Color(0.6, 0, 0, 0.7), 0.3)
	flash.tween_interval(1.0)
	flash.tween_property(glitch_overlay, "color", Color(0, 0, 0, 0.95), 0.5)
	
	await flash.finished
	
	# Reset uncollected containers
	_reset_uncollected_containers()
	
	round_number += 1
	round_time = max(round_time_max - (round_number - 1) * 10.0, 45.0)  # Each round is shorter (min 45s)
	timer_bar.max_value = round_time
	timer_bar.value = round_time
	
	# Move the player
	player.global_position = Vector2(1090, 1280)
	
	# Reset "rule breaks"
	rule_event_index = 0
	color_shift_active = false
	inversion_active = false
	rules_broken = false
	screen_shake_amount = 0.0
	player.speed = original_speed
	if has_node("Map"):
		$Map.modulate = Color(1, 1, 1, 1)
	_setup_rule_break_events()  # Recreate considering new round
	
	# Unlock
	var unfade = create_tween()
	unfade.tween_property(glitch_overlay, "color", Color(0, 0, 0, 0), 0.8)
	await unfade.finished
	
	player.is_active = true
	timer_active = true
	
	# Add a fake on each reset
	_spawn_extra_fake()
	
	var wave_texts = [
		"'...phase reset... objects returned to original state...'",
		"'...repeat cycle... instability growing...'",
		"'...m̷a̷t̸t̶e̷r̸ ̸i̶s̵ ̷r̶e̵s̴e̷t̵t̶i̸n̸g̵...'",
	]
	_show_radio_message({"text": wave_texts[min(round_number - 2, wave_texts.size() - 1)], "color": Color(1, 0.3, 0.6, 1)})
	
	if round_number == 2:
		show_dialogue("The wave reset unsecured items!\nParts you already collected are safe.\nBut time is shrinking. Next cycle: " + str(int(round_time)) + " sec.")
	elif round_number == 3:
		show_dialogue("Again! Space is unstable.\nNew fake crates appeared — stay alert!\nTime: " + str(int(round_time)) + " sec.")
	else:
		show_dialogue("Cycle " + str(round_number) + "... Reality is collapsing.\nTime: " + str(int(round_time)) + " sec. Don't give up.")

func _spawn_extra_fake() -> void:
	# On each timer reset — one new fake crate
	if not has_node("Containers"):
		return
	
	var fake = Area2D.new()
	fake.name = "DynamicFake_" + str(round_number)
	fake.collision_layer = 16
	fake.collision_mask = 1
	fake.global_position = Vector2(
		randf_range(300, 2200),
		randf_range(300, 1350)
	)
	fake.set_script(load("res://scripts/world/item_container.gd"))
	fake.set("item_name", "")
	fake.set("is_fake", true)
	
	# Visual
	var sprite = Sprite2D.new()
	sprite.name = "Visual"
	sprite.texture = load("res://news_assets/crate.png")
	sprite.scale = Vector2(0.09, 0.09)
	fake.add_child(sprite)
	
	# Prompt
	var prompt = Label.new()
	prompt.name = "PromptLabel"
	prompt.visible = false
	prompt.text = "E — Open"
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.position = Vector2(-90, -85)
	prompt.size = Vector2(180, 30)
	prompt.add_theme_font_size_override("font_size", 16)
	prompt.add_theme_color_override("font_color", Color(1, 0.95, 0.7, 1))
	prompt.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	prompt.add_theme_constant_override("outline_size", 4)
	fake.add_child(prompt)
	
	# Order label
	var order = Label.new()
	order.name = "OrderLabel"
	order.visible = false
	order.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	order.position = Vector2(-80, 45)
	order.size = Vector2(160, 35)
	order.add_theme_font_size_override("font_size", 18)
	order.add_theme_color_override("font_color", Color(1, 0.3, 0.3, 1))
	order.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	order.add_theme_constant_override("outline_size", 4)
	fake.add_child(order)
	
	# Collision
	var col = CollisionShape2D.new()
	col.name = "Shape"
	var shape = RectangleShape2D.new()
	shape.size = Vector2(120, 120)
	col.shape = shape
	fake.add_child(col)
	
	$Containers.add_child(fake)

func _reset_uncollected_containers() -> void:
	for container in get_tree().get_nodes_in_group("containers"):
		if not container.was_opened:
			continue
		# If the container was opened but the item was already collected — leave it
		if container.item_name != "" and GameState.has_item(container.item_name):
			continue
		# Reset fakes too
		if container.has_method("reset_container"):
			container.reset_container()
			# Slightly shift position for disorientation
			if container_start_positions.has(container.name):
				container.global_position = container_start_positions[container.name]
				container.global_position += Vector2(randf_range(-30, 30), randf_range(-30, 30))

# =============================================
#  "THE RULES DON'T APPLY"
# =============================================

func _process_rule_breaks(_delta: float) -> void:
	if not timer_active or GameState.all_collected():
		return
	
	# Check events by remaining time
	while rule_event_index < rule_break_events.size():
		var event = rule_break_events[rule_event_index]
		if round_time <= event["time_left"]:
			_trigger_rule_break(event)
			rule_event_index += 1
		else:
			break
	
	# Hide the "rules" text
	if rule_break_label.visible:
		rule_break_label_timer -= _delta
		if rule_break_label_timer <= 0:
			var fade = create_tween()
			fade.tween_property(rule_break_label, "modulate:a", 0.0, 0.5)
			fade.tween_callback(func(): rule_break_label.visible = false)

func _trigger_rule_break(event: Dictionary) -> void:
	match event["type"]:
		"hint":
			_show_rule_text(event.get("text", ""), Color(1, 1, 0.5, 1))
		
		"camera_tilt":
			camera_target_rotation = event.get("angle", 5.0)
			_show_rule_text("...", Color(0.8, 0.8, 1, 1))
		
		"invert_controls":
			player.controls_inverted = true
			inversion_active = true
			_show_rule_text(event.get("text", "INVERSION"), Color(1, 0.3, 0.3, 1))
			# Revert after duration
			var dur = event.get("duration", 8.0)
			get_tree().create_timer(dur).timeout.connect(func():
				if inversion_active:
					player.controls_inverted = false
					inversion_active = false
			)
		
		"camera_flip":
			camera_target_rotation = 180.0
			_show_rule_text(event.get("text", ""), Color(1, 0.2, 0.5, 1))
			get_tree().create_timer(6.0).timeout.connect(func():
				camera_target_rotation = 0.0
			)
		
		"color_shift":
			color_shift_active = true
			_apply_color_shift()
		
		"speed_chaos":
			# Chaotic speed
			player.speed = original_speed * 0.3
			_show_rule_text(event.get("text", ""), Color(0.4, 0.8, 1, 1))
			get_tree().create_timer(3.0).timeout.connect(func():
				player.speed = original_speed * 2.0
				get_tree().create_timer(2.0).timeout.connect(func():
					player.speed = original_speed
				)
			)
		
		"teleport_all":
			# All unopened crates relocate
			_show_rule_text(event.get("text", ""), Color(1, 0.6, 0, 1))
			_shuffle_containers()
			screen_shake_amount = 6.0
			get_tree().create_timer(1.0).timeout.connect(func():
				screen_shake_amount = 0.0
			)
		
		"everything":
			# Everything at once — total chaos
			player.controls_inverted = true
			camera_target_rotation = 15.0
			player.speed = original_speed * randf_range(0.5, 1.5)
			color_shift_active = true
			screen_shake_amount = 5.0
			_apply_color_shift()
			_shuffle_containers()
			_show_rule_text(event.get("text", "THE RULES DON'T APPLY HERE"), Color(1, 0, 0, 1))
			rules_broken = true

func _show_rule_text(text: String, color: Color) -> void:
	if text.is_empty():
		return
	rule_break_label.text = text
	rule_break_label.add_theme_color_override("font_color", color)
	rule_break_label.visible = true
	rule_break_label.modulate = Color(1, 1, 1, 0)
	rule_break_label_timer = 3.0
	
	var tween = create_tween()
	tween.tween_property(rule_break_label, "modulate:a", 1.0, 0.2)
	tween.tween_property(rule_break_label, "scale", Vector2(1.05, 1.05), 0.15)
	tween.tween_property(rule_break_label, "scale", Vector2(1.0, 1.0), 0.15)

func _apply_color_shift() -> void:
	# Map color shift
	if has_node("Map"):
		var tween = create_tween()
		tween.tween_property($Map, "modulate", Color(0.8, 0.6, 1.0, 1), 0.5)

# =============================================
#  CRATE TELEPORTATION (during waves)
# =============================================

func _process_container_teleport(delta: float) -> void:
	if GameState.wave_state == GameState.WaveLevel.NORMAL or not timer_active:
		return
	
	container_teleport_timer += delta
	var interval = container_teleport_interval
	if GameState.wave_state == GameState.WaveLevel.WAVE_HIGH:
		interval = 8.0  # More frequent during strong waves
	
	if container_teleport_timer >= interval:
		container_teleport_timer = 0.0
		_teleport_random_container()

func _teleport_random_container() -> void:
	var candidates: Array[Node] = []
	for c in get_tree().get_nodes_in_group("containers"):
		if not c.was_opened and not c.is_fake:
			candidates.append(c)
	
	if candidates.is_empty():
		return
	
	var target = candidates.pick_random()
	var old_pos = target.global_position
	
	# Disappearance effect
	var tween = create_tween()
	tween.tween_property(target.get_node("Visual"), "modulate:a", 0.0, 0.3)
	tween.tween_callback(func():
		# New position — nearby but not the same spot
		var offset = Vector2(randf_range(-250, 250), randf_range(-200, 200))
		var new_pos = old_pos + offset
		# Clamp to map bounds
		new_pos.x = clamp(new_pos.x, 180, 2300)
		new_pos.y = clamp(new_pos.y, 200, 1450)
		target.global_position = new_pos
	)
	tween.tween_property(target.get_node("Visual"), "modulate:a", 1.0, 0.3)

# =============================================
#  PLAYER SPEED (unstable during waves)
# =============================================

func _process_speed_changes(delta: float) -> void:
	if GameState.wave_state == GameState.WaveLevel.NORMAL or not timer_active:
		player.speed = original_speed
		return
	
	speed_change_timer += delta
	
	if GameState.wave_state == GameState.WaveLevel.WAVE_HIGH and speed_change_timer > 5.0:
		speed_change_timer = 0.0
		# Random speed change for 3 seconds
		var new_speed = original_speed * randf_range(0.4, 1.8)
		player.speed = new_speed
		
		if new_speed < original_speed * 0.6:
			_show_rule_text("SLOWING DOWN...", Color(0.4, 0.6, 1, 1))
		elif new_speed > original_speed * 1.4:
			_show_rule_text("SPEED UP!", Color(1, 0.8, 0.2, 1))
		
		get_tree().create_timer(3.0).timeout.connect(func():
			player.speed = original_speed
		)

# =============================================
#  SCREEN SHAKE
# =============================================

func _process_screen_shake(delta: float) -> void:
	# Shake intensifies as the timer nears its end
	if not timer_active:
		screen_shake_amount = lerp(screen_shake_amount, 0.0, delta * 5.0)
		return
	
	if round_time < 20.0 and GameState.wave_state == GameState.WaveLevel.WAVE_HIGH:
		# Strong shake at the end
		screen_shake_amount = lerp(screen_shake_amount, 8.0, delta * 2.0)
	elif round_time < 40.0:
		# Light shake
		screen_shake_amount = lerp(screen_shake_amount, 3.0, delta)
	else:
		screen_shake_amount = lerp(screen_shake_amount, 0.0, delta * 3.0)

# =============================================
#  RADIO
# =============================================

func _process_radio(delta: float) -> void:
	if radio_index < radio_messages.size():
		if wave_timer >= radio_messages[radio_index]["time"]:
			_show_radio_message(radio_messages[radio_index])
			radio_index += 1
	
	if radio_panel.visible:
		radio_visible_timer += delta
		if radio_visible_timer >= radio_display_duration:
			_hide_radio()

func _show_radio_message(msg: Dictionary) -> void:
	radio_label.text = "📻 " + msg["text"]
	radio_label.add_theme_color_override("font_color", msg["color"])
	radio_panel.visible = true
	radio_panel.modulate = Color(1, 1, 1, 0)
	radio_visible_timer = 0.0
	
	var tween = create_tween()
	tween.tween_property(radio_panel, "modulate:a", 1.0, 0.4)

func _hide_radio() -> void:
	var tween = create_tween()
	tween.tween_property(radio_panel, "modulate:a", 0.0, 0.6)
	tween.tween_callback(func(): radio_panel.visible = false)

# =============================================
#  INVENTORY GLITCH
# =============================================

func glitch_inventory() -> void:
	if GameState.wave_state == GameState.WaveLevel.NORMAL:
		return
	
	inventory_is_glitched = true
	var glitch_intensity = 0.3 if GameState.wave_state == GameState.WaveLevel.WAVE_LOW else 0.6
	
	var text = "📋 P@rts:\n"
	for item in items_to_collect:
		if GameState.has_item(item):
			if randf() > 0.7:
				text += "  [✓] " + _glitch_text(items_russian[item], 0.2) + "\n"
			else:
				text += "  [✓] " + items_russian[item] + "\n"
		else:
			if randf() < glitch_intensity:
				text += "  [ ] " + _glitch_text(items_russian[item], glitch_intensity) + "\n"
			else:
				text += "  [ ] " + items_russian[item] + "\n"
	
	item_list_label.text = text
	
	await get_tree().create_timer(1.5).timeout
	if inventory_is_glitched:
		inventory_is_glitched = false
		update_item_list()

func _glitch_text(text: String, intensity: float) -> String:
	var glitch_chars = ["@", "!", "#", "?", "*", "0", "$", "%", "█", "░"]
	var result = ""
	for c in text:
		if c == " ":
			result += " "
		elif randf() < intensity:
			result += glitch_chars.pick_random()
		else:
			result += c
	return result

# =============================================
#  NON-EUCLIDEAN DOOR
# =============================================

func _on_exit_interact(_player_ref: TopDownPlayer) -> void:
	if GameState.all_collected():
		go_to_basement_assembly()
		return
	
	if is_looping:
		return
	
	door_loop_count += 1
	is_looping = true
	player.is_active = false
	
	var fade = create_tween()
	fade.tween_property(glitch_overlay, "color", Color(0, 0, 0, 0.95), 0.5)
	await fade.finished
	
	player.global_position = Vector2(1090, 1280)
	_shuffle_containers()
	
	var unfade = create_tween()
	unfade.tween_property(glitch_overlay, "color", Color(0, 0, 0, 0), 0.8)
	await unfade.finished
	
	is_looping = false
	player.is_active = true
	
	_show_radio_message({"text": "'...spatial anomaly... collect everything...'", "color": Color(1, 0.4, 0.4, 1)})
	show_dialogue("The door leads back?! You need to collect ALL parts to exit.")

func _shuffle_containers() -> void:
	var containers = get_tree().get_nodes_in_group("containers")
	var unopened_positions: Array[Vector2] = []
	var unopened_containers: Array[Node] = []
	
	for c in containers:
		if not c.was_opened:
			unopened_positions.append(c.global_position)
			unopened_containers.append(c)
	
	unopened_positions.shuffle()
	for i in unopened_containers.size():
		unopened_containers[i].global_position = unopened_positions[i]

# =============================================
#  WAVES
# =============================================

func update_glitch(_delta: float) -> void:
	if GameState.wave_state == GameState.WaveLevel.NORMAL:
		if glitch_overlay.color.a > 0.01:
			glitch_overlay.color.a = lerp(glitch_overlay.color.a, 0.0, 0.1)
		return
	
	if GameState.wave_pulse_active:
		glitch_overlay.color = Color(randf() * 0.4, 0, randf() * 0.3, 0.3)
	elif randi() % 60 == 0:
		var intensity = 0.1 if GameState.wave_state == GameState.WaveLevel.WAVE_LOW else 0.25
		glitch_overlay.color = Color(randf() * 0.3, 0, randf() * 0.2, intensity)
	else:
		glitch_overlay.color.a = lerp(glitch_overlay.color.a, 0.0, 0.1)

func trigger_wave_low() -> void:
	wave_escalation = 1
	GameState.set_wave(GameState.WaveLevel.WAVE_LOW)
	wave_indicator.text = "~ INTERFERENCE ~"
	wave_indicator.modulate = Color(1, 1, 0.5, 1)
	glitch_interval = 3.0

func trigger_wave_high() -> void:
	wave_escalation = 2
	GameState.set_wave(GameState.WaveLevel.WAVE_HIGH)
	wave_indicator.text = "!!! WAVES !!!"
	wave_indicator.modulate = Color(1, 0.3, 0.3, 1)
	glitch_interval = 2.0
	
	for container in get_tree().get_nodes_in_group("fake_containers"):
		container.set_fake(true)

func stun_player() -> void:
	player.is_active = false
	
	# Penalty: -10 seconds on stun
	round_time = max(0, round_time - 10.0)
	_show_rule_text("-10 sec!", Color(1, 0.2, 0.2, 1))
	
	# Shake on stun
	screen_shake_amount = 12.0
	
	var tween = create_tween()
	tween.tween_property(glitch_overlay, "color", Color(0.5, 0, 0.3, 0.6), 0.2)
	tween.tween_interval(2.5)
	tween.tween_property(glitch_overlay, "color", Color(0, 0, 0, 0), 0.3)
	tween.tween_callback(func():
		player.is_active = true
		screen_shake_amount = 0.0
	)

# =============================================
#  ITEM COLLECTION
# =============================================

func _on_item_collected(_collected_name: String) -> void:
	items_collected += 1
	update_item_list()
	
	var remaining = items_to_collect.size() - items_collected
	if remaining > 0:
		set_objective("Parts: " + str(items_collected) + " / " + str(items_to_collect.size()))
	
	if GameState.all_collected():
		# Victory — remove all effects
		timer_active = false
		player.controls_inverted = false
		camera_target_rotation = 0.0
		color_shift_active = false
		if has_node("Map"):
			$Map.modulate = Color(1, 1, 1, 1)
		
		set_objective("All parts found! TO THE EXIT!")
		show_dialogue("All 6 parts collected!\nSpace is stabilizing. Go to the exit!")
		
		if has_node("ExitDoor"):
			var door_visual = $ExitDoor.get_node_or_null("Visual")
			if door_visual:
				var pulse = create_tween().set_loops(30)
				pulse.tween_property(door_visual, "modulate", Color(0.3, 1, 0.3, 1), 0.6)
				pulse.tween_property(door_visual, "modulate", Color(1, 1, 1, 1), 0.6)

func update_item_list() -> void:
	inventory_is_glitched = false
	var text = "📋 Parts:\n"
	for item in items_to_collect:
		if GameState.has_item(item):
			text += "  [✓] " + items_russian[item] + "\n"
		else:
			text += "  [ ] " + items_russian[item] + "\n"
	item_list_label.text = text

# =============================================
#  UI
# =============================================

func set_objective(text: String) -> void:
	objective_label.text = text
	objective_panel.modulate = Color(1, 1, 1, 0)
	var tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(objective_panel, "modulate:a", 1.0, 0.4)

func show_dialogue(text: String) -> void:
	dialogue_text.text = text
	dialogue_panel.visible = true
	dialogue_panel.modulate = Color(1, 1, 1, 0)
	player.is_active = false
	
	var tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(dialogue_panel, "modulate:a", 1.0, 0.3)

func hide_dialogue() -> void:
	var tween = create_tween()
	tween.tween_property(dialogue_panel, "modulate:a", 0.0, 0.2)
	tween.tween_callback(_on_dialogue_hidden)

func _on_dialogue_hidden() -> void:
	dialogue_panel.visible = false
	
	# Intro dialogue sequence
	if intro_phase:
		intro_index += 1
		if intro_index < intro_dialogues.size():
			# Next dialogue with a short delay
			get_tree().create_timer(0.15).timeout.connect(_show_next_intro)
			return
		else:
			# All intro dialogues shown — start the game
			intro_phase = false
			player.is_active = true
			timer_bar.visible = true
			timer_label.visible = true
			timer_active = true
			_show_radio_message({"text": "'...phasing cycle has begun... time is running...'", "color": Color(0.7, 0.9, 1, 1)})
			return
	
	player.is_active = true
	# Start the timer if not already running
	if not timer_active and not GameState.all_collected():
		timer_active = true

func _show_next_intro() -> void:
	if intro_index < intro_dialogues.size():
		show_dialogue(intro_dialogues[intro_index])

func _input(event: InputEvent) -> void:
	if dialogue_panel.visible and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		hide_dialogue()
		get_viewport().set_input_as_handled()

# =============================================
#  TRANSITION
# =============================================

func go_to_basement_assembly() -> void:
	# Reset ALL effects before transition
	player.controls_inverted = false
	player.speed = original_speed
	if player.has_node("Camera2D"):
		var cam = player.get_node("Camera2D")
		cam.rotation_degrees = 0.0
		cam.offset = Vector2.ZERO
	if has_node("Map"):
		$Map.modulate = Color(1, 1, 1, 1)
	
	GameState.set_chapter(GameState.Chapter.BASEMENT_ASSEMBLY)
	SceneManager.change_scene("res://scenes/levels/basement_assembly.tscn")
