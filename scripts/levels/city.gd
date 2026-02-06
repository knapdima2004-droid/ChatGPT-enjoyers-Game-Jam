extends Node2D

## City: Two connected street maps filled with chaos
## Cars race across lanes, aggressive NPCs attack, waves distort everything
## Falling helicopters/debris rain from above
## Some cars HEAL instead of damage (chaos = rules don't apply)
## Player must survive and reach the military base exit

# ==== CAR LANES ====
# Each lane: {y, direction, base_speed, interval}
var car_lanes: Array[Dictionary] = [
	{"y": -100, "dir": 1.0,  "speed": 450.0,  "interval": 3.5},
	{"y": 100,  "dir": -1.0, "speed": 520.0,  "interval": 4.0},
	{"y": 350,  "dir": 1.0,  "speed": 400.0,  "interval": 5.0},
	{"y": 550,  "dir": -1.0, "speed": 580.0,  "interval": 3.0},
	# Map2 lanes (offset by ~2700)
	{"y": -50,  "dir": -1.0, "speed": 480.0,  "interval": 3.8},
	{"y": 200,  "dir": 1.0,  "speed": 430.0,  "interval": 4.5},
]
var lane_timers: Array[float] = []

# ==== NPC SPAWN (only corn shooters on sidewalks) ====

# ==== STATE ====
var checkpoints_passed: int = 0
var total_checkpoints: int = 5
var _pending_transition: bool = false
var last_checkpoint_pos: Vector2 = Vector2(-300, 350)
var device_active_local: bool = false

# ==== RADIO ====
var radio_messages: Array[Dictionary] = [
	{"cp": 1, "text": "'...wave intensity at 62%... people losing control...'", "color": Color(0.7, 0.9, 1, 1)},
	{"cp": 2, "text": "'...vehicles operating without drivers... avoid the roads...'", "color": Color(0.9, 0.8, 0.4, 1)},
	{"cp": 3, "text": "'...aggression levels critical... stay away from crowds...'", "color": Color(1, 0.7, 0.3, 1)},
	{"cp": 4, "text": "'...88%... spatial anomalies forming ahead...'", "color": Color(1, 0.5, 0.3, 1)},
	{"cp": 5, "text": "'...you're close to the source... reality is thinning...'", "color": Color(1, 0.3, 0.3, 1)},
]
var radio_visible_timer: float = 0.0

# ==== SHAKE ====
var screen_shake: float = 0.0

# ==== TIMERS ====
var bg_runner_timer: float = 0.0
var falling_hazard_timer: float = 3.0  # Falling objects timer

# ==== EXIT MARKER ====
var exit_marker: Node2D = null

# ==== UI ====
@onready var player: TopDownPlayer = $Player
@onready var objective_label: Label = $UI/ObjectiveLabel
@onready var device_bar: ProgressBar = $UI/DeviceBar
@onready var device_label: Label = $UI/DeviceLabel
@onready var hp_bar: ProgressBar = $UI/HPBar
@onready var hp_label: Label = $UI/HPLabel
@onready var dialogue_panel: Panel = $UI/DialoguePanel
@onready var dialogue_text: Label = $UI/DialoguePanel/DialogueText
@onready var glitch_overlay: ColorRect = $UI/GlitchOverlay
@onready var wave_indicator: Label = $UI/WaveIndicator
@onready var radio_panel: PanelContainer = $UI/RadioPanel
@onready var radio_label: Label = $UI/RadioPanel/RadioLabel
@onready var death_screen: Control = $UI/DeathScreen
@onready var restart_level_btn: Button = $UI/DeathScreen/RestartLevelBtn
@onready var restart_game_btn: Button = $UI/DeathScreen/RestartGameBtn

