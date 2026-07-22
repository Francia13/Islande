extends Node3D

@export var island_radius: float = 120.0
@export var seed: int = -1
@export var min_caves: int = 1
@export var max_caves: int = 3

@export var forest_density: float = 1.1
@export var rock_density: float = 2.0
@export var fruit_density: float = 1.2
@export var grass_density: float = 1.5

const BASE_TREE_COUNT = 180
const BASE_ROCK_COUNT = 70
const BASE_FRUIT_COUNT = 60
const BASE_GRASS_COUNT = 60

# Biome bands (fractions of island_radius)
const BEACH_INNER = 0.78
const BEACH_OUTER = 1.05
const FOREST_INNER = 0.30
const FOREST_OUTER = 0.78
const MOUNTAIN_OUTER = 0.30


# Forest trees (normal trees from survival kit)
const FOREST_TREE_PATHS = [
    "res://assets/kenney_survival-kit/Models/GLB format/tree.glb"
]

# Beach trees (palms)
const BEACH_TREE_PATHS = [
	"res://assets/kenney_pirate-kit/Models/GLB format/palm-straight.glb",
    "res://assets/kenney_pirate-kit/Models/GLB format/palm-bend.glb"
]


const ROCK_SCENE_PATHS = [
	"res://assets/kenney_survival-kit/Models/GLB format/rock-a.glb",
	"res://assets/kenney_survival-kit/Models/GLB format/rock-b.glb",
	"res://assets/kenney_survival-kit/Models/GLB format/rock-c.glb"
]

const FRUIT_SCENE_PATHS = [
	"res://assets/kenney_food-kit/Models/GLB format/apple.glb",
	"res://assets/kenney_food-kit/Models/GLB format/banana.glb",
    "res://assets/kenney_food-kit/Models/GLB format/orange.glb"
]

const GRASS_SCENE_PATHS = [
	"res://assets/kenney_survival-kit/Models/GLB format/grass.glb",
	"res://assets/kenney_survival-kit/Models/GLB format/grass-large.glb",
	"res://assets/Stylized_Nature_MegaKit-zip/Grass/Grass.fbx",
    "res://assets/Stylized_Nature_MegaKit-zip/Bush/Bush_Common.fbx"
]

const CRASHED_PLANE_SCENE_PATH = "res://assets/Airplane/1405 Plane.obj"

var rng: RandomNumberGenerator

var tree_positions: Array = []

var crashed_plane_position: Vector3 = Vector3.ZERO
var has_crashed_plane: bool = false

@export var smoke_scene: PackedScene
@export var fire_scene: PackedScene


func _ready() -> void:
	_init_rng()
	_spawn_island()
	_spawn_sea() 
	_spawn_crashed_plane()   # plane first
	_spawn_forest()
	_spawn_beach_trees()
	_spawn_rocks()
	_spawn_grass()
	_spawn_fruits()
	_spawn_caves()


func _init_rng() -> void:
	rng = RandomNumberGenerator.new()
	if seed == -1:
		rng.randomize()
	else:
		rng.seed = seed


# -----------------------------------------------------------
# ISLAND HEIGHT (fake noise, no FastNoiseLite)
# -----------------------------------------------------------

func _island_height(x: float, z: float) -> float:
	var dist = Vector2(x, z).length() / island_radius
	if dist > 1.0:
		return -4.0   # outside island -> underwater

	var radial = (1.0 - dist) * 12.0  # hill in the middle

	# simple “noise” using sin/cos so we avoid extra classes
	var n = (sin(x * 0.05) + cos(z * 0.05)) * 2.0
	return radial + n


# -----------------------------------------------------------
# GENERATE ISLAND MESH + COLLISION
# -----------------------------------------------------------

func _spawn_island() -> void:
	var mesh = _generate_island_mesh()
	if mesh == null:
		push_warning("Failed to generate island mesh")
		return

	var body = StaticBody3D.new()
	body.name = "Island"

	var mesh_instance = MeshInstance3D.new()
	mesh_instance.mesh = mesh

	# --- NEW: biome material using vertex colors ---
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mesh_instance.material_override = mat
	# ------------------------------------------------

	body.add_child(mesh_instance)

	var shape = mesh.create_trimesh_shape()
	if shape != null:
		var col = CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)

	add_child(body)



