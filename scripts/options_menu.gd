extends Control

@onready var background_viewport: SubViewport = $BackgroundViewport
@onready var back_button: Button = $BackButton
@onready var vsync_option: OptionButton = $TabContainer/Video/CenterContainer/VBox/VsyncHBox/VsyncOption
@onready var music_slider: HSlider = $TabContainer/Audio/CenterContainer/VBox/MusicHBox/MusicSlider
@onready var sfx_slider: HSlider = $TabContainer/Audio/CenterContainer/VBox/SfxHBox/SfxSlider

func _ready() -> void:
	_update_viewport_size()
	get_viewport().size_changed.connect(_update_viewport_size)
	back_button.pressed.connect(_on_back_pressed)

	_init_vsync_options()
	_load_settings()

	vsync_option.item_selected.connect(_on_vsync_selected)
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)

func _update_viewport_size() -> void:
	if background_viewport:
		background_viewport.size = get_viewport().size

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _init_vsync_options() -> void:
	if vsync_option.get_item_count() == 0:
		vsync_option.add_item("Activé")
		vsync_option.add_item("Désactivé")

	var current_mode: int = DisplayServer.window_get_vsync_mode()
	if current_mode == DisplayServer.VSYNC_ENABLED:
		vsync_option.select(0)
	else:
		vsync_option.select(1)

func _on_vsync_selected(index: int) -> void:
	var enabled: bool = (index == 0)
	if enabled:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_save_settings()

func _on_music_changed(value: float) -> void:
	_apply_music_volume(value)
	_save_settings()

func _on_sfx_changed(value: float) -> void:
	_apply_sfx_volume(value)
	_save_settings()

func _apply_music_volume(value: float) -> void:
	var bus := AudioServer.get_bus_index("Music")
	if bus == -1:
		bus = AudioServer.get_bus_index("Master")
	var db := linear_to_db(clamp(value, 0.001, 1.0))
	AudioServer.set_bus_volume_db(bus, db)

func _apply_sfx_volume(value: float) -> void:
	var bus := AudioServer.get_bus_index("SFX")
	if bus == -1:
		bus = AudioServer.get_bus_index("Master")
	var db := linear_to_db(clamp(value, 0.001, 1.0))
	AudioServer.set_bus_volume_db(bus, db)

func _load_settings() -> void:
	var cfg := ConfigFile.new()
	var err := cfg.load("user://settings.cfg")
	if err != OK:
		return

	var vsync_enabled: bool = cfg.get_value("video", "vsync", true)
	if vsync_enabled:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
		vsync_option.select(0)
	else:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		vsync_option.select(1)

	var music_value: float = cfg.get_value("audio", "music", music_slider.value)
	music_slider.value = music_value
	_apply_music_volume(music_value)

	var sfx_value: float = cfg.get_value("audio", "sfx", sfx_slider.value)
	sfx_slider.value = sfx_value
	_apply_sfx_volume(sfx_value)
	
func _save_settings() -> void:
	var cfg := ConfigFile.new()
	var vsync_enabled: bool = (vsync_option.selected == 0)
	cfg.set_value("video", "vsync", vsync_enabled)
	cfg.set_value("audio", "music", music_slider.value)
	cfg.set_value("audio", "sfx", sfx_slider.value)
	cfg.save("user://settings.cfg")