func _ready() -> void:
	GameState.set_wave(GameState.WaveLevel.WAVE_LOW)
	GameState.device_charge_changed.connect(_on_device_charge_changed)
	
	# Player setup — smaller on city level
	player.scale = Vector2(0.5, 0.5)
	player.speed = 400.0
	player.hp = 100.0
	player.max_hp = 100.0
	var interact_shape = player.get_node("InteractionArea/CollisionShape2D")
	if interact_shape and interact_shape.shape is CircleShape2D:
		interact_shape.shape.radius = 100.0
	
	# Camera limits for combined map
	if player.has_node("Camera2D"):
		var cam = player.get_node("Camera2D")
		cam.rotation_degrees = 0.0
		cam.offset = Vector2.ZERO
		cam.limit_smoothed = true
		cam.limit_left = -800
		cam.limit_top = -700
		cam.limit_right = 4100
		cam.limit_bottom = 1000
	
	# Connect player signals
	player.hp_changed.connect(_on_hp_changed)
	player.died.connect(_on_player_died)
	
	dialogue_panel.visible = false
	glitch_overlay.color = Color(0, 0, 0, 0)
	radio_panel.visible = false
	death_screen.visible = false
	
	# Death screen buttons
	restart_level_btn.pressed.connect(_on_restart_level)
	restart_game_btn.pressed.connect(_on_restart_game)
	
	objective_label.text = "Get through the city to the military base"
	update_device_ui()
	update_hp_ui(player.hp)
	
	# HP bar color
	hp_bar.modulate = Color(0.9, 0.2, 0.2, 1)
	
	wave_indicator.text = "~ INTERFERENCE ~"
	wave_indicator.modulate = Color(1, 1, 0.5, 1)
	
	# Connect checkpoints
	for i in range(1, total_checkpoints + 1):
		var cp = get_node("Checkpoints/Checkpoint" + str(i))
		if cp:
			cp.body_entered.connect(_on_checkpoint_body.bind(i))
	
	# Connect exit trigger
	$ExitTrigger.body_entered.connect(_on_exit_reached)
	
	# Create visible EXIT marker at end of map
	_create_exit_marker()
	
	# Initialize lane timers
	for lane in car_lanes:
		lane_timers.append(randf_range(0.5, lane["interval"]))
	
	# Spawn NPCs
	_spawn_npcs()
	
	# Spawn decoration (fire/smoke placeholders)
	_spawn_decorations()
	
	# Intro dialogue
	await get_tree().create_timer(0.5).timeout
	show_dialogue("The streets are insane... People attack on sight.\nCars race with no control. The waves are doing this!\nSome cars glow green — touch them to heal!\nQ — activate the device. Get to the military base!")

# =============================================
#  EXIT MARKER (pulsing arrow at end of map)
# =============================================

func _create_exit_marker() -> void:
	exit_marker = Node2D.new()
	exit_marker.name = "ExitMarker"
	exit_marker.position = Vector2(3800, 100)
	exit_marker.z_index = 5
	
	# Big glowing "EXIT" sign
	var sign_bg = ColorRect.new()
	sign_bg.size = Vector2(120, 200)
	sign_bg.position = Vector2(-60, -100)
	sign_bg.color = Color(0.1, 0.8, 0.2, 0.6)
	exit_marker.add_child(sign_bg)
	
	var exit_label = Label.new()
	exit_label.text = "EXIT\n>>>"
	exit_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	exit_label.position = Vector2(-55, -80)
	exit_label.size = Vector2(110, 160)
	exit_label.add_theme_font_size_override("font_size", 28)
	exit_label.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	exit_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
	exit_label.add_theme_constant_override("outline_size", 4)
	exit_marker.add_child(exit_label)
	
	# Arrow pointing right
	var arrow_label = Label.new()
	arrow_label.text = ">>>"
	arrow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow_label.position = Vector2(-55, 50)
	arrow_label.size = Vector2(110, 40)
	arrow_label.add_theme_font_size_override("font_size", 32)
	arrow_label.add_theme_color_override("font_color", Color(0.3, 1, 0.3, 1))
	exit_marker.add_child(arrow_label)
	
	add_child(exit_marker)
	
	# Pulsing animation
	var tween = create_tween().set_loops(50)
	tween.tween_property(sign_bg, "color:a", 0.9, 0.6)
	tween.tween_property(sign_bg, "color:a", 0.3, 0.6)

# =============================================
#  PROCESS
# =============================================