func _generate_island_mesh() -> Mesh:
	var RES = 128
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var size = island_radius * 2.0
	var step = size / float(RES - 1)

	for z in range(RES - 1):
		for x in range(RES - 1):
			var wx0 = -island_radius + x * step
			var wx1 = -island_radius + (x + 1) * step
			var wz0 = -island_radius + z * step
			var wz1 = -island_radius + (z + 1) * step

			var p00 = Vector3(wx0, _island_height(wx0, wz0), wz0)
			var p10 = Vector3(wx1, _island_height(wx1, wz0), wz0)
			var p01 = Vector3(wx0, _island_height(wx0, wz1), wz1)
			var p11 = Vector3(wx1, _island_height(wx1, wz1), wz1)

			var c00 = _get_biome_color(p00)
			var c10 = _get_biome_color(p10)
			var c01 = _get_biome_color(p01)
			var c11 = _get_biome_color(p11)

			# triangle 1
			st.set_color(c00)
			st.add_vertex(p00)
			st.set_color(c10)
			st.add_vertex(p10)
			st.set_color(c11)
			st.add_vertex(p11)

			# triangle 2
			st.set_color(c00)
			st.add_vertex(p00)
			st.set_color(c11)
			st.add_vertex(p11)
			st.set_color(c01)
			st.add_vertex(p01)

	st.generate_normals()
	return st.commit()


# -----------------------------------------------------------
# UTILS
# -----------------------------------------------------------

func _is_underwater(pos: Vector3) -> bool:
	return pos.y < -2.5  # sea surface is -3.0

func _get_biome_color(pos: Vector3) -> Color:
	var dist_ratio = Vector2(pos.x, pos.z).length() / island_radius
	var h = pos.y

	# Beach: outer ring
	if dist_ratio > 0.78:
		# light yellowish sand
		return Color(0.95, 0.9, 0.75, 1.0)

	# Forest: mid ring
	if dist_ratio > 0.3:
		# slightly varied green
		var base = Color(0.25, 0.65, 0.28, 1.0)
		var darker = Color(0.15, 0.5, 0.18, 1.0)
		var t = clamp((h - 2.0) / 8.0, -0.5, 0.5)
		# remap t from [-0.5, 0.5] to [0,1]
		t = (t + 0.5)
		return base.lerp(darker, t)


	# Mountain / inner area: more rocky
	var rock_base = Color(0.55, 0.55, 0.6, 1.0)
	var rock_dark = Color(0.3, 0.3, 0.35, 1.0)
	var t2 = clamp((h - 4.0) / 10.0, 0.0, 1.0)
	return rock_dark.lerp(rock_base, t2)


func _random_point_in_radius(inner_radius: float, outer_radius: float) -> Vector3:
	var angle = rng.randf() * TAU
	var r = sqrt(rng.randf()) * (outer_radius - inner_radius) + inner_radius
	var x = cos(angle) * r
	var z = sin(angle) * r
	return Vector3(x, 0.0, z)


func _get_ground_position(x: float, z: float) -> Vector3:
	var space := get_world_3d().direct_space_state

	var query := PhysicsRayQueryParameters3D.new()
	query.from = Vector3(x, 200.0, z)
	query.to = Vector3(x, -200.0, z)
	query.collide_with_bodies = true
	query.collide_with_areas = false

	var result := space.intersect_ray(query)

	if result.has("position"):
		return result["position"]

	return Vector3(x, 0, z)



func _get_first_mesh_from_node(node: Node) -> Mesh:
	if node is MeshInstance3D and node.mesh != null:
		return node.mesh
	for child in node.get_children():
		var m = _get_first_mesh_from_node(child)
		if m != null:
			return m
	return null


