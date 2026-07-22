extends Node3D

@export var auto_rotation_speed: float = 0.3
@export var manual_rotation_speed: float = 1.5
@export var cloud_rotation_speed: float = 0.1

@onready var clouds_container: Node3D = $ModelRoot/CloudsContainer

func _process(delta: float) -> void:
    var rotation_delta := auto_rotation_speed
    var input_dir := Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left")
    rotation_delta += manual_rotation_speed * input_dir
    rotate_y(rotation_delta * delta)

    if clouds_container:
        clouds_container.rotate_y(cloud_rotation_speed * delta)
