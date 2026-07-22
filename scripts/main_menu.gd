extends Control

@onready var background_viewport: SubViewport = $BackgroundViewport
@onready var start_button: Button = $ButtonsRoot/VBoxContainer/StartButton
@onready var option_button: Button = $ButtonsRoot/VBoxContainer/OptionButton
@onready var quit_button: Button = $ButtonsRoot/VBoxContainer/QuitButton

func _ready() -> void:
	_apply_settings_from_config()
	_update_viewport_size()
	get_viewport().size_changed.connect(_update_viewport_size)
	start_button.pressed.connect(_on_start_pressed)
	option_button.pressed.connect(_on_option_pressed)
	quit_button.pressed.connect(_on_quit_pressed)

func _update_viewport_size() -> void:
	if background_viewport:
		background_viewport.size = get_viewport().size

func _on_start_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _on_option_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/OptionsMenu.tscn")

func _on_quit_pressed() -> void:
	get_tree().quit()

func _apply_settings_from_config() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load("user://settings.cfg")
	if err != OK:
		return

	var vsync_enabled: bool = cfg.get_value("video", "vsync", false)
	if vsync_enabled:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)

	var music_value: float = cfg.get_value("audio", "music", 0.7)
	var sfx_value: float = cfg.get_value("audio", "sfx", 0.7)

	var music_bus := AudioServer.get_bus_index("Music")
	if music_bus == -1:
		music_bus = AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(music_bus, linear_to_db(clamp(music_value, 0.001, 1.0)))

	var sfx_bus := AudioServer.get_bus_index("SFX")
	if sfx_bus == -1:
		sfx_bus = AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(sfx_bus, linear_to_db(clamp(sfx_value, 0.001, 1.0)))