func _spawn_mesh_or_scene(path: String) -> Node3D:
	var res = load(path)
	if res == null:
		push_warning("Failed to load: " + path)
		return null

	# If it’s already a scene, we may still need to add collision manually
	if res is PackedScene:
		var inst: Node3D = res.instantiate()

		# For trees, rocks and fruits we wrap the instantiated scene in a StaticBody3D
		# so the player can collide with them.
		if path in FOREST_TREE_PATHS or path in BEACH_TREE_PATHS or path in ROCK_SCENE_PATHS or path in FRUIT_SCENE_PATHS:
			var body := StaticBody3D.new()
			body.add_child(inst)

			var mesh: Mesh = _get_first_mesh_from_node(inst)
			if mesh != null:
				var shape := mesh.create_trimesh_shape()
				if shape != null:
					var col := CollisionShape3D.new()
					col.shape = shape
					body.add_child(col)
				else:
					push_warning("Failed to create collision shape (scene) for: " + path)
			else:
				push_warning("No MeshInstance3D found in scene for: " + path)

			return body

		# Other scenes are returned as‑is (they must define their own collision if needed)
		return inst

	# If it’s a raw Mesh (from .obj / .glb / .fbx), we wrap it with a StaticBody3D + CollisionShape3D
	if res is Mesh:
		var body = StaticBody3D.new()

		var mi = MeshInstance3D.new()
		mi.mesh = res
		body.add_child(mi)

		var shape = res.create_trimesh_shape()
		if shape != null:
			var col = CollisionShape3D.new()
			col.shape = shape
			body.add_child(col)
		else:
			push_warning("Failed to create collision shape for: " + path)

		return body

	push_warning("Not mesh or scene: " + path)
	return null



	# If it’s already a scene, we assume it has its own collision
	if res is PackedScene:
		return res.instantiate()

	# If it’s a raw Mesh (from .obj / .glb / .fbx), we wrap it with a StaticBody3D + CollisionShape3D
	if res is Mesh:
		var body = StaticBody3D.new()

		var mi = MeshInstance3D.new()
		mi.mesh = res
		body.add_child(mi)

		var shape = res.create_trimesh_shape()
		if shape != null:
			var col = CollisionShape3D.new()
			col.shape = shape
			body.add_child(col)
		else:
			push_warning("Failed to create collision shape for: " + path)

		return body

	push_warning("Not mesh or scene: " + path)
	return null



func _spawn_from_list(paths: Array, count: int, inner_radius: float, outer_radius: float, y_offset: float, parent_name: String) -> void:
	if paths.is_empty() or count <= 0:
		return

	var parent = Node3D.new()
	parent.name = parent_name
	add_child(parent)

	for i in range(count):
		var inst = _spawn_mesh_or_scene(paths[i % paths.size()])
		if inst == null:
			continue
		if paths == ROCK_SCENE_PATHS:
			inst.add_to_group("pickup_rock")

		var base_pos = _random_point_in_radius(inner_radius, outer_radius)
		var ground = _get_ground_position(base_pos.x, base_pos.z)
		inst.position = ground + Vector3(0, y_offset, 0)
		inst.rotate_y(rng.randf() * TAU)
		parent.add_child(inst)
		
func _is_bush_instance(node: Node3D) -> bool:
	# our _spawn_mesh_or_scene wraps Mesh into StaticBody3D -> MeshInstance3D child[0]
	if node.get_child_count() == 0:
		return false

	var mesh_inst = node.get_child(0)
	if mesh_inst is MeshInstance3D:
		var m: Mesh = mesh_inst.mesh
		if m != null and m.resource_path != "":
			var path = m.resource_path.to_lower()
			if path.find("bush") != -1:
				return true

	return false


# -----------------------------------------------------------
# SPAWNERS
# -----------------------------------------------------------

func _spawn_forest() -> void:
	tree_positions.clear()

	if FOREST_TREE_PATHS.is_empty():
		return

	var count = int(BASE_TREE_COUNT * forest_density)
	if count <= 0:
		return

	var parent = Node3D.new()
	parent.name = "Forest"
	add_child(parent)

	var inner = island_radius * FOREST_INNER
	var outer = island_radius * FOREST_OUTER

	for i in range(count):
		var path = FOREST_TREE_PATHS[i % FOREST_TREE_PATHS.size()]
		var inst = _spawn_mesh_or_scene(path)
		if inst == null:
			continue

		var base_pos = _random_point_in_radius(inner, outer)
		var ground = _get_ground_position(base_pos.x, base_pos.z)

		# keep a clear area around the crashed plane
		if has_crashed_plane and ground.distance_to(crashed_plane_position) < 40.0:
			continue

		inst.position = ground
		inst.rotate_y(rng.randf() * TAU)
		# Random scale variation (0.8x to 1.4x)
		var s = rng.randf_range(4.0, 7.0)
		inst.scale = Vector3(s, s, s)

		parent.add_child(inst)

		tree_positions.append(inst.position)