func _process(delta: float) -> void:
	if death_screen.visible:
		return  # Stop processing when dead
	
	# === CAR SPAWNING ===
	_process_car_spawning(delta)
	
	# === FALLING HAZARDS ===
	_process_falling_hazards(delta)
	
	# === GLITCH EFFECT ===
	_process_glitch(delta)
	
	# === WAVE ESCALATION ===
	if checkpoints_passed >= 3 and GameState.wave_state == GameState.WaveLevel.WAVE_LOW:
		GameState.set_wave(GameState.WaveLevel.WAVE_HIGH)
		wave_indicator.text = "!!! HEAVY INTERFERENCE !!!"
		wave_indicator.modulate = Color(1, 0.3, 0.3, 1)
	
	# === CONTROLS INVERSION (high wave only) ===
	if GameState.wave_state == GameState.WaveLevel.WAVE_HIGH and not device_active_local:
		if randi() % 500 == 0 and not player.controls_inverted:
			_invert_controls_briefly()
	
	# === SCREEN SHAKE ===
	_process_screen_shake(delta)
	
	# === RADIO HIDE ===
	if radio_panel.visible:
		radio_visible_timer -= delta
		if radio_visible_timer <= 0:
			_hide_radio()
	
	# === BACKGROUND RUNNERS (visual chaos) ===
	bg_runner_timer -= delta
	if bg_runner_timer <= 0:
		bg_runner_timer = randf_range(2.0, 5.0)
		_spawn_bg_runner()

# =============================================
#  CAR SPAWNING (some cars heal!)
# =============================================

func _process_car_spawning(delta: float) -> void:
	for i in car_lanes.size():
		lane_timers[i] -= delta
		if lane_timers[i] <= 0:
			_spawn_car(i)
			# Intensity increases with progress
			var interval_mult = max(0.4, 1.0 - checkpoints_passed * 0.1)
			lane_timers[i] = car_lanes[i]["interval"] * interval_mult + randf_range(-0.5, 0.5)

func _spawn_car(lane_index: int) -> void:
	var lane = car_lanes[lane_index]
	var car = CharacterBody2D.new()
	car.set_script(load("res://scripts/world/car_hazard.gd"))
	
	var speed_mult = 1.0 + checkpoints_passed * 0.12
	car.set("car_speed", lane["speed"] * speed_mult)
	car.set("direction", lane["dir"])
	
	# 20% chance: HEALING car (green, restores HP on contact)
	var is_healing = randf() < 0.2
	if is_healing:
		car.set("damage", -15.0)  # Negative damage = heal
		car.set("is_healing_car", true)
	else:
		car.set("damage", 18.0)
		car.set("is_healing_car", false)
	
	# Start position (off-screen on the appropriate side)
	var start_x: float
	if lane["dir"] > 0:
		start_x = -800.0  # Spawn left
	else:
		start_x = 4200.0  # Spawn right
	
	car.global_position = Vector2(start_x, lane["y"])
	
	$Cars.add_child(car)
	
	# Apply slow if device is active
	if device_active_local:
		car.set_slow(true)

# =============================================
#  FALLING HAZARDS (helicopters/debris from sky)
# =============================================

func _process_falling_hazards(delta: float) -> void:
	falling_hazard_timer -= delta
	if falling_hazard_timer <= 0:
		# More frequent as checkpoints progress
		var base_interval = max(2.0, 5.0 - checkpoints_passed * 0.6)
		falling_hazard_timer = randf_range(base_interval, base_interval + 2.0)
		_spawn_falling_hazard()

