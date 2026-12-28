class_name SpaceEnvironment3D
extends Node3D

## 3D-окружение космоса: WorldEnvironment с процедурным шейдером туманностей и далёких звёзд,
## 3D-поток мелькающих мимо глайдера звёзд (MultiMeshInstance3D с растяжением в варп-линии)
## и огромный цилиндрический 3D Гипер-туннель (HyperTunnel3D.gdshader) для пролёта сквозь Чёрную дыру.

const STAR_COUNT: int = 420
const BASE_STAR_COUNT: int = 340
const STAR_MIN_Z: float = -185.0
const STAR_MAX_Z: float = 16.0
const STAR_SPREAD_X: float = 34.0
const STAR_SPREAD_Y: float = 34.0

var _world_env: WorldEnvironment
var _sky_mat: ShaderMaterial
var _sun_light: DirectionalLight3D
var _rim_light: DirectionalLight3D

var _star_multimesh_inst: MultiMeshInstance3D
var _star_multimesh: MultiMesh
var _star_shader_mat: ShaderMaterial
var _star_scroll_z: float = 0.0

var _hyper_tunnel_mesh_inst: MeshInstance3D
var _hyper_tunnel_mat: ShaderMaterial
var _tunnel_rings_root: Node3D
var _tunnel_ring_nodes: Array[MeshInstance3D] = []
var _tunnel_ring_mats: Array[StandardMaterial3D] = []
var _tunnel_ring_base_colors: Array[Color] = []

var _tunnel_singularity_root: Node3D
var _tunnel_singularity_mesh_inst: MeshInstance3D
var _tunnel_singularity_mat: ShaderMaterial
var _tunnel_accretion_disk_inst: MeshInstance3D
var _tunnel_accretion_mat: ShaderMaterial
var _tunnel_void_sphere_inst: MeshInstance3D

var _planets_root: Node3D
var _giant_planet: Node3D
var _giant_planet_mat: ShaderMaterial
var _giant_ring_mat: ShaderMaterial
var _giant_ring_inst: MeshInstance3D
var _giant_moon_pivots: Array[Node3D] = []
var _giant_preset_idx: int = -1
var _moon_planet: Node3D
var _moon_planet_mat: ShaderMaterial
var _moon_ring_mat: ShaderMaterial
var _moon_ring_inst: MeshInstance3D
var _moon_moon_pivots: Array[Node3D] = []
var _moon_preset_idx: int = -1
var _natural_moon_mat: ShaderMaterial

# 8 уникальных декоративных 3D-планет (газовые гиганты с кольцами, лавовый мир, океаническая Земля с Луной,
# ледяная Европа, Марс с 2 спутниками, Серебристая планета) — никогда не появляются рядом друг с другом!
const PLANET_PRESETS: Array[Dictionary] = [
	{
		"type": 0, # Золотой Сатурн с кольцами и далёким Титаном
		"col_a": Color(0.84, 0.70, 0.44),
		"col_b": Color(0.50, 0.31, 0.16),
		"accent": Color(0.98, 0.90, 0.72),
		"atmo": Color(1.0, 0.80, 0.42),
		"ring_in": Color(0.96, 0.84, 0.58, 0.48),
		"ring_out": Color(0.68, 0.48, 0.28, 0.26),
		"has_rings": true,
		"moons": 1,
		"emissive": 0.0,
		"scale": 1.04
	},
	{
		"type": 2, # Океаническая экзопланета с континентами, облаками и медленно вращающейся Луной
		"col_a": Color(0.06, 0.34, 0.72),
		"col_b": Color(0.18, 0.56, 0.30),
		"accent": Color(0.92, 0.96, 1.0),
		"atmo": Color(0.26, 0.82, 1.0),
		"ring_in": Color(0.36, 0.86, 1.0, 0.24),
		"ring_out": Color(0.22, 0.58, 0.92, 0.14),
		"has_rings": false,
		"moons": 1,
		"emissive": 0.0,
		"scale": 0.96
	},
	{
		"type": 1, # Вулканический лавовый мир со спутником на орбите
		"col_a": Color(0.14, 0.11, 0.13),
		"col_b": Color(0.28, 0.15, 0.12),
		"accent": Color(1.0, 0.38, 0.08),
		"atmo": Color(1.0, 0.42, 0.14),
		"ring_in": Color(1.0, 0.48, 0.16, 0.36),
		"ring_out": Color(0.65, 0.18, 0.10, 0.20),
		"has_rings": false,
		"moons": 1,
		"emissive": 1.35,
		"scale": 0.94
	},
	{
		"type": 3, # Ледяной мир Европа с бирюзовыми разломами и хрустальными кольцами
		"col_a": Color(0.74, 0.90, 0.98),
		"col_b": Color(0.10, 0.44, 0.68),
		"accent": Color(0.94, 0.99, 1.0),
		"atmo": Color(0.42, 0.92, 1.0),
		"ring_in": Color(0.58, 0.95, 1.0, 0.44),
		"ring_out": Color(0.28, 0.62, 0.96, 0.24),
		"has_rings": true,
		"moons": 0,
		"emissive": 0.0,
		"scale": 0.96
	},
	{
		"type": 4, # Пустынный Марс с двумя орбитальными спутниками (Фобос и Деймос)
		"col_a": Color(0.78, 0.38, 0.20),
		"col_b": Color(0.42, 0.18, 0.11),
		"accent": Color(0.94, 0.66, 0.42),
		"atmo": Color(1.0, 0.56, 0.28),
		"ring_in": Color(0.92, 0.56, 0.32, 0.34),
		"ring_out": Color(0.56, 0.26, 0.16, 0.18),
		"has_rings": false,
		"moons": 2,
		"emissive": 0.0,
		"scale": 0.92
	},
	{
		"type": 0, # Изумрудный газовый колосс с бирюзовыми кольцами и луной
		"col_a": Color(0.10, 0.56, 0.52),
		"col_b": Color(0.06, 0.28, 0.44),
		"accent": Color(0.48, 0.98, 0.84),
		"atmo": Color(0.24, 1.0, 0.78),
		"ring_in": Color(0.32, 0.98, 0.80, 0.44),
		"ring_out": Color(0.14, 0.54, 0.78, 0.24),
		"has_rings": true,
		"moons": 1,
		"emissive": 0.0,
		"scale": 1.06
	},
	{
		"type": 0, # Лазурный ледяной гигант (Нептун) с сапфировыми штормами и кольцами
		"col_a": Color(0.12, 0.38, 0.84),
		"col_b": Color(0.06, 0.18, 0.48),
		"accent": Color(0.58, 0.88, 1.0),
		"atmo": Color(0.34, 0.76, 1.0),
		"ring_in": Color(0.46, 0.82, 1.0, 0.40),
		"ring_out": Color(0.28, 0.42, 0.92, 0.22),
		"has_rings": true,
		"moons": 0,
		"emissive": 0.0,
		"scale": 1.02
	},
	{
		"type": 4, # Серебристая кратерная планета с двумя малыми лунами
		"col_a": Color(0.64, 0.68, 0.74),
		"col_b": Color(0.30, 0.34, 0.42),
		"accent": Color(0.86, 0.90, 0.96),
		"atmo": Color(0.54, 0.74, 0.98),
		"ring_in": Color(0.72, 0.82, 0.94, 0.30),
		"ring_out": Color(0.44, 0.54, 0.72, 0.16),
		"has_rings": false,
		"moons": 2,
		"emissive": 0.0,
		"scale": 0.90
	}
]