func _spawn_beach_trees() -> void:
	if BEACH_TREE_PATHS.is_empty():
		return

	# fewer trees on beach than in forest
	var count = int(BASE_TREE_COUNT * 0.5)
	if count <= 0:
		return

	var parent = Node3D.new()
	parent.name = "BeachTrees"
	add_child(parent)

	var inner = island_radius * BEACH_INNER
	var outer = island_radius * BEACH_OUTER

	for i in range(count):
		var path = BEACH_TREE_PATHS[i % BEACH_TREE_PATHS.size()]
		var inst = _spawn_mesh_or_scene(path)
		if inst == null:
			continue

		var base_pos = _random_point_in_radius(inner, outer)
		var ground = _get_ground_position(base_pos.x, base_pos.z)

		# avoid the crash site too
		if has_crashed_plane and ground.distance_to(crashed_plane_position) < 35.0:
			continue
			
		if _is_underwater(ground):
			continue


		inst.position = ground
		inst.rotate_y(rng.randf() * TAU)
				# Random scale variation (0.8x to 1.4x)
		var s = rng.randf_range(1.0, 2.5)
		inst.scale = Vector3(s, s, s)
		parent.add_child(inst)

		# fruits can also use palms as tree positions
		tree_positions.append(inst.position)



func _spawn_rocks() -> void:
	var count = int(BASE_ROCK_COUNT * rock_density)
	# only forest + mountain, not beach
	var inner = island_radius * 0.1
	var outer = island_radius * FOREST_OUTER
	
	_spawn_from_list(ROCK_SCENE_PATHS, count, inner, outer, 0.0, "Rocks")



func _spawn_grass() -> void:
	if GRASS_SCENE_PATHS.is_empty():
		return

	var parent = Node3D.new()
	parent.name = "Grass"
	add_child(parent)

	var count = int(BASE_GRASS_COUNT * grass_density * 2.0)

	var inner = island_radius * 0.3
	var outer = island_radius * 0.9

	for i in range(count):
		var inst = _spawn_mesh_or_scene(GRASS_SCENE_PATHS[i % GRASS_SCENE_PATHS.size()])
		if inst == null:
			continue

		var base = _random_point_in_radius(inner, outer)
		var ground = _get_ground_position(base.x, base.z)

		if has_crashed_plane and ground.distance_to(crashed_plane_position) < 18.0:
			continue

		inst.position = ground
		inst.rotate_y(rng.randf() * TAU)

		# BIGGER grass, but bushes keep normal size
		if _is_bush_instance(inst):
			inst.scale = Vector3.ONE  # keep bush default
		else:
			var s = rng.randf_range(1.4, 2.1)
			inst.scale = Vector3(s, s, s)

		parent.add_child(inst)



func _spawn_fruits() -> void:
	var count = int(BASE_FRUIT_COUNT * fruit_density)
	if FRUIT_SCENE_PATHS.is_empty() or count <= 0:
		return

	var parent = Node3D.new()
	parent.name = "Fruits"
	add_child(parent)

	# If we have tree positions, spawn fruits near them
	if tree_positions.size() > 0:
		for i in range(count):
			var fruit_path = FRUIT_SCENE_PATHS[i % FRUIT_SCENE_PATHS.size()]
			var inst = _spawn_mesh_or_scene(fruit_path)
			if inst == null:
				continue
			inst.add_to_group("pickup_fruit")

			# pick a random tree
			var tree_pos = tree_positions[rng.randi_range(0, tree_positions.size() - 1)]

			# offset around the tree in a RING, not right at the trunk
			var angle = rng.randf() * TAU
			var r = rng.randf_range(2.0, 4.5)  # min 2m away from trunk
			var x = tree_pos.x + cos(angle) * r
			var z = tree_pos.z + sin(angle) * r

			# snap to ground at that offset
			var ground = _get_ground_position(x, z)

			# avoid crash site
			if has_crashed_plane and ground.distance_to(crashed_plane_position) < 20.0:
				continue

			inst.position = ground + Vector3(0, 0.15, 0)

			# BIGGER fruits
			var s = rng.randf_range(1.5, 2.2)
			inst.scale = Vector3(s, s, s)

			parent.add_child(inst)
	else:
		# fallback: if no trees, just spread fruits in forest ring
		var inner_radius = island_radius * 0.3
		var outer_radius = island_radius * 0.7
		for i in range(count):
			var fruit_path2 = FRUIT_SCENE_PATHS[i % FRUIT_SCENE_PATHS.size()]
			var inst2 = _spawn_mesh_or_scene(fruit_path2)
			if inst2 == null:
				continue
			inst2.add_to_group("pickup_fruit")

			var base_pos = _random_point_in_radius(inner_radius, outer_radius)
			var ground2 = _get_ground_position(base_pos.x, base_pos.z)

			inst2.position = ground2 + Vector3(0, 0.15, 0)

			var s2 = rng.randf_range(1.5, 2.2)
			inst2.scale = Vector3(s2, s2, s2)

			parent.add_child(inst2)