func _spawn_falling_hazard() -> void:
	# Spawn near the player's X position (with some randomness)
	var target_x = player.global_position.x + randf_range(-400, 400)
	target_x = clamp(target_x, -700, 3900)
	
	# 30% helicopter, 30% airplane, 40% flies past without crashing
	var hazard_roll = randf()
	var is_helicopter = hazard_roll < 0.3
	var is_airplane = hazard_roll >= 0.3 and hazard_roll < 0.6
	var is_flyby = hazard_roll >= 0.6  # Flies across screen without crashing
	
	if is_flyby:
		_spawn_flyby_hazard(target_x)
		return
	
	# === CRASHING hazard (helicopter or airplane) ===
	var shadow = ColorRect.new()
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.z_index = -1
	
	var hazard_size: Vector2
	var fall_damage: float
	var fall_speed: float
	var sprite_path: String
	var sprite_scale: float
	
	if is_helicopter:
		hazard_size = Vector2(180, 100)
		fall_damage = 25.0
		fall_speed = randf_range(250, 400)
		sprite_path = "res://car_and_flight/Helicopter.png"
		sprite_scale = 0.38
	else:
		hazard_size = Vector2(160, 120)
		fall_damage = 30.0
		fall_speed = randf_range(200, 350)
		sprite_path = "res://car_and_flight/AirPlane.png"
		sprite_scale = 0.32
	
	# Warning shadow at landing position
	shadow.size = hazard_size * 1.3
	shadow.position = Vector2(target_x - hazard_size.x * 0.65, player.global_position.y - hazard_size.y * 0.65 + randf_range(-100, 100))
	shadow.color = Color(1, 0, 0, 0.0)
	$Decoration.add_child(shadow)
	
	# Shadow fades in as warning
	var shadow_tween = create_tween()
	shadow_tween.tween_property(shadow, "color:a", 0.4, 0.8)
	shadow_tween.tween_property(shadow, "color:a", 0.6, 0.3)
	
	# After warning delay, spawn the actual falling object
	await get_tree().create_timer(1.0).timeout
	
	if not is_instance_valid(shadow):
		return
	
	var landing_pos = shadow.position + shadow.size / 2
	
	# Create the falling object
	var hazard = Area2D.new()
	hazard.name = "FallingHazard"
	hazard.collision_layer = 0
	hazard.collision_mask = 1
	hazard.position = Vector2(landing_pos.x, landing_pos.y - 800)
	hazard.z_index = 10
	
	# Sprite visual
	var hazard_sprite = Sprite2D.new()
	hazard_sprite.texture = load(sprite_path)
	hazard_sprite.scale = Vector2(sprite_scale, sprite_scale)
	# Slight rotation for "crashing" look
	hazard_sprite.rotation_degrees = randf_range(-15, 15)
	hazard.add_child(hazard_sprite)
	
	# Collision shape
	var col = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.size = hazard_size * 0.7
	col.shape = shape
	hazard.add_child(col)
	
	add_child(hazard)
	
	# Fall animation with slight rotation
	var fall_tween = create_tween()
	fall_tween.set_parallel(true)
	fall_tween.tween_property(hazard, "position:y", landing_pos.y, 800.0 / fall_speed)
	fall_tween.tween_property(hazard_sprite, "rotation_degrees", hazard_sprite.rotation_degrees + randf_range(-30, 30), 800.0 / fall_speed)
	fall_tween.set_parallel(false)
	fall_tween.tween_callback(func():
		# Impact — check if player is in shadow area
		if is_instance_valid(player):
			var dist = hazard.global_position.distance_to(player.global_position)
			if dist < hazard_size.x * 0.8:
				var knockback = (player.global_position - hazard.global_position).normalized() * 250
				player.take_damage(fall_damage, knockback)
		
		# Screen shake on impact
		screen_shake = max(screen_shake, 5.0 if is_helicopter else 6.0)
		
		# Impact flash
		if is_instance_valid(hazard_sprite):
			hazard_sprite.modulate = Color(2, 1.5, 0.5, 1)
		
		# Remove after short delay
		if is_instance_valid(hazard):
			var cleanup = create_tween()
			cleanup.tween_interval(0.3)
			cleanup.tween_property(hazard, "modulate:a", 0.0, 2.0)
			cleanup.tween_callback(hazard.queue_free)
		
		# Remove shadow
		if is_instance_valid(shadow):
			shadow.queue_free()
	)