var _current_brightness: float = 0.85
var _tunnel_blend: float = 0.0
var _singularity_blend: float = 0.0
var _hyper_blend: float = 0.0
var _last_sky_warp: float = -1.0
var _last_sky_tunnel: float = -1.0
var _last_tunnel_int: float = -1.0
var _sector_index: int = 0
var _warmup_active: bool = false

# Цветовые темы секторов глубокого космоса
const SECTOR_PALETTES: Array[Dictionary] = [
	{
		"name": "СЕКТОР I: КВАНТОВАЯ БЕЗДНА",
		"neb_a": Color(0.03, 0.24, 0.52),
		"neb_b": Color(0.34, 0.05, 0.48),
		"core": Color(0.18, 0.82, 1.0)
	},
	{
		"name": "СЕКТОР II: ИЗУМРУДНЫЙ ПОЯС",
		"neb_a": Color(0.02, 0.42, 0.34),
		"neb_b": Color(0.08, 0.22, 0.56),
		"core": Color(0.22, 1.0, 0.72)
	},
	{
		"name": "СЕКТОР III: БАГРОВЫЙ КВАЗАР",
		"neb_a": Color(0.48, 0.06, 0.24),
		"neb_b": Color(0.24, 0.04, 0.48),
		"core": Color(1.0, 0.35, 0.58)
	},
	{
		"name": "СЕКТОР IV: ЗОЛОТАЯ СВЕРХНОВАЯ",
		"neb_a": Color(0.46, 0.26, 0.04),
		"neb_b": Color(0.44, 0.08, 0.36),
		"core": Color(1.0, 0.78, 0.24)
	}
]


func _ready() -> void:
	_setup_world_environment()
	_setup_lighting()
	_setup_3d_starfield()
	_setup_distant_planets()
	_setup_hyper_tunnel()
	set_sector_palette(0)


func _exit_tree() -> void:
	_tunnel_ring_nodes.clear()
	_tunnel_ring_mats.clear()
	_tunnel_ring_base_colors.clear()
	_giant_moon_pivots.clear()
	_moon_moon_pivots.clear()


func _setup_world_environment() -> void:
	_world_env = WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	# PROCESS_MODE_REALTIME выполняет быстрый однопроходный расчёт динамического неба (SpaceSky использует TIME),
	# при этом во Vulkan RendererRD для Realtime Sky штатно используется кубмапа RADIANCE_SIZE_256 без предупреждений движка
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	_sky_mat = ShaderMaterial.new()
	var sky_shader := load("res://Shaders/SpaceSky.gdshader") as Shader
	_sky_mat.shader = sky_shader
	sky.sky_material = _sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.16, 0.24, 0.40)
	env.ambient_light_energy = 1.05

	# Кинематографичный тонмаппер AgX (Godot 4.8): сохраняет насыщенный оттенок неона и ядер взрывов без белёсого выгорания ACES
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05

	env.glow_enabled = true
	env.glow_intensity = 0.50
	env.glow_strength = 0.90
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.12
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE

	# Глубинная космическая дымка на дальнем горизонте (118..176 м, без влияния на небо и планеты):
	# бесшовно проявляет налетающие астероиды и врагов из глубины без резкого pop-in!
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 118.0
	env.fog_depth_end = 176.0
	env.fog_depth_curve = 1.35
	env.fog_density = 0.92
	env.fog_sky_affect = 0.0
	env.fog_light_color = Color(0.05, 0.09, 0.19)
	env.fog_light_energy = 0.85

	_world_env.environment = env
	add_child(_world_env)


func _setup_lighting() -> void:
	_sun_light = DirectionalLight3D.new()
	_sun_light.rotation_degrees = Vector3(-38.0, -28.0, 0.0)
	_sun_light.light_color = Color(0.92, 0.96, 1.0)
	_sun_light.light_energy = 1.45
	_sun_light.shadow_enabled = false
	add_child(_sun_light)

	_rim_light = DirectionalLight3D.new()
	_rim_light.rotation_degrees = Vector3(24.0, 145.0, 0.0)
	_rim_light.light_color = Color(0.28, 0.78, 1.0)
	_rim_light.light_energy = 0.75
	_rim_light.shadow_enabled = false
	add_child(_rim_light)


