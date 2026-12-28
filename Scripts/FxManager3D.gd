class_name FxManager3D
extends Node3D

## Менеджер 3D-спецэффектов с объектным пулом нод и материалов (0 аллокаций в бою):
## - Повторно использует пул из MAX_ACTIVE_EFFECTS узлов MeshInstance3D и материалов StandardMaterial3D
## - 3D-разлёт каменных осколков с кэшированными материалами
## - Тонкие плазменные ударные кольца (TorusMesh), искры, молнии «На грани» и ленты с кончиков крыльев

const MAX_ACTIVE_EFFECTS: int = 168

enum FxType {
	SPHERE_EXPAND,
	DEBRIS,
	ARC_FADE,
	WAKE_RING,
	WING_TRAIL,
	SMOKE_PUFF,
	SPARK_STREAK
}

var _effects: Array[Dictionary] = []
var _free_nodes: Array[MeshInstance3D] = []

static var _sphere_mesh: SphereMesh
static var _ring_mesh: TorusMesh
static var _arc_cyl_mesh: CylinderMesh
static var _wreck_plate_mesh: ArrayMesh
static var _spark_streak_mesh: BoxMesh
static var _shared_fx_mat: ShaderMaterial
static var _shared_smoke_mat: ShaderMaterial
static var _shard_materials: Array[StandardMaterial3D] = []
static var _wreck_material: StandardMaterial3D


static func clear_static_caches() -> void:
	_sphere_mesh = null
	_ring_mesh = null
	_arc_cyl_mesh = null
	_wreck_plate_mesh = null
	_spark_streak_mesh = null
	_shared_fx_mat = null
	_shared_smoke_mat = null
	_shard_materials.clear()
	_wreck_material = null


static func get_shared_fx_material() -> ShaderMaterial:
	_ensure_meshes()
	return _shared_fx_mat


static func get_shared_smoke_material() -> ShaderMaterial:
	_ensure_meshes()
	return _shared_smoke_mat


static func get_shared_wreck_material() -> StandardMaterial3D:
	_ensure_meshes()
	return _wreck_material


static func get_shared_shard_material() -> StandardMaterial3D:
	_ensure_meshes()
	return _shard_materials[0] if not _shard_materials.is_empty() else null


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

	_wreck_plate_mesh = _build_armor_shard_mesh()

	_spark_streak_mesh = BoxMesh.new()
	_spark_streak_mesh.size = Vector3(0.11, 0.11, 1.35)

	_shared_fx_mat = ShaderMaterial.new()
	_shared_fx_mat.shader = load("res://Shaders/FxUnshaded3D.gdshader") as Shader

	_shared_smoke_mat = ShaderMaterial.new()
	_shared_smoke_mat.shader = load("res://Shaders/FxSmoke3D.gdshader") as Shader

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
		sm.albedo_color = tint.lerp(Color(0.34, 0.31, 0.30), 0.72)
		sm.roughness = 0.78
		sm.metallic = 0.22
		sm.emission_enabled = true
		sm.emission = tint * 0.26
		_shard_materials.append(sm)

	_wreck_material = StandardMaterial3D.new()
	_wreck_material.albedo_color = Color(0.18, 0.20, 0.28)
	_wreck_material.metallic = 0.88
	_wreck_material.roughness = 0.24
	_wreck_material.emission_enabled = true
	_wreck_material.emission = Color(1.0, 0.44, 0.12)
	_wreck_material.emission_energy_multiplier = 0.55


static func _build_armor_shard_mesh() -> ArrayMesh:
	# Гранёный трапециевидный обломок корабельной обшивки со скошенными кромками (вместо плоских кирпичей и камней!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var t0 := Vector3(-0.58, 0.08, -0.44)
	var t1 := Vector3(0.46, 0.08, -0.32)
	var t2 := Vector3(0.64, 0.05, 0.38)
	var t3 := Vector3(-0.28, 0.06, 0.52)
	var b0 := Vector3(-0.66, -0.08, -0.50)
	var b1 := Vector3(0.54, -0.08, -0.38)
	var b2 := Vector3(0.72, -0.06, 0.44)
	var b3 := Vector3(-0.34, -0.07, 0.58)
	ProceduralShipMesh3D._add_quad(st, t0, t1, t2, t3, Vector3.ZERO)
	ProceduralShipMesh3D._add_quad(st, b3, b2, b1, b0, Vector3.ZERO)
	ProceduralShipMesh3D._add_quad(st, t0, b0, b1, t1, Vector3.ZERO)
	ProceduralShipMesh3D._add_quad(st, t1, b1, b2, t2, Vector3.ZERO)
	ProceduralShipMesh3D._add_quad(st, t2, b2, b3, t3, Vector3.ZERO)
	ProceduralShipMesh3D._add_quad(st, t3, b3, b0, t0, Vector3.ZERO)
	return st.commit()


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


