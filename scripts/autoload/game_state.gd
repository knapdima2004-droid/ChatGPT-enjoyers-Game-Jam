extends Node

## Global game state — autoload (singleton)

## Wave states
enum WaveLevel { NORMAL, WAVE_LOW, WAVE_HIGH }

## Current wave state
var wave_state: WaveLevel = WaveLevel.NORMAL

## Wave pulse
var wave_pulse_timer: float = 0.0
var wave_pulse_interval: float = 8.0  # Seconds between pulses
var wave_pulse_active: bool = false
var wave_pulse_duration: float = 0.5  # Pulse duration

## Game progress
var collected_items: Array[String] = []
var required_items: Array[String] = ["Coil", "Capacitor", "CopperWire", "BatteryCell", "ShieldPlate", "CircuitBoard"]
var device_assembled: bool = false
var device_charge: float = 100.0
var device_max_charge: float = 100.0
var device_active: bool = false

## Current chapter
enum Chapter { MENU, PROLOGUE, BASEMENT_INTRO, STORAGE, BASEMENT_ASSEMBLY, CITY, NON_EUCLIDEAN, MILITARY_BASE, FINALE }
var current_chapter: Chapter = Chapter.MENU

## Signals
signal wave_changed(new_state: WaveLevel)
signal wave_pulse_triggered()
signal item_collected(item_name: String)
signal all_items_collected()
signal device_charge_changed(charge: float)
signal chapter_changed(chapter: Chapter)

func _process(delta: float) -> void:
	if wave_state != WaveLevel.NORMAL:
		wave_pulse_timer += delta
		
		if wave_pulse_active:
			if wave_pulse_timer >= wave_pulse_duration:
				wave_pulse_active = false
				wave_pulse_timer = 0.0
		else:
			var interval = wave_pulse_interval
			if wave_state == WaveLevel.WAVE_HIGH:
				interval = wave_pulse_interval * 0.5  # Pulses more frequent during high wave
			
			if wave_pulse_timer >= interval:
				wave_pulse_active = true
				wave_pulse_timer = 0.0
				wave_pulse_triggered.emit()

## Set wave state
func set_wave(state: WaveLevel) -> void:
	if wave_state != state:
		wave_state = state
		wave_changed.emit(state)
		print("[WaveState] Changed to: ", WaveLevel.keys()[state])

## Collect item
func collect_item(item_name: String) -> void:
	if item_name not in collected_items:
		collected_items.append(item_name)
		item_collected.emit(item_name)
		print("[GameState] Collected: ", item_name)
		
		if collected_items.size() >= required_items.size():
			all_items_collected.emit()

## Check if item is collected
func has_item(item_name: String) -> bool:
	return item_name in collected_items

## All items collected?
func all_collected() -> bool:
	for item in required_items:
		if item not in collected_items:
			return false
	return true

## Use device charge
func use_device_charge(amount: float) -> bool:
	if not device_assembled or device_charge <= 0:
		return false
	device_charge = max(0, device_charge - amount)
	device_charge_changed.emit(device_charge)
	return true

## Recharge device
func recharge_device(amount: float) -> void:
	device_charge = min(device_max_charge, device_charge + amount)
	device_charge_changed.emit(device_charge)

## Switch chapter
func set_chapter(chapter: Chapter) -> void:
	current_chapter = chapter
	chapter_changed.emit(chapter)

## Reset for new game
func reset() -> void:
	wave_state = WaveLevel.NORMAL
	wave_pulse_timer = 0.0
	wave_pulse_active = false
	collected_items.clear()
	device_assembled = false
	device_charge = 100.0
	device_active = false
	current_chapter = Chapter.MENU