func _setup_3d_starfield() -> void:
	_star_multimesh_inst = MultiMeshInstance3D.new()
	_star_multimesh = MultiMesh.new()
	_star_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_star_multimesh.use_colors = true

	var star_mesh: ArrayMesh = _build_soft_star_mesh()
	_star_multimesh.mesh = star_mesh
	_star_multimesh.instance_count = STAR_COUNT
	_star_multimesh_inst.multimesh = _star_multimesh
	_star_multimesh_inst.custom_aabb = AABB(Vector3(-56.0, -56.0, -210.0), Vector3(112.0, 112.0, 245.0))
	add_child(_star_multimesh_inst)

	# Матрицы всех 420 частиц (340 дальних звёзд + 80 микро-пылинок скорости среднего плана) задаются 1 раз при старте;
	# бесконечная прокрутка и варп-растяжение идут на GPU в StarStreak3D.gdshader (1 draw call, 0 CPU на кадр)!
	for i: int in range(STAR_COUNT):
		var is_mid_dust: bool = (i >= BASE_STAR_COUNT)
		var z_val: float = randf_range(STAR_MIN_Z, STAR_MAX_Z)
		var pos: Vector3 = _random_mid_dust_position(z_val) if is_mid_dust else _random_star_position(z_val)
		var s: float = randf_range(0.28, 0.54) if is_mid_dust else randf_range(0.65, 1.75)
		var alpha_min: float = 0.32 if is_mid_dust else 0.50
		var alpha_max: float = 0.56 if is_mid_dust else 0.92
		var tint_choice: float = randf()
		var c: Color
		if tint_choice < 0.55:
			c = Color(0.72, 0.93, 1.0, randf_range(alpha_min, alpha_max))
		elif tint_choice < 0.82:
			c = Color(1.0, 0.90, 0.72, randf_range(alpha_min, alpha_max))
		else:
			c = Color(0.86, 0.65, 1.0, randf_range(alpha_min, alpha_max))
		_star_multimesh.set_instance_color(i, c)
		_star_multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * s), pos))


func _build_soft_star_mesh() -> ArrayMesh:
	# 3 взаимно перпендикулярных квада с мягким радиальным затуханием (StarStreak3D.gdshader):
	# - фронтальный диск XY (всегда круглое мягкое ядро без растяжения по Z),
	# - два продольных луча XZ и YZ (плавно вытягиваются в кометный хвост на гиперскорости)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var r_disc: float = 0.24
	_add_star_quad(
		st,
		Vector3(-r_disc, -r_disc, 0.0),
		Vector3(r_disc, -r_disc, 0.0),
		Vector3(r_disc, r_disc, 0.0),
		Vector3(-r_disc, r_disc, 0.0)
	)

	var r_beam: float = 0.16
	var half_len: float = 0.55
	_add_star_quad(
		st,
		Vector3(-r_beam, 0.0, -half_len),
		Vector3(r_beam, 0.0, -half_len),
		Vector3(r_beam, 0.0, half_len),
		Vector3(-r_beam, 0.0, half_len)
	)
	_add_star_quad(
		st,
		Vector3(0.0, -r_beam, -half_len),
		Vector3(0.0, r_beam, -half_len),
		Vector3(0.0, r_beam, half_len),
		Vector3(0.0, -r_beam, half_len)
	)

	var mesh: ArrayMesh = st.commit()
	_star_shader_mat = ShaderMaterial.new()
	_star_shader_mat.shader = load("res://Shaders/StarStreak3D.gdshader") as Shader
	mesh.surface_set_material(0, _star_shader_mat)
	return mesh


func _add_star_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(p1)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(p2)

	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(p2)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(p3)


func _random_star_position(z_val: float) -> Vector3:
	var x: float = randf_range(-STAR_SPREAD_X, STAR_SPREAD_X)
	var y: float = randf_range(-STAR_SPREAD_Y, STAR_SPREAD_Y)
	# Оставляем центральный коридор чуть менее забитым близкими звёздами, чтобы не слепить прицел
	if absf(x) < 3.2 and absf(y) < 3.2:
		x += signf(x if x != 0.0 else 1.0) * 4.0
	return Vector3(x, y, z_val)


func _random_mid_dust_position(z_val: float) -> Vector3:
	# Тонкий слой космической микро-пыли вокруг коридора полёта (r = 3.6..13.5 м) даёт бархатное ощущение скорости вперёд
	var ang: float = randf_range(0.0, TAU)
	var rad: float = randf_range(3.6, 13.5)
	return Vector3(cos(ang) * rad, sin(ang) * rad * 0.82, z_val)