## A helicopter or airplane that flies ACROSS the screen (no crash)
## Just visual chaos + slight damage if it's very close
func _spawn_flyby_hazard(target_x: float) -> void:
	var is_heli = randf() < 0.5
	
	var flyby = Node2D.new()
	flyby.name = "FlybyHazard"
	flyby.z_index = 8
	
	var sprite = Sprite2D.new()
	if is_heli:
		sprite.texture = load("res://car_and_flight/Helicopter.png")
		sprite.scale = Vector2(0.42, 0.42)
	else:
		sprite.texture = load("res://car_and_flight/AirPlane.png")
		sprite.scale = Vector2(0.38, 0.38)
	
	flyby.add_child(sprite)
	
	# Fly from left to right or right to left
	var fly_dir = 1 if randi() % 2 == 0 else -1
	var start_x = -500.0 if fly_dir > 0 else 4500.0
	var end_x = 4500.0 if fly_dir > 0 else -500.0
	var y = player.global_position.y + randf_range(-200, 200)
	
	# Flip sprite if going left
	if fly_dir < 0:
		sprite.flip_h = true
	
	# Rotate slightly to match flight direction
	sprite.rotation_degrees = -90.0 * fly_dir  # Nose points in direction of flight
	
	flyby.position = Vector2(start_x, y)
	add_child(flyby)
	
	# Shadow below the flying object
	var shadow = ColorRect.new()
	shadow.size = Vector2(100, 30)
	shadow.position = Vector2(-50, 60)
	shadow.color = Color(0, 0, 0, 0.15)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flyby.add_child(shadow)
	
	# Fly across
	var speed = randf_range(600, 1000)
	var duration = abs(end_x - start_x) / speed
	
	var fly_tween = create_tween()
	fly_tween.tween_property(flyby, "position:x", end_x, duration)
	fly_tween.tween_callback(flyby.queue_free)
	
	# Screen shake when it passes near the player
	screen_shake = max(screen_shake, 2.0)

# =============================================
#  NPC SPAWNING
# =============================================

func _spawn_npcs() -> void:
	# Only CORN SHOOTERS — giant corn guys on sidewalks, no small chasers
	var shooter_positions: Array[Vector2] = [
		Vector2(400, -250), Vector2(1000, -200), Vector2(1600, -280),
		Vector2(2200, -150), Vector2(2800, -250), Vector2(3400, -200),
		Vector2(500, 550), Vector2(1200, 500), Vector2(1800, 560),
		Vector2(2600, 520), Vector2(3300, 550),
	]
	
	for pos in shooter_positions:
		var shooter = CharacterBody2D.new()
		shooter.set_script(load("res://scripts/world/corn_shooter.gd"))
		shooter.global_position = pos
		
		# Vary stats
		shooter.set("detection_range", randf_range(400, 600))
		shooter.set("shoot_cooldown", randf_range(1.5, 2.5))
		shooter.set("projectile_speed", randf_range(300, 420))
		shooter.set("projectile_damage", randf_range(10, 15))
		
		$NPCs.add_child(shooter)

# =============================================
#  DECORATIONS (fire/smoke/debris)
# =============================================

func _spawn_decorations() -> void:
	var fire_positions = [
		Vector2(300, -200), Vector2(700, 500), Vector2(1400, -150),
		Vector2(1800, 600), Vector2(2500, -100),
		Vector2(3100, 500), Vector2(3500, -200),
	]
	
	for pos in fire_positions:
		# Fire spot (orange glow)
		var fire = ColorRect.new()
		fire.size = Vector2(randf_range(40, 100), randf_range(30, 70))
		fire.position = pos
		fire.color = Color(1, 0.5, 0.1, randf_range(0.2, 0.4))
		fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
		$Decoration.add_child(fire)
		
		# Smoke above fire
		var smoke = ColorRect.new()
		smoke.size = Vector2(fire.size.x * 1.5, fire.size.y * 2)
		smoke.position = pos + Vector2(-fire.size.x * 0.25, -fire.size.y * 2)
		smoke.color = Color(0.3, 0.3, 0.3, randf_range(0.1, 0.25))
		smoke.mouse_filter = Control.MOUSE_FILTER_IGNORE
		$Decoration.add_child(smoke)
	
	# Debris (wrecked car sprites with collision)
	var debris_positions = [
		Vector2(600, 300), Vector2(1000, -50), Vector2(1600, 500),
		Vector2(2400, 200), Vector2(3300, 300), Vector2(3700, -50),
	]
	var debris_textures = [
		"res://car_and_flight/CarRed.png",
		"res://car_and_flight/CarYellow.png",
		"res://car_and_flight/red_car_left.png",
		"res://car_and_flight/blue_car_left.png",
	]
	
	for pos in debris_positions:
		var debris = StaticBody2D.new()
		debris.collision_layer = 2  # World
		debris.collision_mask = 0
		debris.position = pos
		
		# Wrecked car sprite (darkened, rotated)
		var sprite = Sprite2D.new()
		sprite.texture = load(debris_textures[randi() % debris_textures.size()])
		sprite.scale = Vector2(0.35, 0.35)
		sprite.rotation_degrees = randf_range(-25, 25)
		sprite.modulate = Color(0.4, 0.4, 0.4, 0.85)  # Dark/burnt look
		debris.add_child(sprite)
		
		var col = CollisionShape2D.new()
		var shape = RectangleShape2D.new()
		shape.size = Vector2(80, 40)
		col.shape = shape
		debris.add_child(col)
		
		$Decoration.add_child(debris)

