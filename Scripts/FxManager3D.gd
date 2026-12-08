class_name FxManager3D
extends Node3D

## Менеджер 3D-спецэффектов с объектным пулом нод и материалов (0 аллокаций в бою):
## - Повторно использует пул из MAX_ACTIVE_EFFECTS узлов MeshInstance3D и материалов StandardMaterial3D
## - 3D-разлёт каменных осколков с кэшированными материалами
## - Тонкие плазменные ударные кольца (TorusMesh), искры, молнии «На грани» и ленты с кончиков крыльев

const MAX_ACTIVE_EFFECTS: int = 84

enum FxType {
	SPHERE_EXPAND,
	DEBRIS,
	ARC_FADE,
	WAKE_RING,
	WING_TRAIL
}

var _effects: Array[Dictionary] = []
var _free_nodes: Array[MeshInstance3D] = []

static var _sphere_mesh: SphereMesh
static var _ring_mesh: TorusMesh
static var _arc_cyl_mesh: CylinderMesh
static var _shard_materials: Array[StandardMaterial3D] = []


static func clear_static_caches() -> void:
	_sphere_mesh = null
	_ring_mesh = null
	_arc_cyl_mesh = null
	_shard_materials.clear()


func _exit_tree() -> void:
	_effects.clear()
	_free_nodes.clear()


static func _ensure_meshes() -> void:
	if _sphere_mesh != null:
		return
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 0.45
	_sphere_mesh.height = 0.90
	_sphere_mesh.radial_segments = 10
	_sphere_mesh.rings = 6

	_ring_mesh = TorusMesh.new()
	_ring_mesh.inner_radius = 0.92
	_ring_mesh.outer_radius = 1.0
	_ring_mesh.rings = 20
	_ring_mesh.ring_segments = 8

	_arc_cyl_mesh = CylinderMesh.new()
	_arc_cyl_mesh.top_radius = 0.08
	_arc_cyl_mesh.bottom_radius = 0.08
	_arc_cyl_mesh.height = 1.0
	_arc_cyl_mesh.radial_segments = 6

	_shard_materials.clear()
	var shard_tints: Array[Color] = [
		Color(0.32, 0.88, 1.0),
		Color(0.22, 1.0, 0.55),
		Color(1.0, 0.72, 0.18),
		Color(1.0, 0.35, 0.48),
		Color(0.84, 0.30, 1.0)
	]
	for tint: Color in shard_tints:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = tint.lerp(Color(0.38, 0.34, 0.32), 0.60)
		sm.emission_enabled = true
		sm.emission = tint * 0.65
		_shard_materials.append(sm)


static func _pick_shard_material(col: Color) -> StandardMaterial3D:
	if _shard_materials.is_empty():
		return null
	if col.r > 0.65 and col.b > 0.75 and col.g < 0.50:
		return _shard_materials[4] # Аметистово-фиолетовый (Фантом / Чёрная дыра)
	if col.g > 0.85 and col.r < 0.45 and col.b < 0.70:
		return _shard_materials[1] # Зелёная плазма
	if col.r > 0.85 and col.g > 0.55:
		return _shard_materials[2] # Золотая плазма
	if col.r > 0.85 and col.g < 0.50:
		return _shard_materials[3] # Багровый взрыв
	return _shard_materials[0] # Квантовый циан


func _acquire_fx_node(mesh_res: Mesh, custom_shared_mat: StandardMaterial3D = null) -> Dictionary:
	_trim_excess_effects()
	var node: MeshInstance3D = null
	while not _free_nodes.is_empty():
		var candidate: MeshInstance3D = _free_nodes.pop_back()
		if is_instance_valid(candidate):
			node = candidate
			break

	var pooled_mat: StandardMaterial3D = null
	if node == null:
		node = MeshInstance3D.new()
		pooled_mat = StandardMaterial3D.new()
		pooled_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pooled_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pooled_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		node.set_meta("pooled_mat", pooled_mat)
		add_child(node)
	else:
		pooled_mat = node.get_meta("pooled_mat") as StandardMaterial3D

	node.mesh = mesh_res
	node.transform = Transform3D.IDENTITY
	node.visible = true
	if custom_shared_mat != null:
		node.material_override = custom_shared_mat
	else:
		node.material_override = pooled_mat
	return {"node": node, "mat": pooled_mat}