func _setup_hyper_tunnel() -> void:
	_hyper_tunnel_mesh_inst = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 15.5
	cyl.bottom_radius = 15.5
	cyl.height = 210.0
	cyl.radial_segments = 48
	cyl.rings = 32
	cyl.cap_top = false
	cyl.cap_bottom = false

	_hyper_tunnel_mat = ShaderMaterial.new()
	var tunnel_shader := load("res://Shaders/HyperTunnel3D.gdshader") as Shader
	_hyper_tunnel_mat.shader = tunnel_shader
	_hyper_tunnel_mat.render_priority = -2
	_hyper_tunnel_mat.set_shader_parameter("tunnel_intensity", 0.0)
	_hyper_tunnel_mat.set_shader_parameter("tunnel_half_length", 105.0)
	cyl.material = _hyper_tunnel_mat

	_hyper_tunnel_mesh_inst.mesh = cyl
	# Поворачиваем цилиндр вдоль оси Z (полёт сквозь туннель)
	_hyper_tunnel_mesh_inst.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_hyper_tunnel_mesh_inst.position = Vector3(0.0, 0.0, -82.0)
	_hyper_tunnel_mesh_inst.visible = false
	add_child(_hyper_tunnel_mesh_inst)

	# Глубинная сингулярность в конце 3D Гипер-туннеля: бездонная темнота внутри + гравитационное искривление пространства
	_tunnel_singularity_root = Node3D.new()
	_tunnel_singularity_root.position = Vector3(0.0, 0.0, -172.0)
	_tunnel_singularity_root.visible = false
	add_child(_tunnel_singularity_root)

	_tunnel_singularity_mesh_inst = MeshInstance3D.new()
	var sing_quad := QuadMesh.new()
	sing_quad.size = Vector2(76.0, 76.0)
	_tunnel_singularity_mat = ShaderMaterial.new()
	_tunnel_singularity_mat.shader = load("res://Shaders/TunnelSingularity3D.gdshader") as Shader
	_tunnel_singularity_mat.render_priority = -4
	_tunnel_singularity_mat.set_shader_parameter("intensity", 0.0)
	_tunnel_singularity_mat.set_shader_parameter("quad_half_size", 38.0)
	_tunnel_singularity_mesh_inst.mesh = sing_quad
	_tunnel_singularity_mesh_inst.material_override = _tunnel_singularity_mat
	_tunnel_singularity_root.add_child(_tunnel_singularity_mesh_inst)

	# Внутренняя абсолютно чёрная 3D-сфера горизонта событий (спрятана внутри мягкой темноты шейдера,
	# но физически перекрывает заднюю дугу наклонённого аккреционного диска, как у настоящей Чёрной дыры!)
	_tunnel_void_sphere_inst = MeshInstance3D.new()
	var void_sp := SphereMesh.new()
	void_sp.radius = 9.0
	void_sp.height = 18.0
	void_sp.radial_segments = 24
	void_sp.rings = 12
	var void_mat := StandardMaterial3D.new()
	void_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	void_mat.disable_fog = true
	void_mat.albedo_color = Color(0.0, 0.0, 0.0, 1.0)
	_tunnel_void_sphere_inst.mesh = void_sp
	_tunnel_void_sphere_inst.material_override = void_mat
	_tunnel_void_sphere_inst.visible = false
	_tunnel_singularity_root.add_child(_tunnel_void_sphere_inst)

	# Деликатный наклонённый 3D-аккреционный диск вокруг далёкой сингулярности (перекликается с входной Чёрной дырой)
	_tunnel_accretion_disk_inst = MeshInstance3D.new()
	var acc_quad := QuadMesh.new()
	acc_quad.size = Vector2(76.0, 76.0)
	_tunnel_accretion_mat = ShaderMaterial.new()
	_tunnel_accretion_mat.shader = load("res://Shaders/BlackHoleDisk3D.gdshader") as Shader
	_tunnel_accretion_mat.render_priority = -3
	_tunnel_accretion_mat.set_shader_parameter("spin_speed", 2.0)
	_tunnel_accretion_mat.set_shader_parameter("opacity", 0.0)
	_tunnel_accretion_disk_inst.mesh = acc_quad
	_tunnel_accretion_disk_inst.material_override = _tunnel_accretion_mat
	_tunnel_accretion_disk_inst.rotation_degrees = Vector3(76.0, 11.0, -8.0)
	_tunnel_singularity_root.add_child(_tunnel_accretion_disk_inst)

	# 5 деликатных полупрозрачных 3D-арок Гипер-туннеля (мягкий ориентир глубины без мелькания и нагрузки на глаза)
	_tunnel_rings_root = Node3D.new()
	_tunnel_rings_root.visible = false
	add_child(_tunnel_rings_root)

	var arch_mesh: ArrayMesh = _build_tunnel_arch_mesh()

	for i: int in range(5):
		var ring_inst := MeshInstance3D.new()
		ring_inst.mesh = arch_mesh
		var r_mat := StandardMaterial3D.new()
		r_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		r_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		r_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		r_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		r_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		r_mat.disable_fog = true
		r_mat.render_priority = -1
		var hue: float = fmod(0.52 + float(i) * 0.08, 1.0)
		var base_col := Color.from_hsv(hue, 0.58, 0.88, 0.16)
		r_mat.albedo_color = base_col
		ring_inst.material_override = r_mat
		ring_inst.rotation = Vector3(0.0, 0.0, float(i) * 0.35)
		ring_inst.position = Vector3(0.0, 0.0, -24.0 - float(i) * 34.0)
		_tunnel_rings_root.add_child(ring_inst)
		_tunnel_ring_nodes.append(ring_inst)
		_tunnel_ring_mats.append(r_mat)
		_tunnel_ring_base_colors.append(base_col)


func _build_tunnel_arch_mesh() -> ArrayMesh:
	# Тонкая изящная 32-сегментная арка в плоскости XY с 6 компактными внутренними засечками (1 draw call на арку)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 32
	var r_in: float = 13.72
	var r_mid: float = 13.88
	var r_out: float = 14.04
	var hz: float = 0.15

	for i: int in range(segs):
		var a0: float = float(i) * TAU / float(segs)
		var a1: float = float(i + 1) * TAU / float(segs)
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))

		var p0_in := Vector3(d0.x * r_in, d0.y * r_in, 0.0)
		var p1_in := Vector3(d1.x * r_in, d1.y * r_in, 0.0)
		var p0_front := Vector3(d0.x * r_mid, d0.y * r_mid, hz)
		var p1_front := Vector3(d1.x * r_mid, d1.y * r_mid, hz)
		var p0_back := Vector3(d0.x * r_mid, d0.y * r_mid, -hz)
		var p1_back := Vector3(d1.x * r_mid, d1.y * r_mid, -hz)
		var p0_out := Vector3(d0.x * r_out, d0.y * r_out, 0.0)
		var p1_out := Vector3(d1.x * r_out, d1.y * r_out, 0.0)

		st.add_vertex(p0_in); st.add_vertex(p1_in); st.add_vertex(p1_front)
		st.add_vertex(p0_in); st.add_vertex(p1_front); st.add_vertex(p0_front)
		st.add_vertex(p0_front); st.add_vertex(p1_front); st.add_vertex(p1_out)
		st.add_vertex(p0_front); st.add_vertex(p1_out); st.add_vertex(p0_out)
		st.add_vertex(p0_in); st.add_vertex(p1_back); st.add_vertex(p1_in)
		st.add_vertex(p0_in); st.add_vertex(p0_back); st.add_vertex(p1_back)

	# 6 компактных направляющих засечек по внутреннему контуру арки
	for k: int in range(6):
		var ak: float = float(k) * TAU / 6.0
		var dir := Vector2(cos(ak), sin(ak))
		var tang := Vector2(-dir.y, dir.x)
		var base_l := Vector3(dir.x * 13.76 - tang.x * 0.24, dir.y * 13.76 - tang.y * 0.24, 0.0)
		var base_r := Vector3(dir.x * 13.76 + tang.x * 0.24, dir.y * 13.76 + tang.y * 0.24, 0.0)
		var base_f := Vector3(dir.x * 13.72, dir.y * 13.72, 0.26)
		var base_b := Vector3(dir.x * 13.72, dir.y * 13.72, -0.26)
		var tip := Vector3(dir.x * 13.06, dir.y * 13.06, 0.0)

		st.add_vertex(base_l); st.add_vertex(base_f); st.add_vertex(tip)
		st.add_vertex(base_f); st.add_vertex(base_r); st.add_vertex(tip)
		st.add_vertex(base_r); st.add_vertex(base_b); st.add_vertex(tip)
		st.add_vertex(base_b); st.add_vertex(base_l); st.add_vertex(tip)

	return st.commit()