func _spawn_bg_runner() -> void:
	# Visual-only NPC running across the background using CornBeater sprite
	var runner = Node2D.new()
	runner.z_index = -1
	
	var sprite = Sprite2D.new()
	sprite.texture = load("res://car_and_flight/CornBeater.png")
	sprite.scale = Vector2(0.1, 0.1)  # Tiny background person
	sprite.modulate = Color(1, 1, 1, 0.5)  # Semi-transparent
	runner.add_child(sprite)
	
	var dir = 1 if randi() % 2 == 0 else -1
	var start_x = -100 if dir > 0 else 4000
	var y = randf_range(-300, 600)
	runner.position = Vector2(start_x, y)
	
	# Flip sprite to face direction
	sprite.flip_h = dir < 0
	
	$Decoration.add_child(runner)
	
	var run_speed = randf_range(300, 600)
	var end_x = 4000 if dir > 0 else -100
	var duration = abs(end_x - start_x) / run_speed
	
	var tween = create_tween()
	tween.tween_property(runner, "position:x", float(end_x), duration)
	tween.tween_callback(runner.queue_free)

# =============================================
#  GLITCH / VISUAL
# =============================================

func _process_glitch(_delta: float) -> void:
	if GameState.wave_state != GameState.WaveLevel.NORMAL:
		if GameState.wave_pulse_active:
			glitch_overlay.color = Color(randf() * 0.4, 0, randf() * 0.3, 0.3)
		elif randi() % 80 == 0:
			var intensity = 0.1 if GameState.wave_state == GameState.WaveLevel.WAVE_LOW else 0.3
			glitch_overlay.color = Color(randf() * 0.3, 0, randf() * 0.2, intensity)
		else:
			glitch_overlay.color.a = lerp(glitch_overlay.color.a, 0.0, 0.08)
	else:
		glitch_overlay.color.a = lerp(glitch_overlay.color.a, 0.0, 0.15)

func _process_screen_shake(delta: float) -> void:
	# Slight permanent shake that grows with wave
	var target_shake = 1.0
	if GameState.wave_state == GameState.WaveLevel.WAVE_HIGH:
		target_shake = 3.0 + checkpoints_passed * 0.5
	
	screen_shake = lerp(screen_shake, target_shake, delta * 2.0)
	
	if player.has_node("Camera2D") and screen_shake > 0.3:
		var cam = player.get_node("Camera2D")
		cam.offset = Vector2(
			randf_range(-screen_shake, screen_shake),
			randf_range(-screen_shake, screen_shake)
		)

# =============================================
#  DEVICE
# =============================================

func _input(event: InputEvent) -> void:
	if death_screen.visible:
		return  # Don't process game input when dead
	
	if event.is_action_pressed("use_device") and GameState.device_assembled:
		use_device()
	
	if dialogue_panel.visible and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")):
		hide_dialogue()
		get_viewport().set_input_as_handled()
		if _pending_transition:
			_pending_transition = false
			go_to_non_euclidean()
		return