func _acquire_fx_node(mesh_res: Mesh, custom_shared_mat: Material = null, softness: float = 0.0, init_col: Color = Color.WHITE) -> MeshInstance3D:
	_trim_excess_effects()
	var node: MeshInstance3D = null
	while not _free_nodes.is_empty():
		var candidate: MeshInstance3D = _free_nodes.pop_back()
		if is_instance_valid(candidate):
			node = candidate
			break

	if node == null:
		node = MeshInstance3D.new()
		add_child(node)

	node.mesh = mesh_res
	node.transform = Transform3D.IDENTITY
	node.visible = true
	if custom_shared_mat != null:
		node.material_override = custom_shared_mat
	else:
		node.material_override = _shared_fx_mat
		node.set_instance_shader_parameter("fx_color", init_col)
		node.set_instance_shader_parameter("fresnel_softness", softness)
	return node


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
		# Вытесняем наиболее возрастной второстепенный эффект (шлейф крыла / искру / старый осколок),
		# а НЕ индекс 0 вслепую (после swap-remove в индексе 0 оказывается только что созданный эффект!)
		var victim_idx: int = 0
		var best_priority: float = -1.0
		var limit_scan: int = mini(_effects.size(), 28)
		for i: int in range(limit_scan):
			var fx: Dictionary = _effects[i]
			var t_id: int = int(fx.get("type", 0))
			var dur: float = maxf(0.05, float(fx.get("duration", 0.3)))
			var ratio: float = float(fx.get("age", 0.0)) / dur
			var weight: float = ratio + (0.65 if (t_id == FxType.WING_TRAIL or t_id == FxType.SPARK_STREAK) else 0.0)
			if weight > best_priority:
				best_priority = weight
				victim_idx = i
		_release_effect_at(victim_idx)


func get_active_count() -> int:
	return _effects.size()


func clear_all() -> void:
	for fx: Dictionary in _effects:
		var node := fx.get("node") as Node3D
		_release_fx_node(node)
	_effects.clear()


func warm_up_pool(prealloc_count: int = 36) -> void:
	_ensure_meshes()
	var created: Array[MeshInstance3D] = []
	for i: int in range(prealloc_count):
		var mi: MeshInstance3D = _acquire_fx_node(_sphere_mesh, null, 1.0, Color(0.28, 0.96, 1.0, 0.01))
		created.append(mi)
	for mi: MeshInstance3D in created:
		_release_fx_node(mi)


func _spawn_smoke_puff(world_pos: Vector3, start_scale: float, end_scale: float, vel: Vector3, duration: float, ember_col: Color, alpha_val: float = 0.78) -> void:
	var puff: MeshInstance3D = _acquire_fx_node(_sphere_mesh, _shared_smoke_mat)
	puff.position = world_pos
	puff.scale = Vector3.ONE * start_scale
	puff.set_instance_shader_parameter("smoke_color", Color(0.15, 0.14, 0.18, alpha_val))
	puff.set_instance_shader_parameter("core_ember_color", Color(ember_col.r, ember_col.g, ember_col.b, 0.92))
	_effects.append({
		"type": FxType.SMOKE_PUFF,
		"node": puff,
		"vel": vel,
		"ember_color": ember_col,
		"age": 0.0,
		"duration": duration,
		"start_scale": start_scale,
		"end_scale": end_scale,
		"alpha": alpha_val
	})


