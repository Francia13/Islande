extends CharacterBody3D

signal health_changed(current: float, max_value: float)
signal stamina_changed(current: float, max_value: float)
signal load_changed(current: float, max_value: float)
signal food_changed(current: float, max_value: float)
signal inventory_changed(inventory: Dictionary, selected_slot: String)
signal item_picked_up(item_type: String)
signal pickup_focus_changed(can_pickup: bool)


const ROCK_MODEL_PATH := "res://assets/kenney_survival-kit/Models/GLB format/rock-a.glb"
const FRUIT_MODEL_PATH := "res://assets/kenney_food-kit/Models/GLB format/apple.glb"
@export var move_speed: float = 6.0
@export var mouse_sensitivity: float = 0.005
@export var jump_velocity: float = 5.0

@export var max_health: float = 100.0
@export var max_stamina: float = 100.0
@export var max_load: float = 50.0
@export var max_food: float = 100.0

@export var food_drain_per_second: float = 0.05
@export var hunger_damage_per_second: float = 5.0
@export var health_regen_per_second: float = 4.0
@export var food_threshold_for_regen: float = 40.0

# Stamina behaviour
@export var sprint_speed_multiplier: float = 1.7
@export var stamina_drain_sprint: float = 12.0
@export var stamina_drain_jump: float = 15.0
@export var stamina_regen_rate: float = 18.0
@export var fatigue_threshold: float = 10.0

# Damage over time
@export var fatigue_damage_per_sec: float = 2.0
@export var overload_damage_per_sec: float = 2.0
@export var water_damage_per_sec: float = 8.0
@export var water_level_y: float = -1.0

# Falls when too tired / overloaded
@export var exhaustion_fall_damage: float = 20.0
@export var overload_fall_damage: float = 15.0
@export var fall_chance_interval: float = 1.0
@export var fall_chance_denominator: int = 5

# Inventory weights
@export var rock_weight: float = 5.0
@export var fruit_weight: float = 1.0

var health: float = 0.0
var stamina: float = 0.0
var current_load: float = 0.0
var food: float = 100.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

var look_rot_x: float = 0.0
var look_rot_y: float = 0.0

@onready var camera: Camera3D = $Camera3D
@onready var sfx_pickup: AudioStreamPlayer3D = $SFXPickup
@onready var sfx_eat: AudioStreamPlayer3D = $SFXEat
@onready var sfx_throw: AudioStreamPlayer3D = $SFXThrow


# Simple inventory: nombre de pierres / fruits
var inventory := {
	"rock": 0,
	"fruit": 0,
}
var selected_slot: String = "rock"

# État de chute / animation
var _is_falling: bool = false
var _fall_timer: float = 0.0
var _can_move: bool = true
var _time_since_fatigue_roll: float = 0.0
var _time_since_overload_roll: float = 0.0
var _current_focus_pickable: bool = false

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	health = max_health
	stamina = max_stamina
	food = max_food

	emit_signal("health_changed", health, max_health)
	emit_signal("stamina_changed", stamina, max_stamina)
	emit_signal("load_changed", current_load, max_load)
	emit_signal("food_changed", food, max_food)
	emit_signal("inventory_changed", inventory, selected_slot)

	add_to_group("player")
	_place_on_ground()


func _place_on_ground() -> void:
	# Try to put the player on top of the island at start
	var space_state = get_world_3d().direct_space_state
	var from = Vector3(0, 200.0, 0)
	var to = Vector3(0, -200.0, 0)
	var params = PhysicsRayQueryParameters3D.create(from, to)
	var result = space_state.intersect_ray(params)

	if result.has("position"):
		global_position = result["position"] + Vector3.UP * 2.0
	else:
		global_position = Vector3(0, 10, 0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and not _is_falling and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		look_rot_y -= event.relative.x * mouse_sensitivity
		look_rot_x -= event.relative.y * mouse_sensitivity
		look_rot_x = clamp(look_rot_x, -1.5, 1.5)

		rotation.y = look_rot_y
		camera.rotation.x = look_rot_x

	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _physics_process(delta: float) -> void:
	var input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y))
	direction.y = 0.0
	direction = direction.normalized()

	var is_moving := direction.length() > 0.0
	var is_sprinting := false
	var current_speed := move_speed

	_update_focus_target()

	if Input.is_action_pressed("sprint") and stamina > 0.0 and is_moving and not _is_falling:
		is_sprinting = true
		current_speed *= sprint_speed_multiplier

	_update_stamina(delta, is_sprinting and is_moving)

	var vel = velocity

	if not _is_falling and _can_move and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if not is_on_floor():
			vel.y -= gravity * delta
		else:
			if Input.is_action_just_pressed("jump") and stamina >= stamina_drain_jump:
				vel.y = jump_velocity
				stamina = max(stamina - stamina_drain_jump, 0.0)
				emit_signal("stamina_changed", stamina, max_stamina)

		vel.x = direction.x * current_speed
		vel.z = direction.z * current_speed
	else:
		# Pendant la chute on ne contrôle plus le joueur
		vel.x = 0.0
		vel.z = 0.0
		vel.y -= gravity * delta

	velocity = vel
	move_and_slide()

	_handle_environment_and_fatigue(delta, is_moving, is_sprinting)
	_update_fall_state(delta)
	_handle_interactions()



