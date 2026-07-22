extends CanvasLayer

@onready var health_label: Label = $MarginContainer/VBoxContainer/HealthLabel
@onready var health_bar: ProgressBar = $MarginContainer/VBoxContainer/HealthBar
@onready var stamina_label: Label = $MarginContainer/VBoxContainer/StaminaLabel
@onready var stamina_bar: ProgressBar = $MarginContainer/VBoxContainer/StaminaBar
@onready var load_label: Label = $MarginContainer/VBoxContainer/LoadLabel
@onready var load_bar: ProgressBar = $MarginContainer/VBoxContainer/LoadBar
@onready var food_label: Label = $MarginContainer/VBoxContainer/FoodLabel
@onready var food_bar: ProgressBar = $MarginContainer/VBoxContainer/FoodBar

@onready var crosshair: Label = $Crosshair

@onready var hotbar_container: HBoxContainer = $Hotbar/HotbarContainer
@onready var slot1_label: Label = $Hotbar/HotbarContainer/Slot1/Slot1VBox/Slot1Label
@onready var slot1_count: Label = $Hotbar/HotbarContainer/Slot1/Slot1VBox/Slot1Count
@onready var slot2_label: Label = $Hotbar/HotbarContainer/Slot2/Slot2VBox/Slot2Label
@onready var slot2_count: Label = $Hotbar/HotbarContainer/Slot2/Slot2VBox/Slot2Count

@onready var inventory_panel: Panel = $InventoryPanel
@onready var inv_label_rock: Label = $InventoryPanel/InventoryVBox/InventoryGrid/InvRockSlot/InvRockVBox/InvRockLabel
@onready var inv_label_fruit: Label = $InventoryPanel/InventoryVBox/InventoryGrid/InvFruitSlot/InvFruitVBox/InvFruitLabel

var _inventory_open: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var player = get_tree().get_first_node_in_group("player")
	if player != null:
		if player.has_signal("health_changed"):
			player.health_changed.connect(_on_player_health_changed)
		if player.has_signal("stamina_changed"):
			player.stamina_changed.connect(_on_player_stamina_changed)
		if player.has_signal("load_changed"):
			player.load_changed.connect(_on_player_load_changed)
		if player.has_signal("food_changed"):
			player.food_changed.connect(_on_player_food_changed)
		if player.has_signal("inventory_changed"):
			player.inventory_changed.connect(_on_inventory_changed)
		if player.has_signal("item_picked_up"):
			player.item_picked_up.connect(_on_item_picked_up)
		if player.has_signal("pickup_focus_changed"):
			player.pickup_focus_changed.connect(_on_pickup_focus_changed)

		if "health" in player and "max_health" in player:
			_on_player_health_changed(player.health, player.max_health)
		if "stamina" in player and "max_stamina" in player:
			_on_player_stamina_changed(player.stamina, player.max_stamina)
		if "current_load" in player and "max_load" in player:
			_on_player_load_changed(player.current_load, player.max_load)
		if "food" in player and "max_food" in player:
			_on_player_food_changed(player.food, player.max_food)
		if "inventory" in player and "selected_slot" in player:
			_on_inventory_changed(player.inventory, player.selected_slot)

	crosshair.modulate = Color(1, 1, 1, 1)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		_toggle_inventory()


func _toggle_inventory() -> void:
	_inventory_open = not _inventory_open

	if _inventory_open:
		inventory_panel.visible = true
		inventory_panel.scale = Vector2(0.8, 0.8)
		inventory_panel.modulate = Color(1, 1, 1, 0)
		var t := create_tween()
		t.tween_property(inventory_panel, "scale", Vector2.ONE, 0.25)
		t.tween_property(inventory_panel, "modulate:a", 1.0, 0.25)
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		var t2 := create_tween()
		t2.tween_property(inventory_panel, "scale", Vector2(0.8, 0.8), 0.2)
		t2.tween_property(inventory_panel, "modulate:a", 0.0, 0.2)
		t2.finished.connect(func() -> void:
			inventory_panel.visible = false
		)
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _on_player_health_changed(current: float, max_value: float) -> void:
	if max_value <= 0.0:
		return
	health_bar.max_value = max_value
	health_bar.value = current
	health_label.text = "Vie : %d / %d" % [int(current), int(max_value)]


func _on_player_stamina_changed(current: float, max_value: float) -> void:
	if max_value <= 0.0:
		return
	stamina_bar.max_value = max_value
	stamina_bar.value = current
	stamina_label.text = "Endurance : %d / %d" % [int(current), int(max_value)]


func _on_player_load_changed(current: float, max_value: float) -> void:
	if max_value <= 0.0:
		return
	load_bar.max_value = max_value
	load_bar.value = current
	load_label.text = "Charge : %d / %d" % [int(current), int(max_value)]


func _on_player_food_changed(current: float, max_value: float) -> void:
	if max_value <= 0.0:
		return
	food_bar.max_value = max_value
	food_bar.value = current
	food_label.text = "Nourriture : %d / %d" % [int(current), int(max_value)]


func _on_inventory_changed(inventory: Dictionary, selected_slot: String) -> void:
	var rock_count := 0
	if inventory.has("rock"):
		rock_count = int(inventory["rock"])
	var fruit_count := 0
	if inventory.has("fruit"):
		fruit_count = int(inventory["fruit"])

	# Hotbar style Minecraft : slot 1 = pierre, slot 2 = fruit
	slot1_label.text = "Pierre"
	slot1_count.text = str(rock_count)
	slot2_label.text = "Fruit"
	slot2_count.text = str(fruit_count)

	# Bordure visuelle pour le slot sélectionné (simple variation d'opacité)
	var slot1_panel: Panel = $Hotbar/HotbarContainer/Slot1
	var slot2_panel: Panel = $Hotbar/HotbarContainer/Slot2
	slot1_panel.modulate = Color(1, 1, 1, 1)
	slot2_panel.modulate = Color(1, 1, 1, 1)
	if selected_slot == "rock":
		slot1_panel.modulate = Color(1, 1, 1, 1)
		slot2_panel.modulate = Color(0.7, 0.7, 0.7, 1)
	elif selected_slot == "fruit":
		slot1_panel.modulate = Color(0.7, 0.7, 0.7, 1)
		slot2_panel.modulate = Color(1, 1, 1, 1)

	inv_label_rock.text = "Pierres : %d" % rock_count
	inv_label_fruit.text = "Fruits : %d" % fruit_count


func _on_item_picked_up(item_type: String) -> void:
	var t := create_tween()
	t.tween_property(crosshair, "scale", Vector2(1.4, 1.4), 0.1)
	t.tween_property(crosshair, "scale", Vector2.ONE, 0.1)


func _on_pickup_focus_changed(can_pickup: bool) -> void:
	if can_pickup:
		crosshair.modulate = Color(0.3, 1.0, 0.3, 1.0)
	else:
		crosshair.modulate = Color(1, 1, 1, 1)
