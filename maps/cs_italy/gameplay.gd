extends Node3D
## Italy's imported model supplies the real walls and walkable surfaces.

const MODEL := preload("res://maps/cs_italy/assets/counter_strike_italy.glb")
const MODEL_SCALE := 0.01 # Sketchfab scene coordinates are centimeters.
const MAP_SCALE := 4.0 # Large playable streets; collision, spawns and pickups use the same factor.
const MAP_CENTER_Z := 1.5

var _spawns: Array[Transform3D] = []


func _ready() -> void:
	var model := MODEL.instantiate() as Node3D
	model.name = "Italy"
	model.scale = Vector3.ONE * MODEL_SCALE * MAP_SCALE
	add_child(model)

	var world := StaticBody3D.new()
	world.name = "World"
	world.collision_layer = Sim.LAYER_WORLD
	world.collision_mask = 0
	add_child(world)
	var faces := PackedVector3Array()
	for mesh_instance in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mesh_instance as MeshInstance3D).mesh
		if mesh == null:
			continue
		var mesh_to_world := world.global_transform.affine_inverse() * (mesh_instance as MeshInstance3D).global_transform
		for surface in range(mesh.get_surface_count()):
			if mesh.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				for i in range(0, vertices.size() - 2, 3):
					faces.append(mesh_to_world * vertices[i])
					faces.append(mesh_to_world * vertices[i + 1])
					faces.append(mesh_to_world * vertices[i + 2])
			else:
				for i in range(0, indices.size() - 2, 3):
					faces.append(mesh_to_world * vertices[indices[i]])
					faces.append(mesh_to_world * vertices[indices[i + 1]])
					faces.append(mesh_to_world * vertices[indices[i + 2]])
	if not faces.is_empty():
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		shape.backface_collision = true
		var collision := CollisionShape3D.new()
		collision.shape = shape
		world.add_child(collision)

	# Keep players inside the narrow town streets if they reach an open edge.
	_add_boundary(world, Vector3(-2.5, 0.0, MAP_CENTER_Z) * MAP_SCALE, Vector3(29.0, 14.0, 53.0) * MAP_SCALE)
	_build_spawns()


func _add_boundary(world: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(size.x, 0.5, size.z)
	var floor_collision := CollisionShape3D.new()
	floor_collision.shape = floor_shape
	# The catch floor sits well below the entire village; never use it as street ground.
	floor_collision.position = Vector3(center.x, -8.5 * MAP_SCALE, center.z)
	world.add_child(floor_collision)
	for wall in [
		[Vector3(center.x - size.x * 0.5, center.y, center.z), Vector3(0.5, size.y, size.z)],
		[Vector3(center.x + size.x * 0.5, center.y, center.z), Vector3(0.5, size.y, size.z)],
		[Vector3(center.x, center.y, center.z - size.z * 0.5), Vector3(size.x, size.y, 0.5)],
		[Vector3(center.x, center.y, center.z + size.z * 0.5), Vector3(size.x, size.y, 0.5)],
	]:
		var shape := BoxShape3D.new()
		shape.size = wall[1]
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = wall[0]
		world.add_child(collision)


func _build_spawns() -> void:
	# These eight points sit on the broad street surface at z=-18 (y=-1.20 m).
	# The GLB has separate upper/lower streets, so each start has its measured height.
	for p in [
		Vector3(-8.0, -1.10, -18.0), Vector3(-6.0, -1.10, -18.0),
		Vector3(-4.0, -1.10, -18.0), Vector3(-2.0, -1.10, -18.0),
		Vector3(0.0, -1.10, -18.0), Vector3(2.0, -1.10, -18.0),
		Vector3(4.0, -1.10, -18.0), Vector3(6.0, -1.10, -18.0),
	]:
		var scaled: Vector3 = p * MAP_SCALE
		var yaw := atan2(-2.5 * MAP_SCALE - scaled.x, MAP_CENTER_Z * MAP_SCALE - scaled.z)
		_spawns.append(Transform3D(Basis(Vector3.UP, yaw), scaled))


func spawn_points() -> Array[Transform3D]:
	return _spawns


func pickup_spots() -> Array:
	return [
		{"weapon": &"rail_sniper", "position": Vector3(-8.0, -1.1, -10.0) * MAP_SCALE, "respawn_ticks": 7200},
		{"weapon": &"arc_launcher", "position": Vector3(-8.0, 0.55, -5.0) * MAP_SCALE, "respawn_ticks": 5400},
		{"weapon": &"grenade", "position": Vector3(0.0, -0.32, -5.0) * MAP_SCALE, "respawn_ticks": 1200},
		{"weapon": &"grenade", "position": Vector3(2.0, 0.85, 10.0) * MAP_SCALE, "respawn_ticks": 1200},
	]


func flag_bases() -> Array:
	return [Vector3(-4.0, -1.10, -18.0) * MAP_SCALE, Vector3(-8.0, -0.83, 22.0) * MAP_SCALE]
