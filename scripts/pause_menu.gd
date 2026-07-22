extends CanvasLayer

var is_shown := false

var _panel: Panel
var _vbox: VBoxContainer
var _resume_button: Button
var _main_menu_button: Button
var _quit_button: Button

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _build_ui()
    _set_visible(false)

func _build_ui() -> void:
    _panel = Panel.new()
    add_child(_panel)
    _panel.anchor_left = 0.5
    _panel.anchor_top = 0.5
    _panel.anchor_right = 0.5
    _panel.anchor_bottom = 0.5
    _panel.offset_left = -150.0
    _panel.offset_top = -120.0
    _panel.offset_right = 150.0
    _panel.offset_bottom = 120.0

    _vbox = VBoxContainer.new()
    _panel.add_child(_vbox)
    _vbox.anchor_left = 0.0
    _vbox.anchor_top = 0.0
    _vbox.anchor_right = 1.0
    _vbox.anchor_bottom = 1.0
    _vbox.offset_left = 20.0
    _vbox.offset_top = 20.0
    _vbox.offset_right = -20.0
    _vbox.offset_bottom = -20.0
    _vbox.grow_vertical = Control.GROW_DIRECTION_BOTH
    _vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH

    var title_label := Label.new()
    title_label.text = "Pause"
    title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _vbox.add_child(title_label)

    _resume_button = Button.new()
    _resume_button.text = "Continuer"
    _resume_button.pressed.connect(_on_resume_pressed)
    _vbox.add_child(_resume_button)

    _main_menu_button = Button.new()
    _main_menu_button.text = "Menu principal"
    _main_menu_button.pressed.connect(_on_main_menu_pressed)
    _vbox.add_child(_main_menu_button)

    _quit_button = Button.new()
    _quit_button.text = "Quitter"
    _quit_button.pressed.connect(_on_quit_pressed)
    _vbox.add_child(_quit_button)

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
        if is_shown:
            _set_visible(false)
        else:
            _set_visible(true)

func _set_visible(show: bool) -> void:
    is_shown = show
    if show:
        visible = true
        get_tree().paused = true
        Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
    else:
        visible = false
        get_tree().paused = false
        Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _on_resume_pressed() -> void:
    _set_visible(false)

func _on_main_menu_pressed() -> void:
    _set_visible(false)
    get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _on_quit_pressed() -> void:
    get_tree().quit()