func _spawn_spark_burst(world_pos: Vector3, count: int, spark_col: Color, min_spd: float, max_spd: float, base_len: float = 1.0) -> void:
	for _i: int in range(count):
		var dir := Vector3(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0),
			randf_range(-0.45, 0.95)
		).normalized()
		var spd: float = randf_range(min_spd, max_spd)
		var sp: MeshInstance3D = _acquire_fx_node(_spark_streak_mesh, null, 0.65, Color(spark_col.r, spark_col.g, spark_col.b, 0.95))
		sp.position = world_pos + dir * randf_range(0.15, 0.55)
		if absf(dir.dot(Vector3.UP)) < 0.96:
			sp.look_at(sp.position + dir, Vector3.UP)
		var sc: float = base_len * randf_range(0.75, 1.45)
		sp.scale = Vector3(sc * 0.75, sc * 0.75, sc * 1.35)
		_effects.append({
			"type": FxType.SPARK_STREAK,
			"node": sp,
			"vel": dir * spd,
			"color": spark_col,
			"age": 0.0,
			"duration": randf_range(0.32, 0.58),
			"start_scale": sc
		})


## Чистый энергетический взрыв AoE-плазмы / ракет / ЭМИ (вспышка + ударное кольцо + искры, БЕЗ вылета каменных булыжников из кораблей!)
func spawn_plasma_blast(world_pos: Vector3, base_radius: float, glow_col: Color) -> void:
	_ensure_meshes()
	var r_eff: float = maxf(base_radius, 0.85)

	var flash_inst: MeshInstance3D = _acquire_fx_node(_sphere_mesh, null, 1.0, Color(glow_col.r, glow_col.g, glow_col.b, 0.88))
	flash_inst.position = world_pos
	var start_s: float = r_eff * 1.05
	flash_inst.scale = Vector3.ONE * start_s
	_effects.append({
		"type": FxType.SPHERE_EXPAND,
		"node": flash_inst,
		"color": glow_col.lerp(Color(1.0, 0.96, 0.84), 0.32),
		"age": 0.0,
		"duration": 0.24,
		"start_scale": start_s,
		"end_scale": r_eff * 3.1,
		"alpha": 0.88
	})

	var ring_inst: MeshInstance3D = _acquire_fx_node(_ring_mesh, null, 0.38, Color(glow_col.r, glow_col.g, glow_col.b, 0.78))
	ring_inst.position = world_pos
	ring_inst.rotation_degrees = Vector3(randf_range(65.0, 115.0), randf_range(-28.0, 28.0), 0.0)
	ring_inst.scale = Vector3.ONE * (r_eff * 0.6)
	_effects.append({
		"type": FxType.SPHERE_EXPAND,
		"node": ring_inst,
		"color": glow_col,
		"age": 0.0,
		"duration": 0.30,
		"start_scale": r_eff * 0.6,
		"end_scale": r_eff * 2.85,
		"alpha": 0.78
	})

	_spawn_spark_burst(world_pos, 5, glow_col.lerp(Color(1.0, 0.88, 0.42), 0.45), 16.0, 34.0, clampf(r_eff * 0.58, 0.55, 1.15))