func use_device() -> void:
	if GameState.device_charge <= 0:
		show_dialogue("Device is discharged!")
		return
	
	if device_active_local:
		return
	
	device_active_local = true
	GameState.device_active = true
	
	var prev_wave = GameState.wave_state
	GameState.set_wave(GameState.WaveLevel.NORMAL)
	player.controls_inverted = false
	
	wave_indicator.text = "DEVICE ACTIVE"
	wave_indicator.modulate = Color(0.3, 1, 0.3, 1)
	
	# Slow all cars
	for car in $Cars.get_children():
		if car.has_method("set_slow"):
			car.set_slow(true)
	
	# Freeze all NPCs
	for npc in $NPCs.get_children():
		if npc.has_method("set_frozen"):
			npc.set_frozen(true)
	
	# Charge consumption
	for i in 25:
		await get_tree().create_timer(0.2).timeout
		GameState.use_device_charge(1.0)
		update_device_ui()
		if GameState.device_charge <= 0:
			break
	
	# Deactivate
	device_active_local = false
	GameState.device_active = false
	GameState.set_wave(prev_wave)
	
	# Unfreeze NPCs
	for npc in $NPCs.get_children():
		if npc.has_method("set_frozen"):
			npc.set_frozen(false)
	
	# Unslow cars
	for car in $Cars.get_children():
		if car.has_method("set_slow"):
			car.set_slow(false)
	
	if prev_wave == GameState.WaveLevel.WAVE_HIGH:
		wave_indicator.text = "!!! HEAVY INTERFERENCE !!!"
		wave_indicator.modulate = Color(1, 0.3, 0.3, 1)
	else:
		wave_indicator.text = "~ INTERFERENCE ~"
		wave_indicator.modulate = Color(1, 1, 0.5, 1)
	
	update_device_ui()

# =============================================
#  CHECKPOINTS
# =============================================

func _on_checkpoint_body(body: Node2D, cp_id: int) -> void:
	if not body is TopDownPlayer:
		return
	if cp_id <= checkpoints_passed:
		return
	
	checkpoints_passed = cp_id
	last_checkpoint_pos = player.global_position
	
	objective_label.text = "Progress: " + str(cp_id) + "/" + str(total_checkpoints)
	
	# After checkpoint 3 — hint the exit direction
	if cp_id >= 3:
		objective_label.text += "  >>>  EXIT is to the RIGHT"
	
	# Show radio message
	for msg in radio_messages:
		if msg["cp"] == cp_id:
			_show_radio(msg)
			break

func _on_exit_reached(body: Node2D) -> void:
	if not body is TopDownPlayer:
		return
	
	objective_label.text = "City exit found!"
	show_dialogue("You almost made it. Ahead — a strange place.\nSpace behaves... illogically.\n\n[Press E]")
	_pending_transition = true

# =============================================
#  RADIO
# =============================================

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
	
	# Show death screen with fade
	death_screen.visible = true
	death_screen.modulate = Color(1, 1, 1, 0)
	var fade = create_tween()
	fade.tween_property(death_screen, "modulate:a", 1.0, 0.6)

func _on_restart_level() -> void:
	# Restart the city level from scratch
	SceneManager.change_scene("res://scenes/levels/city.tscn")

func _on_restart_game() -> void:
	# Go back to main menu
	GameState.reset()
	SceneManager.change_scene("res://scenes/ui/main_menu.tscn")

func update_hp_ui(hp_val: float) -> void:
	hp_bar.value = hp_val
	hp_bar.max_value = player.max_hp
	hp_label.text = "HP: " + str(int(hp_val))
	
	# Color based on HP
	if hp_val > 60:
		hp_bar.modulate = Color(0.3, 0.8, 0.3, 1)
	elif hp_val > 30:
		hp_bar.modulate = Color(0.9, 0.7, 0.2, 1)
	else:
		hp_bar.modulate = Color(0.9, 0.2, 0.2, 1)

func update_device_ui() -> void:
	device_bar.value = GameState.device_charge
	device_bar.max_value = GameState.device_max_charge
	device_label.text = "Device: " + str(int(GameState.device_charge)) + "%"

func _on_device_charge_changed(_charge: float) -> void:
	update_device_ui()

# =============================================
#  CONTROLS INVERSION
# =============================================

func _invert_controls_briefly() -> void:
	player.controls_inverted = true
	await get_tree().create_timer(1.5).timeout
	if is_instance_valid(player):
		player.controls_inverted = false

# =============================================
#  DIALOGUE
# =============================================

func show_dialogue(text: String) -> void:
	dialogue_panel.visible = true
	dialogue_text.text = text
	player.is_active = false

func hide_dialogue() -> void:
	dialogue_panel.visible = false
	player.is_active = true

# =============================================
#  TRANSITION
# =============================================

func go_to_non_euclidean() -> void:
	# Reset camera shake
	if player.has_node("Camera2D"):
		player.get_node("Camera2D").offset = Vector2.ZERO
	
	GameState.set_chapter(GameState.Chapter.NON_EUCLIDEAN)
	SceneManager.change_scene_glitch("res://scenes/levels/non_euclidean.tscn")