func _update_focus_target() -> void:
	var from = camera.global_position
	var to = from + -camera.global_transform.basis.z * 3.0

	var params := PhysicsRayQueryParameters3D.create(from, to)
	params.collide_with_areas = false
	params.collide_with_bodies = true

	var space = get_world_3d().direct_space_state
	var result = space.intersect_ray(params)

	var can_pick := false
	if result:
		var node: Node = result["collider"]
		while node != null and not (node is Node3D and (node.is_in_group("pickup_rock") or node.is_in_group("pickup_fruit"))):
			node = node.get_parent()
		if node != null:
			can_pick = true

	if can_pick != _current_focus_pickable:
		_current_focus_pickable = can_pick
		emit_signal("pickup_focus_changed", _current_focus_pickable)


func _get_first_mesh_from_node(node: Node) -> Mesh:
	if node is MeshInstance3D and node.mesh != null:
		return node.mesh
	for child in node.get_children():
		var m = _get_first_mesh_from_node(child)
		if m != null:
			return m
	return null


func _create_drop_body(path: String, group_name: String) -> RigidBody3D:
	var res = load(path)
	var body := RigidBody3D.new()
	body.add_to_group(group_name)

	var mesh: Mesh = null

	if res is PackedScene:
		var inst: Node3D = res.instantiate()
		body.add_child(inst)
		mesh = _get_first_mesh_from_node(inst)
	elif res is Mesh:
		var mi := MeshInstance3D.new()
		mi.mesh = res
		body.add_child(mi)
		mesh = res

	if mesh != null:
		var shape := mesh.create_trimesh_shape()
		if shape != null:
			var col := CollisionShape3D.new()
			col.shape = shape
			body.add_child(col)

	# Assure que l'objet jeté collide bien avec le sol (layer/mask par défaut)
	body.collision_layer = 1
	body.collision_mask = 1

	return body
func _update_stamina(delta: float, is_sprinting: bool) -> void:
	if is_sprinting:
		stamina = max(stamina - stamina_drain_sprint * delta, 0.0)
	else:
		stamina = min(stamina + stamina_regen_rate * delta, max_stamina)

	emit_signal("stamina_changed", stamina, max_stamina)


func _handle_environment_and_fatigue(delta: float, is_moving: bool, is_sprinting: bool) -> void:
	var in_water := global_position.y < water_level_y

	if in_water:
		_apply_damage(water_damage_per_sec * delta)

	var is_fatigued := stamina <= fatigue_threshold
	if is_fatigued:
		_apply_damage(fatigue_damage_per_sec * delta)
		_time_since_fatigue_roll += delta
		if _time_since_fatigue_roll >= fall_chance_interval and not _is_falling:
			_time_since_fatigue_roll = 0.0
			if is_moving or is_sprinting:
				if _roll_fall_chance():
					_trigger_fall("fatigue")
	else:
		_time_since_fatigue_roll = 0.0

	var overloaded := current_load > max_load
	if overloaded:
		_apply_damage(overload_damage_per_sec * delta)
		_time_since_overload_roll += delta
		if _time_since_overload_roll >= fall_chance_interval and not _is_falling:
			_time_since_overload_roll = 0.0
			if is_moving:
				if _roll_fall_chance():
					_trigger_fall("overload")
	else:
		_time_since_overload_roll = 0.0

	_update_hunger_and_regen(delta)


func _update_hunger_and_regen(delta: float) -> void:
	if max_food <= 0.0:
		return

	# Drain de nourriture au fil du temps
	food = max(food - food_drain_per_second * delta, 0.0)

	# Dégâts si on a trop faim
	if food <= 0.0:
		_apply_damage(hunger_damage_per_second * delta)
	elif food >= food_threshold_for_regen and health < max_health:
		# Régénération de vie tant qu'on a assez de nourriture
		var heal_amount := health_regen_per_second * delta
		var missing_health := max_health - health
		if heal_amount > missing_health:
			heal_amount = missing_health
		health += heal_amount

		# Coût en nourriture proportionnel à la quantité soignée
		var food_cost := heal_amount
		food = max(food - food_cost, 0.0)
		emit_signal("health_changed", health, max_health)

	emit_signal("food_changed", food, max_food)


func _roll_fall_chance() -> bool:
	if fall_chance_denominator <= 1:
		return true
	var roll := randi() % fall_chance_denominator
	return roll == 0


func _trigger_fall(reason: String) -> void:
	if _is_falling:
		return

	_is_falling = true
	_fall_timer = 0.0
	_can_move = false

	var damage_amount: float = 0.0
	if reason == "fatigue":
		damage_amount = exhaustion_fall_damage
	elif reason == "overload":
		damage_amount = overload_fall_damage

	# Chute : on prend des dégâts, mais on NE meurt pas forcément
	_apply_damage(damage_amount)

	# Petite animation avec un Tween sur la caméra
	var tween := create_tween()
	var target_rot_x := camera.rotation.x + deg_to_rad(45.0)
	tween.tween_property(camera, "rotation:x", target_rot_x, 0.4)


