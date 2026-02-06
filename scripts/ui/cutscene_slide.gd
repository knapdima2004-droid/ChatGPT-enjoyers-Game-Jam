extends Resource
class_name CutsceneSlide

## A single cutscene slide

@export var background: Texture2D
@export_multiline var text: String = ""
@export var glitch_intensity: float = 0.0  # 0.0 - 1.0
@export var duration: float = 0.0  # 0 = wait for click