func _spawn_caves() -> void:
	if ROCK_SCENE_PATHS.is_empty():
		return

	var caves_parent = Node3D.new()
	caves_parent.name = "Caves"
	add_child(caves_parent)

	var cave_count = rng.randi_range(min_caves, max_caves)

	for c in range(cave_count):
		var center = _random_point_in_radius(island_radius * 0.3, island_radius * 0.8)
		var center_ground = _get_ground_position(center.x, center.z)

		for i in range(8):
			var inst = _spawn_mesh_or_scene(ROCK_SCENE_PATHS[i % ROCK_SCENE_PATHS.size()])
			if inst == null:
				continue

			var offset = Vector3(
				rng.randf_range(-8.0, 8.0),
				rng.randf_range(-2.0, 2.0),
				rng.randf_range(-8.0, 8.0)
			)

			inst.position = center_ground + offset
			inst.rotate_y(rng.randf() * TAU)
			var s = rng.randf_range(1.2, 2.5)
			inst.scale = Vector3.ONE * s
			caves_parent.add_child(inst)


func _spawn_crashed_plane() -> void:
	var inst = _spawn_mesh_or_scene(CRASHED_PLANE_SCENE_PATH)
	if inst == null:
		return

	# choose biome ring: beach or forest
	var is_beach = rng.randf() < 0.5
	var inner_radius: float
	var outer_radius: float

	if is_beach:
		inner_radius = island_radius * BEACH_INNER
		outer_radius = island_radius * BEACH_OUTER
	else:
		inner_radius = island_radius * FOREST_INNER
		outer_radius = island_radius * FOREST_OUTER

	var base_pos = _random_point_in_radius(inner_radius, outer_radius)
	var ground = _get_ground_position(base_pos.x, base_pos.z)

	crashed_plane_position = ground
	has_crashed_plane = true

	# sink slightly into ground + random crash tilt
	inst.position = ground + Vector3(0, -2.5, 0)
	inst.rotate_y(rng.randf() * TAU)
	inst.rotate_x(rng.randf_range(-0.25, 0.25))
	inst.rotate_z(rng.randf_range(-0.35, 0.35))

	inst.name = "CrashedPlane"
	add_child(inst)

	# --- Fire & smoke as children of the plane ---
	if smoke_scene != null:
		var smoke = smoke_scene.instantiate()
		# tweak offsets to match your model
		smoke.position = Vector3(0, 2.0, 0.0)
		inst.add_child(smoke)

	if fire_scene != null:
		var fire = fire_scene.instantiate()
		fire.position = Vector3(0, 2, 0.0)
		inst.add_child(fire)

func _spawn_sea() -> void:
	var sea = MeshInstance3D.new()

	var plane := PlaneMesh.new()
	plane.size = Vector2(island_radius * 6.0, island_radius * 6.0) # very big ocean
	sea.mesh = plane

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.0, 0.25, 0.45, 1.0)  # deep blue
	mat.roughness = 0.1
	mat.metallic = 0.0
	sea.material_override = mat

	# put the water slightly below most of the island
	sea.position = Vector3(0, -3.0, 0)

	sea.name = "Sea"
	add_child(sea)