func _update_fall_state(delta: float) -> void:
	if not _is_falling:
		return

	_fall_timer += delta
	if _fall_timer >= 2.0:
		# Il se relève après 2 secondes
		_is_falling = false
		_can_move = true
		_fall_timer = 0.0
		# On remet la caméra à une rotation raisonnable
		camera.rotation.x = clamp(camera.rotation.x, -1.5, 0.2)


func _apply_damage(amount: float) -> void:
	if amount <= 0.0:
		return

	health = max(health - amount, 0.0)
	emit_signal("health_changed", health, max_health)

	if health <= 0.0:
		_on_death()


func _on_death() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	# Comportement simple : recharger la scène actuelle
	if get_tree() != null:
		get_tree().reload_current_scene()


func _handle_interactions() -> void:
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return

	# Ramassage
	if Input.is_action_just_pressed("interact"):
		_try_pickup()

	# Utilisation d'objet
	if Input.is_action_just_pressed("use_item"):
		_use_current_item()

	# Drop d'objet
	if Input.is_action_just_pressed("drop_item"):
		_drop_current_item()

	# Changer de slot (simple toggle entre pierre / fruit)
	if Input.is_action_just_pressed("next_item"):
		_cycle_item()

func _cycle_item() -> void:
	if selected_slot == "rock":
		selected_slot = "fruit"
	else:
		selected_slot = "rock"

	emit_signal("inventory_changed", inventory, selected_slot)


func _try_pickup() -> void:
	var from = camera.global_position
	var to = from + -camera.global_transform.basis.z * 3.0

	var params := PhysicsRayQueryParameters3D.create(from, to)
	params.collide_with_areas = false
	params.collide_with_bodies = true

	var space = get_world_3d().direct_space_state
	var result = space.intersect_ray(params)
	if not result:
		return

	var node: Node = result["collider"]
	while node != null and not (node is Node3D and (node.is_in_group("pickup_rock") or node.is_in_group("pickup_fruit"))):
		node = node.get_parent()

	if node == null:
		return

	if node.is_in_group("pickup_rock"):
		inventory["rock"] += 1
		current_load += rock_weight
		emit_signal("load_changed", current_load, max_load)
		emit_signal("inventory_changed", inventory, selected_slot)
		emit_signal("item_picked_up", "rock")
		if sfx_pickup:
			sfx_pickup.play()
		node.queue_free()
	elif node.is_in_group("pickup_fruit"):
		inventory["fruit"] += 1
		current_load += fruit_weight
		emit_signal("load_changed", current_load, max_load)
		emit_signal("inventory_changed", inventory, selected_slot)
		emit_signal("item_picked_up", "fruit")
		if sfx_pickup:
			sfx_pickup.play()
		node.queue_free()


func _use_current_item() -> void:
	match selected_slot:
		"fruit":
			if inventory["fruit"] <= 0:
				return
			inventory["fruit"] -= 1
			current_load = max(current_load - fruit_weight, 0.0)
			emit_signal("load_changed", current_load, max_load)
			emit_signal("inventory_changed", inventory, selected_slot)

			# Effet simple : on soigne un peu et on remonte la nourriture
			health = min(health + 15.0, max_health)
			food = min(food + 20.0, max_food)
			emit_signal("health_changed", health, max_health)
			emit_signal("food_changed", food, max_food)
			if sfx_eat:
				sfx_eat.play()
		"rock":
			if inventory["rock"] <= 0:
				return
			# Pas d'effet pour le moment, les pierres serviront plus tard
			emit_signal("inventory_changed", inventory, selected_slot)


func _drop_current_item() -> void:
	var spawn_pos = global_position + -camera.global_transform.basis.z * 1.5 + Vector3(0, 1.0, 0)
	if sfx_throw:
		sfx_throw.play()
	match selected_slot:
		"rock":
			if inventory["rock"] <= 0:
				return
			inventory["rock"] -= 1
			current_load = max(current_load - rock_weight, 0.0)
			emit_signal("load_changed", current_load, max_load)
			emit_signal("inventory_changed", inventory, selected_slot)

			var body := _create_drop_body(ROCK_MODEL_PATH, "pickup_rock")
			body.name = "DroppedRock"
			body.global_position = spawn_pos
			var forward := -camera.global_transform.basis.z
			body.linear_velocity = forward * 12.0
			body.angular_velocity = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 4.0
			get_tree().current_scene.add_child(body)

		"fruit":
			if inventory["fruit"] <= 0:
				return
			inventory["fruit"] -= 1
			current_load = max(current_load - fruit_weight, 0.0)
			emit_signal("load_changed", current_load, max_load)
			emit_signal("inventory_changed", inventory, selected_slot)

			var body2 := _create_drop_body(FRUIT_MODEL_PATH, "pickup_fruit")
			body2.name = "DroppedFruit"
			body2.global_position = spawn_pos
			var forward2 := -camera.global_transform.basis.z
			body2.linear_velocity = forward2 * 10.0
			body2.angular_velocity = Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 3.0
			get_tree().current_scene.add_child(body2)