func spawn_meteor_explosion(world_pos: Vector3, base_radius: float, glow_col: Color, is_bomb: bool = false) -> void:
	_ensure_meshes()
	# _sphere_mesh имеет radius=0.45, поэтому масштаб 2.2 * base_radius даёт реальный радиус взрыва ~1.0 * base_radius!
	var r_eff: float = maxf(base_radius, 0.95)
	var heavy_fx_load: bool = _effects.size() >= 68
	var extreme_fx_load: bool = _effects.size() >= 118

	# 1. Яркая объёмная вспышка раскола породы / плазмы
	var flash_inst: MeshInstance3D = _acquire_fx_node(_sphere_mesh, null, 1.0, Color(glow_col.r, glow_col.g, glow_col.b, 0.92))
	flash_inst.position = world_pos
	var start_s: float = r_eff * 1.15
	flash_inst.scale = Vector3.ONE * start_s

	_effects.append({
		"type": FxType.SPHERE_EXPAND,
		"node": flash_inst,
		"color": glow_col.lerp(Color(1.0, 0.94, 0.76), 0.35),
		"age": 0.0,
		"duration": 0.32 if is_bomb else 0.24,
		"start_scale": start_s,
		"end_scale": r_eff * (3.85 if is_bomb else 2.55),
		"alpha": 0.92
	})

	# 2. Ударное 3D-кольцо разлёта
	var ring_inst: MeshInstance3D = _acquire_fx_node(_ring_mesh, null, 0.35, Color(glow_col.r, glow_col.g, glow_col.b, 0.76))
	ring_inst.position = world_pos
	ring_inst.rotation_degrees = Vector3(randf_range(65.0, 115.0), randf_range(-25.0, 25.0), 0.0)
	ring_inst.scale = Vector3.ONE * (r_eff * 0.65)

	_effects.append({
		"type": FxType.SPHERE_EXPAND,
		"node": ring_inst,
		"color": glow_col,
		"age": 0.0,
		"duration": 0.38 if is_bomb else 0.28,
		"start_scale": r_eff * 0.65,
		"end_scale": r_eff * (3.25 if is_bomb else 2.15),
		"alpha": 0.76
	})

	# 3. Облака космической пыли и дыма (адаптивно уменьшаем на высокой скорости при массовых взрывах, исключая overdraw!)
	var smoke_cnt: int = (1 if is_bomb else 0) if extreme_fx_load else ((2 if is_bomb else 1) if heavy_fx_load else (3 if is_bomb else 2))
	for _s: int in range(smoke_cnt):
		var s_off := Vector3(randf_range(-0.6, 0.6), randf_range(-0.6, 0.6), randf_range(-0.3, 0.4)) * r_eff
		var s_vel := s_off.normalized() * randf_range(3.5, 8.0) + Vector3(0.0, 0.0, 10.0)
		_spawn_smoke_puff(
			world_pos + s_off,
			r_eff * 1.15,
			r_eff * (3.15 if is_bomb else 2.35),
			s_vel,
			randf_range(0.62, 0.95),
			glow_col.lerp(Color(1.0, 0.56, 0.16), 0.55),
			0.70 if is_bomb else 0.58
		)

	# 4. Крупные сочные 3D-куски расколовшегося астероида (держат полный размер первую половину полёта!)
	var shared_shard_mat: StandardMaterial3D = _pick_shard_material(glow_col)
	var shard_count: int = (4 if is_bomb else 3) if extreme_fx_load else ((6 if is_bomb else 4) if heavy_fx_load else (10 if is_bomb else 7))
	for i: int in range(shard_count):
		var shard: MeshInstance3D = _acquire_fx_node(SpaceEntity3D.get_shared_rock_mesh(i), shared_shard_mat)
		var dir := Vector3(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0),
			randf_range(-0.45, 0.95)
		).normalized()
		shard.position = world_pos + dir * (r_eff * 0.35)
		var shard_s: float = clampf(r_eff * randf_range(0.32, 0.54), 0.28, 0.98)
		shard.scale = Vector3.ONE * shard_s
		var speed: float = randf_range(12.0, 26.0)

		_effects.append({
			"type": FxType.DEBRIS,
			"node": shard,
			"vel": dir * speed + Vector3(0.0, 0.0, 12.0),
			"rot": Vector3(randf_range(-7.5, 7.5), randf_range(-7.5, 7.5), randf_range(-7.5, 7.5)),
			"age": 0.0,
			"duration": randf_range(0.68, 1.05),
			"base_scale": shard.scale
		})

	# 5. Огненные искры разлёта
	var spark_cnt: int = (3 if is_bomb else 2) if heavy_fx_load else (7 if is_bomb else 4)
	_spawn_spark_burst(world_pos, spark_cnt, glow_col.lerp(Color(1.0, 0.82, 0.32), 0.55), 18.0, 38.0, clampf(r_eff * 0.65, 0.65, 1.35))