func _release_fx_node(node: Node3D) -> void:
	var mi := node as MeshInstance3D
	if mi != null and is_instance_valid(mi):
		mi.visible = false
		_free_nodes.append(mi)


func _release_effect_at(idx: int) -> void:
	var fx: Dictionary = _effects[idx]
	var node := fx.get("node") as Node3D
	_release_fx_node(node)
	var last_idx: int = _effects.size() - 1
	if idx != last_idx:
		_effects[idx] = _effects[last_idx]
	_effects.resize(last_idx)


func _trim_excess_effects() -> void:
	while _effects.size() >= MAX_ACTIVE_EFFECTS:
		_release_effect_at(0)


func clear_all() -> void:
	for fx: Dictionary in _effects:
		var node := fx.get("node") as Node3D
		_release_fx_node(node)
	_effects.clear()


func warm_up_pool(prealloc_count: int = 36) -> void:
	_ensure_meshes()
	var created: Array[MeshInstance3D] = []
	for i: int in range(prealloc_count):
		var pair: Dictionary = _acquire_fx_node(_sphere_mesh)
		created.append(pair["node"] as MeshInstance3D)
	for mi: MeshInstance3D in created:
		_release_fx_node(mi)


func spawn_meteor_explosion(world_pos: Vector3, base_radius: float, glow_col: Color, is_bomb: bool = false) -> void:
	_ensure_meshes()

	# 1. Компактная яркая вспышка в центре взрыва
	var flash_pair: Dictionary = _acquire_fx_node(_sphere_mesh)
	var flash_inst := flash_pair["node"] as MeshInstance3D
	var flash_mat := flash_pair["mat"] as StandardMaterial3D
	flash_mat.albedo_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.72)
	flash_inst.position = world_pos
	var start_s: float = base_radius * 0.35
	flash_inst.scale = Vector3.ONE * start_s

	_effects.append({
		"type": FxType.SPHERE_EXPAND,
		"node": flash_inst,
		"mat": flash_mat,
		"color": glow_col,
		"age": 0.0,
		"duration": 0.22 if is_bomb else 0.16,
		"start_scale": start_s,
		"end_scale": base_radius * (1.15 if is_bomb else 0.75)
	})

	# 2. Тонкое ударное 3D-кольцо
	var ring_pair: Dictionary = _acquire_fx_node(_ring_mesh)
	var ring_inst := ring_pair["node"] as MeshInstance3D
	var ring_mat := ring_pair["mat"] as StandardMaterial3D
	ring_mat.albedo_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.65)
	ring_inst.position = world_pos
	ring_inst.rotation_degrees = Vector3(randf_range(65.0, 115.0), randf_range(-25.0, 25.0), 0.0)
	ring_inst.scale = Vector3.ONE * (base_radius * 0.4)

	_effects.append({
		"type": FxType.SPHERE_EXPAND,
		"node": ring_inst,
		"mat": ring_mat,
		"color": glow_col,
		"age": 0.0,
		"duration": 0.32 if is_bomb else 0.22,
		"start_scale": base_radius * 0.4,
		"end_scale": base_radius * (2.1 if is_bomb else 1.35)
	})

	# 3. Разлетающиеся в 3D каменные осколки метеорита (используют общий кэшированный материал!)
	var shared_shard_mat: StandardMaterial3D = _pick_shard_material(glow_col)
	var shard_count: int = 8 if is_bomb else 5
	for i: int in range(shard_count):
		var shard_pair: Dictionary = _acquire_fx_node(SpaceEntity3D.get_shared_rock_mesh(i), shared_shard_mat)
		var shard := shard_pair["node"] as MeshInstance3D
		shard.position = world_pos
		var shard_s: float = clampf(base_radius * randf_range(0.18, 0.34), 0.16, 0.68)
		shard.scale = Vector3.ONE * shard_s

		var dir := Vector3(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0),
			randf_range(-0.6, 0.9)
		).normalized()
		var speed: float = randf_range(14.0, 30.0)

		_effects.append({
			"type": FxType.DEBRIS,
			"node": shard,
			"vel": dir * speed,
			"rot": Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0)),
			"age": 0.0,
			"duration": randf_range(0.42, 0.68),
			"start_scale": shard_s
		})