func _setup_distant_planets() -> void:
	_planets_root = Node3D.new()
	add_child(_planets_root)

	var planet_shader := load("res://Shaders/Planet3D.gdshader") as Shader

	# 1. Далёкий Газовый Гигант с кольцами на левом-верхнем горизонте
	_giant_planet = Node3D.new()
	_giant_planet.position = Vector3(-34.0, 14.5, -135.0)
	_planets_root.add_child(_giant_planet)

	var giant_sphere := SphereMesh.new()
	giant_sphere.radius = 9.5
	giant_sphere.height = 19.0
	giant_sphere.radial_segments = 28
	giant_sphere.rings = 16

	_giant_planet_mat = ShaderMaterial.new()
	_giant_planet_mat.shader = planet_shader
	var giant_mesh_inst := MeshInstance3D.new()
	giant_mesh_inst.mesh = giant_sphere
	giant_mesh_inst.material_override = _giant_planet_mat
	_giant_planet.add_child(giant_mesh_inst)

	# Общий материал и меш естественных лун-спутников (кратерная каменистая луна, всего ~192 треуг.)
	var nat_moon_mesh := SphereMesh.new()
	nat_moon_mesh.radius = 1.0
	nat_moon_mesh.height = 2.0
	nat_moon_mesh.radial_segments = 14
	nat_moon_mesh.rings = 8

	_natural_moon_mat = ShaderMaterial.new()
	_natural_moon_mat.shader = planet_shader
	_natural_moon_mat.set_shader_parameter("planet_type", 4)
	_natural_moon_mat.set_shader_parameter("band_color_a", Color(0.72, 0.74, 0.78))
	_natural_moon_mat.set_shader_parameter("band_color_b", Color(0.34, 0.36, 0.42))
	_natural_moon_mat.set_shader_parameter("accent_color", Color(0.90, 0.92, 0.96))
	_natural_moon_mat.set_shader_parameter("atmo_color", Color(0.52, 0.68, 0.92))
	_natural_moon_mat.set_shader_parameter("emissive_strength", 0.0)
	_natural_moon_mat.set_shader_parameter("seed_offset", 27.4)

	# Наклонённая система колец вокруг Планеты A (2 треугольника + концентрические пояса и тень!)
	var p_ring_mesh := QuadMesh.new()
	p_ring_mesh.size = Vector2(36.0, 36.0)
	p_ring_mesh.orientation = PlaneMesh.FACE_Y
	var ring_shader := load("res://Shaders/PlanetRing3D.gdshader") as Shader

	_giant_ring_mat = ShaderMaterial.new()
	_giant_ring_mat.shader = ring_shader

	_giant_ring_inst = MeshInstance3D.new()
	_giant_ring_inst.mesh = p_ring_mesh
	_giant_ring_inst.material_override = _giant_ring_mat
	_giant_ring_inst.rotation_degrees = Vector3(68.0, 24.0, -18.0)
	_giant_planet.add_child(_giant_ring_inst)

	_giant_moon_pivots = _attach_orbiting_moons(_giant_planet, nat_moon_mesh, 9.5)

	# 2. Вторая далёкая экзопланета (всегда разнесена на >=120м по Z и на противоположном фланге!)
	_moon_planet = Node3D.new()
	_moon_planet.position = Vector3(36.0, -9.5, -240.0)
	_planets_root.add_child(_moon_planet)

	var moon_sphere := SphereMesh.new()
	moon_sphere.radius = 8.0
	moon_sphere.height = 16.0
	moon_sphere.radial_segments = 24
	moon_sphere.rings = 14

	_moon_planet_mat = ShaderMaterial.new()
	_moon_planet_mat.shader = planet_shader
	var moon_mesh_inst := MeshInstance3D.new()
	moon_mesh_inst.mesh = moon_sphere
	moon_mesh_inst.material_override = _moon_planet_mat
	_moon_planet.add_child(moon_mesh_inst)

	var p_ring_mesh_b := QuadMesh.new()
	p_ring_mesh_b.size = Vector2(30.4, 30.4)
	p_ring_mesh_b.orientation = PlaneMesh.FACE_Y
	_moon_ring_mat = ShaderMaterial.new()
	_moon_ring_mat.shader = ring_shader
	_moon_ring_inst = MeshInstance3D.new()
	_moon_ring_inst.mesh = p_ring_mesh_b
	_moon_ring_inst.material_override = _moon_ring_mat
	_moon_ring_inst.rotation_degrees = Vector3(66.0, -22.0, 16.0)
	_moon_planet.add_child(_moon_ring_inst)

	_moon_moon_pivots = _attach_orbiting_moons(_moon_planet, nat_moon_mesh, 8.0)