## Зрелищный многослойный взрыв вражеского корабля или 3D-Босса (детонация реактора, дым, горящие обломки брони и искры!)
func spawn_ship_explosion(world_pos: Vector3, base_radius: float, theme_col: Color, is_boss: bool = false) -> void:
	_ensure_meshes()
	var r_eff: float = maxf(base_radius, 1.45)

	# 1. Ослепительное белое-оранжевое ядро детонации двигателя/реактора
	var core_inst: MeshInstance3D = _acquire_fx_node(_sphere_mesh, null, 1.0, Color(1.0, 0.88, 0.56, 0.96))
	core_inst.position = world_pos
	core_inst.scale = Vector3.ONE * (r_eff * 1.1)
	_effects.append({
		"type": FxType.SPHERE_EXPAND,
		"node": core_inst,
		"color": Color(1.0, 0.72, 0.24),
		"age": 0.0,
		"duration": 0.38 if is_boss else 0.28,
		"start_scale": r_eff * 1.1,
		"end_scale": r_eff * (4.2 if is_boss else 3.2),
		"alpha": 0.96
	})

	# 2. Вторичный огненно-багровый шар плазмы (эффект подрыва топливных отсеков)
	var fire_off := Vector3(randf_range(-0.4, 0.4), randf_range(-0.3, 0.4), 0.35) * r_eff
	var fire_col: Color = theme_col.lerp(Color(1.0, 0.36, 0.12), 0.65)
	var fire_inst: MeshInstance3D = _acquire_fx_node(_sphere_mesh, null, 0.92, Color(fire_col.r, fire_col.g, fire_col.b, 0.86))
	fire_inst.position = world_pos + fire_off
	fire_inst.scale = Vector3.ONE * (r_eff * 0.95)
	_effects.append({
		"type": FxType.SPHERE_EXPAND,
		"node": fire_inst,
		"color": fire_col,
		"age": 0.0,
		"duration": 0.48 if is_boss else 0.36,
		"start_scale": r_eff * 0.95,
		"end_scale": r_eff * (4.6 if is_boss else 3.5),
		"alpha": 0.86
	})

	# 3. Расходящаяся ударная волна детонации
	var ring_inst: MeshInstance3D = _acquire_fx_node(_ring_mesh, null, 0.35, Color(1.0, 0.64, 0.22, 0.82))
	ring_inst.position = world_pos
	ring_inst.rotation_degrees = Vector3(randf_range(55.0, 125.0), randf_range(-30.0, 30.0), 0.0)
	ring_inst.scale = Vector3.ONE * (r_eff * 0.7)
	_effects.append({
		"type": FxType.SPHERE_EXPAND,
		"node": ring_inst,
		"color": Color(1.0, 0.58, 0.18).lerp(theme_col, 0.35),
		"age": 0.0,
		"duration": 0.44 if is_boss else 0.34,
		"start_scale": r_eff * 0.7,
		"end_scale": r_eff * (3.9 if is_boss else 2.85),
		"alpha": 0.82
	})

	# 4. Клубы тёмного дыма с тлеющим оранжевым ядром (расширяются и остывают в космосе!)
	var heavy_ship_fx: bool = (not is_boss) and _effects.size() >= 76
	var smoke_cnt: int = 5 if is_boss else (2 if heavy_ship_fx else 3)
	for _s: int in range(smoke_cnt):
		var s_dir := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-0.4, 0.7)).normalized()
		var s_pos: Vector3 = world_pos + s_dir * (r_eff * randf_range(0.25, 0.65))
		_spawn_smoke_puff(
			s_pos,
			r_eff * 1.25,
			r_eff * (4.2 if is_boss else 3.2),
			s_dir * randf_range(4.5, 10.5) + Vector3(0.0, 0.0, 11.0),
			randf_range(0.85, 1.32),
			Color(1.0, 0.46, 0.12),
			0.82
		)

	# 5. Разлетающиеся гранёные обгоревшие бронеплиты обшивки корабля (строго металлическая обшивка, 0 камней!)
	var plate_cnt: int = 9 if is_boss else (4 if heavy_ship_fx else 6)
	for _i: int in range(plate_cnt):
		var deb: MeshInstance3D = _acquire_fx_node(_wreck_plate_mesh, _wreck_material)
		var d_dir := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-0.4, 0.95)).normalized()
		deb.position = world_pos + d_dir * (r_eff * 0.35)
		var deb_s: float = clampf(r_eff * randf_range(0.32, 0.58), 0.38, 1.35)
		deb.scale = Vector3(deb_s, deb_s * randf_range(0.75, 1.25), deb_s * randf_range(0.85, 1.45))
		_effects.append({
			"type": FxType.DEBRIS,
			"node": deb,
			"vel": d_dir * randf_range(14.0, 29.0) + Vector3(0.0, 0.0, 13.0),
			"rot": Vector3(randf_range(-9.5, 9.5), randf_range(-9.5, 9.5), randf_range(-9.5, 9.5)),
			"age": 0.0,
			"duration": randf_range(0.78, 1.22),
			"base_scale": deb.scale
		})

	# 6. Веер раскалённых скоростных искр двигателя/боекомплекта
	_spawn_spark_burst(world_pos, 10 if is_boss else (4 if heavy_ship_fx else 7), Color(1.0, 0.76, 0.24), 22.0, 46.0, clampf(r_eff * 0.72, 0.85, 1.65))