func spawn_hit_spark(world_pos: Vector3, col: Color) -> void:
	_ensure_meshes()
	var pair: Dictionary = _acquire_fx_node(_sphere_mesh)
	var spark := pair["node"] as MeshInstance3D
	var mat := pair["mat"] as StandardMaterial3D
	mat.albedo_color = col
	spark.position = world_pos
	spark.scale = Vector3.ONE * 0.22

	_effects.append({
		"type": FxType.SPHERE_EXPAND,
		"node": spark,
		"mat": mat,
		"color": col,
		"age": 0.0,
		"duration": 0.12,
		"start_scale": 0.20,
		"end_scale": 0.55
	})


## Единый геометрический хелпер ориентации 3D-цилиндра (ось Y -> вдоль отрезка from_pos..to_pos)
static func orient_cylinder_between(
	node: Node3D,
	from_pos: Vector3,
	to_pos: Vector3,
	radius_scale: float = 1.0,
	min_dist: float = 0.05
) -> bool:
	var diff: Vector3 = to_pos - from_pos
	var dist: float = diff.length()
	if dist < min_dist:
		return false
	node.global_position = from_pos + diff * 0.5
	var dir: Vector3 = diff / dist
	var up_ref: Vector3 = Vector3.RIGHT if absf(dir.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var x_axis: Vector3 = up_ref.cross(dir).normalized() * radius_scale
	var z_axis: Vector3 = dir.cross(x_axis).normalized() * radius_scale
	node.global_transform.basis = Basis(x_axis, dir * dist, z_axis)
	return true


## 3D-дуга молнии между глайдером и объектом при манёвре «На грани» или цепном 3D-лазере
func spawn_graze_arc(from_pos: Vector3, to_pos: Vector3, col: Color = Color(0.28, 0.96, 1.0)) -> void:
	_ensure_meshes()
	if from_pos.distance_squared_to(to_pos) < 0.04:
		return

	var pair: Dictionary = _acquire_fx_node(_arc_cyl_mesh)
	var arc := pair["node"] as MeshInstance3D
	var mat := pair["mat"] as StandardMaterial3D
	mat.albedo_color = col
	orient_cylinder_between(arc, from_pos, to_pos, 1.0, 0.2)

	_effects.append({
		"type": FxType.ARC_FADE,
		"node": arc,
		"mat": mat,
		"color": col,
		"age": 0.0,
		"duration": 0.20
	})


## 3D-кольцо реактивного плазменного следа позади сопел глайдера
func spawn_engine_wake_ring(world_pos: Vector3, col: Color) -> void:
	_ensure_meshes()
	var pair: Dictionary = _acquire_fx_node(_ring_mesh)
	var wake := pair["node"] as MeshInstance3D
	var mat := pair["mat"] as StandardMaterial3D
	mat.albedo_color = Color(col.r, col.g, col.b, 0.45)
	wake.position = world_pos
	wake.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	wake.scale = Vector3.ONE * 0.42

	_effects.append({
		"type": FxType.WAKE_RING,
		"node": wake,
		"mat": mat,
		"color": col,
		"age": 0.0,
		"duration": 0.34,
		"start_scale": 0.42,
		"end_scale": 0.95,
		"drift_z": 26.0,
		"alpha": 0.45
	})


## Расширяющееся 3D ударное / вихревое кольцо (выход Босса из гиперпространства, старт 360°-Бочки, рывок со старта)
func spawn_warp_shockwave(
	world_pos: Vector3,
	col: Color,
	start_scale: float = 0.8,
	end_scale: float = 5.5,
	duration: float = 0.48,
	drift_z: float = 0.0
) -> void:
	_ensure_meshes()
	var pair: Dictionary = _acquire_fx_node(_ring_mesh)
	var ring := pair["node"] as MeshInstance3D
	var mat := pair["mat"] as StandardMaterial3D
	mat.albedo_color = Color(col.r, col.g, col.b, 0.72)
	ring.position = world_pos
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring.scale = Vector3.ONE * start_scale

	_effects.append({
		"type": FxType.WAKE_RING,
		"node": ring,
		"mat": mat,
		"color": col,
		"age": 0.0,
		"duration": maxf(0.08, duration),
		"start_scale": start_scale,
		"end_scale": end_scale,
		"drift_z": drift_z,
		"alpha": 0.72
	})


## Парные вихревые трассеры с кончиков крыльев (Winglets) при манёврах и 360°-Бочке
func spawn_wingtip_trail_segment(from_pos: Vector3, to_pos: Vector3, col: Color) -> void:
	_ensure_meshes()
	if from_pos.distance_squared_to(to_pos) < 0.0025:
		return

	var pair: Dictionary = _acquire_fx_node(_arc_cyl_mesh)
	var seg := pair["node"] as MeshInstance3D
	var mat := pair["mat"] as StandardMaterial3D
	mat.albedo_color = Color(col.r, col.g, col.b, 0.55)
	orient_cylinder_between(seg, from_pos, to_pos, 0.26, 0.05)

	_effects.append({
		"type": FxType.WING_TRAIL,
		"node": seg,
		"mat": mat,
		"color": col,
		"age": 0.0,
		"duration": 0.30
	})


func update_effects(delta: float) -> void:
	var i: int = _effects.size() - 1
	while i >= 0:
		var fx: Dictionary = _effects[i]
		var node := fx.get("node") as Node3D
		if not is_instance_valid(node):
			_release_effect_at(i)
			i -= 1
			continue

		var age: float = float(fx["age"]) + delta
		var dur: float = float(fx["duration"])
		if age >= dur:
			_release_effect_at(i)
			i -= 1
			continue

		fx["age"] = age
		var t: float = clampf(age / dur, 0.0, 1.0)
		var fx_type: int = int(fx["type"])

		match fx_type:
			FxType.SPHERE_EXPAND:
				var s: float = lerpf(float(fx["start_scale"]), float(fx["end_scale"]), 1.0 - pow(1.0 - t, 2.0))
				node.scale = Vector3.ONE * s
				var mat := fx.get("mat") as StandardMaterial3D
				if mat != null:
					var c: Color = fx["color"]
					mat.albedo_color = Color(c.r, c.g, c.b, (1.0 - t) * 0.65)
			FxType.DEBRIS:
				var vel: Vector3 = fx["vel"]
				var rot: Vector3 = fx["rot"]
				node.position += vel * delta
				node.rotation += rot * delta
				var s_deb: float = float(fx["start_scale"]) * (1.0 - t * 0.85)
				node.scale = Vector3.ONE * maxf(0.02, s_deb)
			FxType.ARC_FADE:
				var mat_a := fx.get("mat") as StandardMaterial3D
				if mat_a != null:
					var ca: Color = fx["color"]
					mat_a.albedo_color = Color(ca.r, ca.g, ca.b, (1.0 - t) * 0.92)
			FxType.WAKE_RING:
				node.position.z += float(fx.get("drift_z", 26.0)) * delta
				var sw: float = lerpf(float(fx["start_scale"]), float(fx["end_scale"]), t)
				node.scale = Vector3.ONE * sw
				var mat_w := fx.get("mat") as StandardMaterial3D
				if mat_w != null:
					var cw: Color = fx["color"]
					var base_a: float = float(fx.get("alpha", 0.45))
					mat_w.albedo_color = Color(cw.r, cw.g, cw.b, (1.0 - t) * base_a)
			FxType.WING_TRAIL:
				node.position.z += 24.0 * delta
				var mat_wt := fx.get("mat") as StandardMaterial3D
				if mat_wt != null:
					var cwt: Color = fx["color"]
					mat_wt.albedo_color = Color(cwt.r, cwt.g, cwt.b, (1.0 - t) * 0.55)

		i -= 1