func _attach_orbiting_moons(host_planet: Node3D, moon_mesh: SphereMesh, host_radius: float) -> Array[Node3D]:
	var pivots: Array[Node3D] = []
	var orbit_specs: Array[Dictionary] = [
		{"dist": host_radius * 1.92, "rad": host_radius * 0.24, "tilt": Vector3(14.0, 0.0, -16.0), "start_y": 0.45},
		{"dist": host_radius * 2.55, "rad": host_radius * 0.15, "tilt": Vector3(-18.0, 0.0, 22.0), "start_y": 3.55}
	]
	for spec: Dictionary in orbit_specs:
		var tilt_node := Node3D.new()
		tilt_node.rotation_degrees = Vector3(spec["tilt"])
		host_planet.add_child(tilt_node)

		var pivot := Node3D.new()
		pivot.rotation.y = float(spec["start_y"])
		tilt_node.add_child(pivot)

		var m_inst := MeshInstance3D.new()
		m_inst.mesh = moon_mesh
		m_inst.material_override = _natural_moon_mat
		m_inst.scale = Vector3.ONE * float(spec["rad"])
		m_inst.position = Vector3(float(spec["dist"]), 0.0, 0.0)
		pivot.add_child(m_inst)
		pivots.append(pivot)
	return pivots


func set_brightness(val: float) -> void:
	_current_brightness = clampf(val, 0.30, 1.40)
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("brightness", _current_brightness)


func set_high_quality_mode(enabled: bool) -> void:
	if _world_env != null and _world_env.environment != null:
		_world_env.environment.glow_enabled = enabled
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.msaa_3d = Viewport.MSAA_2X if enabled else Viewport.MSAA_DISABLED


func set_sector_palette(sector_idx: int) -> void:
	_sector_index = posmod(sector_idx, SECTOR_PALETTES.size())
	SpaceEntity3D.current_sector_index = _sector_index
	var pal: Dictionary = SECTOR_PALETTES[_sector_index]
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("nebula_color_a", pal["neb_a"])
		_sky_mat.set_shader_parameter("nebula_color_b", pal["neb_b"])
		_sky_mat.set_shader_parameter("core_color", pal["core"])
	if _rim_light != null:
		_rim_light.light_color = pal["core"]
	if _world_env != null and _world_env.environment != null:
		var fog_col: Color = Color(pal["neb_a"]).lerp(Color(pal["neb_b"]), 0.45).darkened(0.62)
		_world_env.environment.fog_light_color = fog_col
	# Подбираем две контрастные, непохожие друг на друга планеты под каждый сектор (с последующей ротацией на каждом пролёте!)
	var g_idx: int = posmod(_sector_index * 2, PLANET_PRESETS.size())
	var m_idx: int = posmod(_sector_index * 2 + 1, PLANET_PRESETS.size())
	_apply_planet_preset(true, g_idx)
	_apply_planet_preset(false, m_idx)
	# Строго разводим две планеты по глубине (~175м по Z) и противоположным флангам: в кадре всегда царит одна планета!
	if _giant_planet != null and _moon_planet != null:
		var flip_x: float = -1.0 if (_sector_index % 2 == 0) else 1.0
		_giant_planet.position = Vector3(flip_x * 36.0, 13.5 if _sector_index < 2 else -11.0, -115.0)
		_moon_planet.position = Vector3(-flip_x * 42.0, -9.5 if _sector_index < 2 else 12.5, -290.0)
		if _giant_ring_inst != null:
			_giant_ring_inst.rotation_degrees = Vector3(68.0, 24.0 * flip_x, -18.0 * flip_x)
		if _moon_ring_inst != null:
			_moon_ring_inst.rotation_degrees = Vector3(66.0, -22.0 * flip_x, 16.0 * flip_x)
	if _hyper_tunnel_mat != null:
		_hyper_tunnel_mat.set_shader_parameter("wall_style", _sector_index)
		_hyper_tunnel_mat.set_shader_parameter("primary_color", Color(pal["core"]).darkened(0.22))
		_hyper_tunnel_mat.set_shader_parameter("secondary_color", Color(pal["neb_b"]).lightened(0.18))
	for r_i: int in range(_tunnel_ring_base_colors.size()):
		var arch_c: Color = Color(pal["core"]).lightened(0.10) if (r_i % 2 == 0) else Color(pal["neb_b"]).lightened(0.38)
		_tunnel_ring_base_colors[r_i] = Color(arch_c.r, arch_c.g, arch_c.b, 0.17)
		if r_i < _tunnel_ring_mats.size() and _tunnel_ring_mats[r_i] != null:
			_tunnel_ring_mats[r_i].albedo_color = _tunnel_ring_base_colors[r_i]
	if _tunnel_singularity_mat != null:
		_tunnel_singularity_mat.set_shader_parameter("rim_color_a", Color(pal["core"]))
		_tunnel_singularity_mat.set_shader_parameter("rim_color_b", Color(pal["neb_b"]).lightened(0.32))
	if _tunnel_accretion_mat != null:
		_tunnel_accretion_mat.set_shader_parameter("inner_color", Color(pal["core"]))
		_tunnel_accretion_mat.set_shader_parameter("outer_color", Color(pal["neb_b"]).lightened(0.38))


func _pick_next_planet_preset(exclude_a: int, exclude_b: int) -> int:
	var total: int = PLANET_PRESETS.size()
	var cand: int = randi() % total
	for _try: int in range(total):
		if cand != exclude_a and cand != exclude_b:
			return cand
		cand = (cand + 1) % total
	return cand