func spawn_hit_spark(world_pos: Vector3, col: Color) -> void:
	_ensure_meshes()
	var spark: MeshInstance3D = _acquire_fx_node(_sphere_mesh, null, 1.0, Color(col.r, col.g, col.b, 0.85))
	spark.position = world_pos
	spark.scale = Vector3.ONE * 0.22

	_effects.append({
		"type": FxType.SPHERE_EXPAND,
		"node": spark,
		"color": col,
		"age": 0.0,
		"duration": 0.13,
		"start_scale": 0.22,
		"end_scale": 0.62,
		"alpha": 0.85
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

	var arc: MeshInstance3D = _acquire_fx_node(_arc_cyl_mesh, null, 0.78, Color(col.r, col.g, col.b, 0.92))
	orient_cylinder_between(arc, from_pos, to_pos, 1.15, 0.2)

	_effects.append({
		"type": FxType.ARC_FADE,
		"node": arc,
		"color": col,
		"age": 0.0,
		"duration": 0.20
	})


## 3D-кольцо реактивного плазменного следа позади сопел глайдера
func spawn_engine_wake_ring(world_pos: Vector3, col: Color) -> void:
	_ensure_meshes()
	var wake: MeshInstance3D = _acquire_fx_node(_ring_mesh, null, 0.35, Color(col.r, col.g, col.b, 0.38))
	wake.position = world_pos
	wake.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	wake.scale = Vector3.ONE * 0.42

	_effects.append({
		"type": FxType.WAKE_RING,
		"node": wake,
		"color": col,
		"age": 0.0,
		"duration": 0.32,
		"start_scale": 0.42,
		"end_scale": 0.92,
		"drift_z": 26.0,
		"alpha": 0.38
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
	var ring: MeshInstance3D = _acquire_fx_node(_ring_mesh, null, 0.38, Color(col.r, col.g, col.b, 0.68))
	ring.position = world_pos
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring.scale = Vector3.ONE * start_scale

	_effects.append({
		"type": FxType.WAKE_RING,
		"node": ring,
		"color": col,
		"age": 0.0,
		"duration": maxf(0.08, duration),
		"start_scale": start_scale,
		"end_scale": end_scale,
		"drift_z": drift_z,
		"alpha": 0.68
	})


## Парные вихревые трассеры с кончиков крыльев (Winglets) при манёврах и 360°-Бочке (бесшовная склейка и плавное сужение к хвосту!)
func spawn_wingtip_trail_segment(from_pos: Vector3, to_pos: Vector3, col: Color, drift_z: float = 24.0) -> void:
	_ensure_meshes()
	if from_pos.distance_squared_to(to_pos) < 0.0012:
		return

	var welded_from: Vector3 = to_pos + (from_pos - to_pos) * 1.10
	var seg: MeshInstance3D = _acquire_fx_node(_arc_cyl_mesh, null, 0.82, Color(col.r, col.g, col.b, 0.58))
	orient_cylinder_between(seg, welded_from, to_pos, 0.24, 0.03)

	_effects.append({
		"type": FxType.WING_TRAIL,
		"node": seg,
		"color": col,
		"age": 0.0,
		"duration": 0.28,
		"drift_z": drift_z,
		"skip_first_drift": true,
		"basis_x": seg.transform.basis.x,
		"basis_z": seg.transform.basis.z
	})


func update_effects(delta: float) -> void:
	var i: int = _effects.size() - 1
	while i >= 0:
		var fx: Dictionary = _effects[i]
		var node := fx.get("node") as MeshInstance3D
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
				var c: Color = fx["color"]
				var sp_a: float = float(fx.get("alpha", 0.72))
				node.set_instance_shader_parameter("fx_color", Color(c.r, c.g, c.b, (1.0 - t) * sp_a))
			FxType.DEBRIS:
				var vel: Vector3 = fx["vel"]
				var rot: Vector3 = fx["rot"]
				node.position += vel * delta
				if node.position.z > 10.5:
					_release_effect_at(i)
					i -= 1
					continue
				node.rotation += rot * delta
				# Осколки сохраняют полный сочный размер и индивидуальные пропорции первые 55% полёта, затем плавно тают
				var shrink_t: float = clampf((t - 0.55) / 0.45, 0.0, 1.0)
				var base_sc: Vector3 = fx.get("base_scale", Vector3.ONE * 0.5) as Vector3
				node.scale = base_sc * maxf(0.04, 1.0 - shrink_t * 0.92)
			FxType.SMOKE_PUFF:
				var s_vel: Vector3 = fx["vel"]
				node.position += s_vel * (1.0 - t * 0.45) * delta
				if node.position.z > 8.5:
					_release_effect_at(i)
					i -= 1
					continue
				var s_sc: float = lerpf(float(fx["start_scale"]), float(fx["end_scale"]), 1.0 - pow(1.0 - t, 1.8))
				node.scale = Vector3.ONE * s_sc
				var base_sa: float = float(fx.get("alpha", 0.72))
				# Плавное гашение клуба дыма при приближении к объективу камеры (z -> 8.2), исключая 100% экранный overdraw на гиперскорости!
				var cam_near_fade: float = clampf((8.2 - node.position.z) / 5.5, 0.0, 1.0)
				var smoke_a: float = base_sa * cam_near_fade * sin(minf(t * 2.5, 1.0) * PI * 0.5) * (1.0 - smoothstep(0.32, 1.0, t))
				var e_col: Color = fx["ember_color"]
				var ember_a: float = maxf(0.0, 1.0 - t * 2.35) * cam_near_fade
				node.set_instance_shader_parameter("smoke_color", Color(0.14, 0.13, 0.17, smoke_a))
				node.set_instance_shader_parameter("core_ember_color", Color(e_col.r, e_col.g, e_col.b, ember_a))
			FxType.SPARK_STREAK:
				var sp_vel: Vector3 = fx["vel"]
				node.position += sp_vel * (1.0 - t * 0.35) * delta
				var sp_c: Color = fx["color"]
				var sp_sc: float = float(fx["start_scale"]) * (1.0 - t * 0.70)
				node.scale = Vector3(maxf(0.03, sp_sc * 0.75), maxf(0.03, sp_sc * 0.75), maxf(0.06, sp_sc * 1.45))
				node.set_instance_shader_parameter("fx_color", Color(sp_c.r, sp_c.g, sp_c.b, (1.0 - t) * 0.95))
			FxType.ARC_FADE:
				var ca: Color = fx["color"]
				node.set_instance_shader_parameter("fx_color", Color(ca.r, ca.g, ca.b, (1.0 - t) * 0.92))
			FxType.WAKE_RING:
				node.position.z += float(fx.get("drift_z", 26.0)) * delta
				var sw: float = lerpf(float(fx["start_scale"]), float(fx["end_scale"]), t)
				node.scale = Vector3.ONE * sw
				var cw: Color = fx["color"]
				var base_a: float = float(fx.get("alpha", 0.38))
				node.set_instance_shader_parameter("fx_color", Color(cw.r, cw.g, cw.b, (1.0 - t) * base_a))
			FxType.WING_TRAIL:
				if bool(fx.get("skip_first_drift", false)):
					fx["skip_first_drift"] = false
				else:
					node.position.z += float(fx.get("drift_z", 24.0)) * delta
				var taper: float = maxf(0.06, 1.0 - t * 0.88)
				node.transform.basis.x = Vector3(fx["basis_x"]) * taper
				node.transform.basis.z = Vector3(fx["basis_z"]) * taper
				var cwt: Color = fx["color"]
				node.set_instance_shader_parameter("fx_color", Color(cwt.r, cwt.g, cwt.b, (1.0 - t) * (1.0 - t) * 0.58))

		i -= 1