func _apply_planet_preset(is_giant: bool, preset_idx: int) -> void:
	var idx: int = posmod(preset_idx, PLANET_PRESETS.size())
	var pr: Dictionary = PLANET_PRESETS[idx]
	var mat: ShaderMaterial = _giant_planet_mat if is_giant else _moon_planet_mat
	var node: Node3D = _giant_planet if is_giant else _moon_planet
	if mat != null:
		mat.set_shader_parameter("planet_type", int(pr["type"]))
		mat.set_shader_parameter("band_color_a", Color(pr["col_a"]))
		mat.set_shader_parameter("band_color_b", Color(pr["col_b"]))
		mat.set_shader_parameter("accent_color", Color(pr["accent"]))
		mat.set_shader_parameter("atmo_color", Color(pr["atmo"]))
		mat.set_shader_parameter("emissive_strength", float(pr["emissive"]))
		mat.set_shader_parameter("seed_offset", float(idx) * 3.7 + (0.0 if is_giant else 11.3))
	if node != null:
		var sc: float = float(pr["scale"]) * randf_range(0.92, 1.12)
		node.scale = Vector3.ONE * sc
	var moon_count: int = int(pr.get("moons", 0))
	var ring_inst: MeshInstance3D = _giant_ring_inst if is_giant else _moon_ring_inst
	var ring_mat: ShaderMaterial = _giant_ring_mat if is_giant else _moon_ring_mat
	var pivots: Array[Node3D] = _giant_moon_pivots if is_giant else _moon_moon_pivots
	if is_giant:
		_giant_preset_idx = idx
	else:
		_moon_preset_idx = idx
	if ring_inst != null:
		ring_inst.visible = bool(pr["has_rings"])
	if ring_mat != null:
		ring_mat.set_shader_parameter("ring_color_inner", Color(pr["ring_in"]))
		ring_mat.set_shader_parameter("ring_color_outer", Color(pr["ring_out"]))
	for m_i: int in range(pivots.size()):
		if pivots[m_i] != null:
			pivots[m_i].visible = (m_i < moon_count)
			pivots[m_i].rotation.y = randf_range(0.0, TAU)


func set_tunnel_warmup(active: bool) -> void:
	_warmup_active = active
	if active:
		if _hyper_tunnel_mesh_inst != null and _hyper_tunnel_mat != null:
			_hyper_tunnel_mesh_inst.visible = true
			_hyper_tunnel_mat.set_shader_parameter("tunnel_intensity", 0.02)
		if _tunnel_singularity_root != null and _tunnel_singularity_mat != null:
			_tunnel_singularity_root.visible = true
			_tunnel_singularity_mat.set_shader_parameter("intensity", 0.02)
			if _tunnel_accretion_mat != null:
				_tunnel_accretion_mat.set_shader_parameter("opacity", 0.02)
	else:
		if _hyper_tunnel_mesh_inst != null and _tunnel_blend <= 0.01:
			_hyper_tunnel_mesh_inst.visible = false
		if _tunnel_singularity_root != null and _singularity_blend <= 0.01:
			_tunnel_singularity_root.visible = false


func get_current_sector_name() -> String:
	var pal: Dictionary = SECTOR_PALETTES[posmod(_sector_index, SECTOR_PALETTES.size())]
	return String(pal["name"])


func update_environment(delta: float, forward_speed: float, is_hyper: bool, is_tunnel: bool) -> void:
	# Цилиндрический 3D Гипер-туннель включается строго внутри Чёрной дыры (в открытой Гиперскорости космос и планеты остаются кристально чистыми!)
	var target_tunnel: float = 1.0 if is_tunnel else 0.0
	_tunnel_blend = move_toward(_tunnel_blend, target_tunnel, delta * 2.2)

	var target_singularity: float = 1.0 if is_tunnel else 0.0
	_singularity_blend = move_toward(_singularity_blend, target_singularity, delta * 2.0)

	var target_hyper: float = 1.0 if (is_hyper or is_tunnel) else 0.0
	_hyper_blend = move_toward(_hyper_blend, target_hyper, delta * 2.5)

	if _sky_mat != null:
		if absf(_hyper_blend - _last_sky_warp) > 0.0005:
			_last_sky_warp = _hyper_blend
			_sky_mat.set_shader_parameter("warp_factor", _hyper_blend)
		if absf(_singularity_blend - _last_sky_tunnel) > 0.0005:
			_last_sky_tunnel = _singularity_blend
			_sky_mat.set_shader_parameter("tunnel_factor", _singularity_blend)
	if _world_env != null and _world_env.environment != null:
		var want_fog: bool = (not is_tunnel and _singularity_blend <= 0.02)
		if _world_env.environment.fog_enabled != want_fog:
			_world_env.environment.fog_enabled = want_fog

	if _hyper_tunnel_mesh_inst != null and _hyper_tunnel_mat != null and not _warmup_active:
		var show_tun: bool = _tunnel_blend > 0.01
		_hyper_tunnel_mesh_inst.visible = show_tun
		if show_tun or absf(_tunnel_blend - _last_tunnel_int) > 0.0005:
			_last_tunnel_int = _tunnel_blend
			_hyper_tunnel_mat.set_shader_parameter("tunnel_intensity", _tunnel_blend)
			_hyper_tunnel_mat.set_shader_parameter("rainbow_mode", 0.55 if is_tunnel else 0.25)
			_hyper_tunnel_mat.set_shader_parameter("scroll_speed", 1.95 if is_tunnel else 1.55)

	if _tunnel_singularity_root != null and _tunnel_singularity_mat != null and not _warmup_active:
		var show_sing: bool = _singularity_blend > 0.01
		_tunnel_singularity_root.visible = show_sing
		if show_sing:
			_tunnel_singularity_mat.set_shader_parameter("intensity", _singularity_blend)
			if _tunnel_void_sphere_inst != null:
				var sp_scale: float = smoothstep(0.22, 0.96, _singularity_blend)
				_tunnel_void_sphere_inst.visible = sp_scale > 0.02
				_tunnel_void_sphere_inst.scale = Vector3.ONE * maxf(0.05, sp_scale)
			if _tunnel_accretion_mat != null:
				_tunnel_accretion_mat.set_shader_parameter("opacity", _singularity_blend * 0.24)
			if _tunnel_accretion_disk_inst != null:
				_tunnel_accretion_disk_inst.rotation.z += delta * 0.24

	if _tunnel_rings_root != null:
		_tunnel_rings_root.visible = is_tunnel or _tunnel_blend > 0.25
		if _tunnel_rings_root.visible:
			var ring_speed: float = forward_speed * 0.78
			for i: int in range(_tunnel_ring_nodes.size()):
				var rn: MeshInstance3D = _tunnel_ring_nodes[i]
				rn.position.z += ring_speed * delta
				if rn.position.z > 12.0:
					rn.position.z -= 170.0
				# Согласуем радиус и прозрачность 3D-арок с гравитационной воронкой туннеля и плавно гасим их заранее перед камерой
				var depth_t: float = clampf((23.0 - rn.position.z) / 210.0, 0.0, 1.0)
				var funnel: float = smoothstep(0.38, 1.0, depth_t)
				var r_scale: float = lerpf(1.0, 0.56, funnel * funnel)
				rn.scale = Vector3(r_scale, r_scale, 1.0)
				rn.rotation.z += delta * (0.16 if i % 2 == 0 else -0.13)
				var far_fade: float = clampf((rn.position.z + 168.0) / 52.0, 0.0, 1.0)
				var near_fade: float = clampf((-4.0 - rn.position.z) / 26.0, 0.0, 1.0)
				var base_c: Color = _tunnel_ring_base_colors[i]
				_tunnel_ring_mats[i].albedo_color = Color(base_c.r, base_c.g, base_c.b, base_c.a * far_fade * near_fade * _tunnel_blend)

	# Медленный величественный параллакс далёких 3D-планет на горизонте (одинаковая скорость + дистанция >=120м по Z,
	# чтобы планеты всегда сменяли друг друга по одной, а их естественные луны плавно вращались по орбитам!)
	if _planets_root != null:
		_planets_root.visible = not is_tunnel
		if not is_tunnel:
			var planet_dz: float = forward_speed * 0.165 * delta
			if _giant_planet != null:
				_giant_planet.position.z += planet_dz
				_giant_planet.rotation.y += delta * 0.055
				if _giant_ring_inst != null and _giant_ring_inst.visible:
					_giant_ring_inst.rotate_object_local(Vector3.UP, delta * 0.09)
				for m_i: int in range(_giant_moon_pivots.size()):
					var mp_node: Node3D = _giant_moon_pivots[m_i]
					if mp_node != null and mp_node.visible:
						mp_node.rotation.y += delta * (0.28 if m_i == 0 else -0.44)
				if _giant_planet.position.z > 28.0:
					var next_g: int = _pick_next_planet_preset(_giant_preset_idx, _moon_preset_idx)
					_apply_planet_preset(true, next_g)
					var opp_g: float = -signf(_moon_planet.position.x) if (_moon_planet != null and absf(_moon_planet.position.x) > 1.0) else -1.0
					var safe_z_g: float = minf(-235.0, (_moon_planet.position.z if _moon_planet != null else -80.0) - randf_range(165.0, 195.0))
					_giant_planet.position = Vector3(opp_g * randf_range(35.0, 44.0), randf_range(-13.5, 16.5), safe_z_g)
					if _giant_ring_inst != null:
						_giant_ring_inst.rotation_degrees = Vector3(randf_range(60.0, 76.0), opp_g * randf_range(16.0, 32.0), -opp_g * randf_range(12.0, 26.0))
			if _moon_planet != null:
				_moon_planet.position.z += planet_dz
				_moon_planet.rotation.y -= delta * 0.065
				if _moon_ring_inst != null and _moon_ring_inst.visible:
					_moon_ring_inst.rotate_object_local(Vector3.UP, -delta * 0.08)
				for m_i: int in range(_moon_moon_pivots.size()):
					var mp_node2: Node3D = _moon_moon_pivots[m_i]
					if mp_node2 != null and mp_node2.visible:
						mp_node2.rotation.y += delta * (0.32 if m_i == 0 else -0.48)
				if _moon_planet.position.z > 28.0:
					var next_m: int = _pick_next_planet_preset(_moon_preset_idx, _giant_preset_idx)
					_apply_planet_preset(false, next_m)
					var opp_side: float = -signf(_giant_planet.position.x) if (_giant_planet != null and absf(_giant_planet.position.x) > 1.0) else 1.0
					var safe_z_m: float = minf(-235.0, (_giant_planet.position.z if _giant_planet != null else -80.0) - randf_range(165.0, 195.0))
					_moon_planet.position = Vector3(opp_side * randf_range(35.0, 44.0), randf_range(-13.5, 16.5), safe_z_m)
					if _moon_ring_inst != null:
						_moon_ring_inst.rotation_degrees = Vector3(randf_range(60.0, 76.0), opp_side * randf_range(16.0, 32.0), -opp_side * randf_range(12.0, 26.0))

	# 100% GPU-прокрутка всех 420 3D-звёзд через 2 uniform-параметра без CPU-цикла и без перезаливки MultiMesh!
	var star_speed: float = forward_speed * (1.65 if is_tunnel else (1.55 if is_hyper else 1.15))
	var streak_len: float = lerpf(1.2, 3.6 if is_tunnel else 5.2, _hyper_blend) + clampf((forward_speed - 38.0) * 0.04, 0.0, 1.8)
	_star_scroll_z = fmod(_star_scroll_z + star_speed * delta, 201.0 * 64.0)
	if _star_shader_mat != null:
		_star_shader_mat.set_shader_parameter("scroll_z", _star_scroll_z)
		_star_shader_mat.set_shader_parameter("streak_len", streak_len)
