class_name Glider3DController
extends Node3D

## 3D-контроллер космического глайдера (вид от 3-го лица сверху и сзади).
## Собирает детализированную процедурную 3D-модель перехватчика с неоновыми вставками,
## реактивными плазменными факелами (PlasmaJet3D.gdshader), куполом 3D Грави-Щита,
## крыльевыми 3D-дронами и голографическим 3D-прицелом по курсу.
## Реализует полное 3D-маневрирование по X и Y с динамическим креном (Roll), тангажем (Pitch) и рысканием (Yaw).

const BOUNDS_X: float = 7.2
const BOUNDS_Y_MIN: float = -4.2
const BOUNDS_Y_MAX: float = 3.6

const MAX_ROLL_DEG: float = 42.0
const MAX_PITCH_DEG: float = 24.0
const MAX_YAW_DEG: float = 15.0

var target_pos: Vector2 = Vector2.ZERO
var current_vel: Vector2 = Vector2.ZERO

var _hull_root: Node3D
var _shield_dome: MeshInstance3D
var _shield_shader_mat: ShaderMaterial
var _engine_light: OmniLight3D
var _muzzle_light: OmniLight3D
var _muzzle_flash_energy: float = 0.0
var _jet_left: MeshInstance3D
var _jet_right: MeshInstance3D
var _jet_mat: ShaderMaterial

var _wing_strip_left: MeshInstance3D
var _wing_strip_right: MeshInstance3D
var _wing_strip_mat: StandardMaterial3D
var _high_detail_inst: MeshInstance3D
var _mat_hull: ShaderMaterial
var _mat_dark_armor: ShaderMaterial
var _mat_cockpit: StandardMaterial3D
var _mat_burner: StandardMaterial3D
var _hull_neon_color: Color = Color(0.22, 0.95, 1.0)
var _hull_flame_color: Color = Color(0.12, 0.86, 1.0, 1.0)
var _hull_tail_color: Color = Color(0.55, 0.18, 0.98, 1.0)
var _barrel_roll_cd_mult: float = 1.0
var _wingtip_beacon_left: Node3D
var _wingtip_beacon_right: Node3D
var _gun_left: MeshInstance3D
var _gun_right: MeshInstance3D
var _gun_recoil: float = 0.0
var _active_hull_id: int = 0
var _kit_quantum: Node3D
var _kit_apex: Node3D
var _kit_titan: Node3D
var _kit_omega: Node3D
var _omega_halo_ring: MeshInstance3D

const BARREL_ROLL_DURATION: float = 0.48
const BARREL_ROLL_COOLDOWN: float = 1.30
var _barrel_roll_timer: float = 0.0
var _barrel_roll_cd: float = 0.0
var _barrel_roll_dir: float = 1.0
var _roll_ready_flash: float = 0.0

var _reticle_near: MeshInstance3D
var _reticle_far: MeshInstance3D
var _reticle_mat: StandardMaterial3D

var _drone_left: Node3D
var _drone_right: Node3D
var _drones_enabled: bool = false
var _drone_recoil: float = 0.0

var _laser_beam_mesh: MeshInstance3D
var _laser_beam_mat: ShaderMaterial

var _time_accum: float = 0.0
var _shield_flash: float = 0.0
var _damage_invuln_timer: float = 0.0

# Переиспользуемые кэш-массивы координат (0 аллокаций в бою)
var _muzzle_cache: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _drone_muzzle_cache: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _empty_vec3_cache: Array[Vector3] = []
var _wingtip_cache: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func _ready() -> void:
	_build_glider_3d_model()
	_build_shield_dome()
	_build_wing_drones()
	_build_holo_reticle()
	_build_quantum_laser_beam()


func _build_glider_3d_model() -> void:
	_hull_root = Node3D.new()
	add_child(_hull_root)

	# Материалы корпуса глайдера с неоновым Fresnel-контуром (крылья и обвесы чётко читаются на фоне тёмного космоса)
	var armor_shader := load("res://Shaders/ShipArmor3D.gdshader") as Shader
	_mat_hull = ShaderMaterial.new()
	_mat_hull.shader = armor_shader
	_mat_hull.set_shader_parameter("armor_color", Color(0.15, 0.23, 0.38))
	_mat_hull.set_shader_parameter("rim_color", Color(0.22, 0.95, 1.0))
	_mat_hull.set_shader_parameter("rim_strength", 0.68)
	_mat_hull.set_shader_parameter("metallic_val", 0.78)
	_mat_hull.set_shader_parameter("roughness_val", 0.25)
	var mat_hull: ShaderMaterial = _mat_hull

	_mat_dark_armor = ShaderMaterial.new()
	_mat_dark_armor.shader = armor_shader
	_mat_dark_armor.set_shader_parameter("armor_color", Color(0.08, 0.12, 0.22))
	_mat_dark_armor.set_shader_parameter("rim_color", Color(0.22, 0.95, 1.0))
	_mat_dark_armor.set_shader_parameter("rim_strength", 0.52)
	_mat_dark_armor.set_shader_parameter("metallic_val", 0.85)
	_mat_dark_armor.set_shader_parameter("roughness_val", 0.30)
	var mat_dark_armor: ShaderMaterial = _mat_dark_armor

	_mat_cockpit = StandardMaterial3D.new()
	_mat_cockpit.albedo_color = Color(0.15, 0.88, 1.0, 0.92)
	_mat_cockpit.metallic = 0.35
	_mat_cockpit.roughness = 0.10
	_mat_cockpit.emission_enabled = true
	_mat_cockpit.emission = Color(0.12, 0.78, 1.0)
	_mat_cockpit.emission_energy_multiplier = 1.65
	var mat_cockpit: StandardMaterial3D = _mat_cockpit

	_wing_strip_mat = StandardMaterial3D.new()
	_wing_strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wing_strip_mat.albedo_color = Color(0.22, 0.95, 1.0)

	# Консолидированная гранёная 3D-геометрия глайдера (4 Draw Calls вместо 18 примитивов!)
	var glider_meshes: Dictionary = ProceduralShipMesh3D.get_glider_meshes()

	# 1. Основной корпус и стреловидные крылья с острой кромкой
	var hull_mi := MeshInstance3D.new()
	hull_mi.mesh = glider_meshes["hull"] as ArrayMesh
	hull_mi.material_override = mat_hull
	_hull_root.add_child(hull_mi)

	# 2. Тёмная броня (V-tail кили, угловые винглеты и боковые воздухозаборники)
	var dark_mi := MeshInstance3D.new()
	dark_mi.mesh = glider_meshes["dark"] as ArrayMesh
	dark_mi.material_override = mat_dark_armor
	_hull_root.add_child(dark_mi)

	# 3. Гранёная истребительная кабина пилота (Кокпит сверху)
	var cockpit := MeshInstance3D.new()
	cockpit.mesh = glider_meshes["cockpit"] as ArrayMesh
	cockpit.material_override = mat_cockpit
	_hull_root.add_child(cockpit)

	# 4. Неоновые световоды вдоль кромок крыльев, V-килей и винглетов
	_wing_strip_left = MeshInstance3D.new()
	_wing_strip_left.mesh = glider_meshes["neon"] as ArrayMesh
	_wing_strip_left.material_override = _wing_strip_mat
	_hull_root.add_child(_wing_strip_left)
	_wing_strip_right = _wing_strip_left

	# 5. Микро-детализация корпуса (пилоны, радиаторы, киль) — включается на Высокой графике (МАКС)
	_high_detail_inst = MeshInstance3D.new()
	_high_detail_inst.mesh = glider_meshes["high_detail"] as ArrayMesh
	_high_detail_inst.material_override = mat_dark_armor
	_hull_root.add_child(_high_detail_inst)

	# Якоря законцовок крыльев (для плазменных шлейфов при крене и манёврах)
	_wingtip_beacon_left = Node3D.new()
	_wingtip_beacon_left.position = Vector3(-2.26, 0.34, 0.62)
	_hull_root.add_child(_wingtip_beacon_left)

	_wingtip_beacon_right = Node3D.new()
	_wingtip_beacon_right.position = Vector3(2.26, 0.34, 0.62)
	_hull_root.add_child(_wingtip_beacon_right)

	# 6. Оружейные плазменные стволы под крыльями (с визуальным ходом отдачи при стрельбе)
	var gun_cyl := CylinderMesh.new()
	gun_cyl.top_radius = 0.07
	gun_cyl.bottom_radius = 0.10
	gun_cyl.height = 1.25
	gun_cyl.radial_segments = 8

	_gun_left = MeshInstance3D.new()
	_gun_left.mesh = gun_cyl
	_gun_left.material_override = mat_dark_armor
	_gun_left.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_gun_left.position = Vector3(-1.05, -0.14, -0.58)
	_hull_root.add_child(_gun_left)

	_gun_right = MeshInstance3D.new()
	_gun_right.mesh = gun_cyl
	_gun_right.material_override = mat_dark_armor
	_gun_right.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_gun_right.position = Vector3(1.05, -0.14, -0.58)
	_hull_root.add_child(_gun_right)

	# 7. Двойные реактивные сопла сзади (+Z) и факелы плазмы
	var nozzle_cyl := CylinderMesh.new()
	nozzle_cyl.top_radius = 0.25
	nozzle_cyl.bottom_radius = 0.20
	nozzle_cyl.height = 0.55
	nozzle_cyl.radial_segments = 12

	var burner_torus := TorusMesh.new()
	burner_torus.inner_radius = 0.12
	burner_torus.outer_radius = 0.21
	burner_torus.rings = 16
	burner_torus.ring_segments = 8
	_mat_burner = StandardMaterial3D.new()
	_mat_burner.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_burner.albedo_color = Color(0.75, 0.98, 1.0)
	var mat_burner: StandardMaterial3D = _mat_burner

	for side_n: float in [-0.30, 0.30]:
		var nozzle := MeshInstance3D.new()
		nozzle.mesh = nozzle_cyl
		nozzle.material_override = mat_dark_armor
		nozzle.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		nozzle.position = Vector3(side_n, 0.0, 1.08)
		_hull_root.add_child(nozzle)

		var burner_ring := MeshInstance3D.new()
		burner_ring.mesh = burner_torus
		burner_ring.material_override = mat_burner
		burner_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		burner_ring.position = Vector3(side_n, 0.0, 1.34)
		_hull_root.add_child(burner_ring)

	_jet_mat = ShaderMaterial.new()
	var jet_shader := load("res://Shaders/PlasmaJet3D.gdshader") as Shader
	_jet_mat.shader = jet_shader

	var jet_cone := CylinderMesh.new()
	jet_cone.top_radius = 0.22
	jet_cone.bottom_radius = 0.01
	jet_cone.height = 2.45
	jet_cone.radial_segments = 12
	jet_cone.cap_top = false
	jet_cone.cap_bottom = false
	jet_cone.material = _jet_mat

	_jet_left = MeshInstance3D.new()
	_jet_left.mesh = jet_cone
	_jet_left.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_jet_left.position = Vector3(-0.30, 0.0, 2.35)
	_hull_root.add_child(_jet_left)

	_jet_right = MeshInstance3D.new()
	_jet_right.mesh = jet_cone
	_jet_right.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_jet_right.position = Vector3(0.30, 0.0, 2.35)
	_hull_root.add_child(_jet_right)

	_engine_light = OmniLight3D.new()
	_engine_light.light_color = Color(0.20, 0.90, 1.0)
	_engine_light.light_energy = 2.4
	_engine_light.omni_range = 6.5
	_engine_light.position = Vector3(0.0, 0.15, 1.65)
	_hull_root.add_child(_engine_light)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.light_color = Color(0.22, 0.95, 1.0)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 5.2
	_muzzle_light.position = Vector3(0.0, 0.12, -1.95)
	_hull_root.add_child(_muzzle_light)

	_build_hull_geometry_kits()


func _build_hull_geometry_kits() -> void:
	# Корпус 0 («КВАНТ-СТРАЖ»): гранёный спинной гребень стабилизации с неоновой кромкой
	_kit_quantum = Node3D.new()
	_hull_root.add_child(_kit_quantum)
	var k0: Dictionary = ProceduralShipMesh3D.get_glider_kit_meshes(0)
	var k0_dark := MeshInstance3D.new()
	k0_dark.mesh = k0["dark"] as ArrayMesh
	k0_dark.material_override = _mat_dark_armor
	_kit_quantum.add_child(k0_dark)
	var k0_neon := MeshInstance3D.new()
	k0_neon.mesh = k0["neon"] as ArrayMesh
	k0_neon.material_override = _wing_strip_mat
	_kit_quantum.add_child(k0_neon)

	# Корпус 1 («АПЕКС-ПЕРЕХВАТЧИК»): гранёные носовые ПГО-канарды и сдвоенные скоростные кили-лезвия
	_kit_apex = Node3D.new()
	_kit_apex.visible = false
	_hull_root.add_child(_kit_apex)
	var k1: Dictionary = ProceduralShipMesh3D.get_glider_kit_meshes(1)
	var k1_hull := MeshInstance3D.new()
	k1_hull.mesh = k1["hull"] as ArrayMesh
	k1_hull.material_override = _mat_hull
	_kit_apex.add_child(k1_hull)
	var k1_dark := MeshInstance3D.new()
	k1_dark.mesh = k1["dark"] as ArrayMesh
	k1_dark.material_override = _mat_dark_armor
	_kit_apex.add_child(k1_dark)
	var k1_neon := MeshInstance3D.new()
	k1_neon.mesh = k1["neon"] as ArrayMesh
	k1_neon.material_override = _wing_strip_mat
	_kit_apex.add_child(k1_neon)

	# Корпус 2 («КРЕЙСЕР ТИТАН»): тяжёлые скошенные броне-спонсоны и спинной купольный эмиттер щита
	_kit_titan = Node3D.new()
	_kit_titan.visible = false
	_hull_root.add_child(_kit_titan)
	var k2: Dictionary = ProceduralShipMesh3D.get_glider_kit_meshes(2)
	var k2_dark := MeshInstance3D.new()
	k2_dark.mesh = k2["dark"] as ArrayMesh
	k2_dark.material_override = _mat_dark_armor
	_kit_titan.add_child(k2_dark)
	var k2_neon := MeshInstance3D.new()
	k2_neon.mesh = k2["neon"] as ArrayMesh
	k2_neon.material_override = _wing_strip_mat
	_kit_titan.add_child(k2_neon)

	var dome_em_mesh := SphereMesh.new()
	dome_em_mesh.radius = 0.23
	dome_em_mesh.height = 0.34
	dome_em_mesh.radial_segments = 12
	dome_em_mesh.rings = 6
	var dome_em := MeshInstance3D.new()
	dome_em.mesh = dome_em_mesh
	dome_em.material_override = _mat_cockpit
	dome_em.position = Vector3(0.0, 0.25, 0.36)
	_kit_titan.add_child(dome_em)

	var dome_ring_mesh := TorusMesh.new()
	dome_ring_mesh.inner_radius = 0.25
	dome_ring_mesh.outer_radius = 0.33
	dome_ring_mesh.rings = 16
	dome_ring_mesh.ring_segments = 8
	var dome_ring := MeshInstance3D.new()
	dome_ring.mesh = dome_ring_mesh
	dome_ring.material_override = _wing_strip_mat
	dome_ring.position = Vector3(0.0, 0.28, 0.36)
	_kit_titan.add_child(dome_ring)

	# Корпус 3 («ФАНТОМ ОМЕГА»): хищные серповидные внешние перья крыльев и парящее кольцо сингулярности
	_kit_omega = Node3D.new()
	_kit_omega.visible = false
	_hull_root.add_child(_kit_omega)
	var k3: Dictionary = ProceduralShipMesh3D.get_glider_kit_meshes(3)
	var k3_hull := MeshInstance3D.new()
	k3_hull.mesh = k3["hull"] as ArrayMesh
	k3_hull.material_override = _mat_hull
	_kit_omega.add_child(k3_hull)
	var k3_neon := MeshInstance3D.new()
	k3_neon.mesh = k3["neon"] as ArrayMesh
	k3_neon.material_override = _wing_strip_mat
	_kit_omega.add_child(k3_neon)

	var halo_torus := TorusMesh.new()
	halo_torus.inner_radius = 0.44
	halo_torus.outer_radius = 0.53
	halo_torus.rings = 20
	halo_torus.ring_segments = 8
	_omega_halo_ring = MeshInstance3D.new()
	_omega_halo_ring.mesh = halo_torus
	_omega_halo_ring.material_override = _wing_strip_mat
	_omega_halo_ring.position = Vector3(0.0, 0.56, 0.22)
	_omega_halo_ring.rotation_degrees = Vector3(16.0, 0.0, 0.0)
	_kit_omega.add_child(_omega_halo_ring)


func _build_shield_dome() -> void:
	_shield_dome = MeshInstance3D.new()
	var dome_mesh := SphereMesh.new()
	dome_mesh.radius = 2.15
	dome_mesh.height = 4.30
	dome_mesh.radial_segments = 22
	dome_mesh.rings = 12

	_shield_shader_mat = ShaderMaterial.new()
	_shield_shader_mat.shader = load("res://Shaders/ShieldDome3D.gdshader") as Shader
	_shield_shader_mat.set_shader_parameter("shield_color", Color(0.20, 0.92, 1.0, 0.45))
	_shield_shader_mat.set_shader_parameter("intensity", 0.22)

	_shield_dome.mesh = dome_mesh
	_shield_dome.material_override = _shield_shader_mat
	_shield_dome.scale = Vector3(1.18, 0.65, 1.25)
	_hull_root.add_child(_shield_dome)


func _build_wing_drones() -> void:
	# Гранёные 3D боевые модули-ведомые (клиновидная броня, крылышки, спаренные стволы, визор и микро-сопло)
	var drone_meshes: Dictionary = ProceduralShipMesh3D.get_wing_drone_meshes()
	var jet_sphere := SphereMesh.new()
	jet_sphere.radius = 0.16
	jet_sphere.height = 0.32
	jet_sphere.radial_segments = 8
	jet_sphere.rings = 5

	var mat_drone_jet: ShaderMaterial = WeaponProjectile3D.get_shared_plasma_material()
	var drone_col := Color(0.24, 1.0, 0.78, 0.96)

	var drone_nodes: Array[Node3D] = []
	for side_x: float in [-2.68, 2.68]:
		var d_root := Node3D.new()
		d_root.position = Vector3(side_x, 0.24, -0.12)
		add_child(d_root)

		var d_hull := MeshInstance3D.new()
		d_hull.mesh = drone_meshes["hull"] as ArrayMesh
		d_hull.material_override = _mat_hull
		d_root.add_child(d_hull)

		var d_dark := MeshInstance3D.new()
		d_dark.mesh = drone_meshes["dark"] as ArrayMesh
		d_dark.material_override = _mat_dark_armor
		d_root.add_child(d_dark)

		var d_neon := MeshInstance3D.new()
		d_neon.mesh = drone_meshes["neon"] as ArrayMesh
		d_neon.material_override = _wing_strip_mat
		d_root.add_child(d_neon)

		# Компактный объёмный плазменный факел реактивного микро-двигателя сзади (+Z)
		var d_jet := MeshInstance3D.new()
		d_jet.mesh = jet_sphere
		d_jet.material_override = mat_drone_jet
		d_jet.position = Vector3(0.0, 0.0, 0.66)
		d_jet.scale = Vector3(0.85, 0.72, 2.15)
		d_jet.set_instance_shader_parameter("plasma_color", drone_col)
		d_jet.set_instance_shader_parameter("core_sharpness", 4.2)
		d_root.add_child(d_jet)

		drone_nodes.append(d_root)

	_drone_left = drone_nodes[0]
	_drone_right = drone_nodes[1]
	set_drones_active(false)


func _build_holo_reticle() -> void:
	_reticle_mat = StandardMaterial3D.new()
	_reticle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_reticle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_reticle_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_reticle_mat.albedo_color = Color(0.22, 0.96, 1.0, 0.18)

	var ring_near_mesh := TorusMesh.new()
	ring_near_mesh.inner_radius = 0.68
	ring_near_mesh.outer_radius = 0.74
	ring_near_mesh.rings = 18
	ring_near_mesh.ring_segments = 8

	_reticle_near = MeshInstance3D.new()
	_reticle_near.mesh = ring_near_mesh
	_reticle_near.material_override = _reticle_mat
	_reticle_near.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_reticle_near.position = Vector3(0.0, 0.0, -14.0)
	_reticle_near.visible = false
	_hull_root.add_child(_reticle_near)

	var ring_far_mesh := TorusMesh.new()
	ring_far_mesh.inner_radius = 1.06
	ring_far_mesh.outer_radius = 1.14
	ring_far_mesh.rings = 22
	ring_far_mesh.ring_segments = 8

	_reticle_far = MeshInstance3D.new()
	_reticle_far.mesh = ring_far_mesh
	_reticle_far.material_override = _reticle_mat
	_reticle_far.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_reticle_far.position = Vector3(0.0, 0.0, -28.0)
	_hull_root.add_child(_reticle_far)


func _build_quantum_laser_beam() -> void:
	# Объёмный плазменный луч в 1 цилиндр вместо 2 (горячая белая ось + мягкий ореол и бегущая волна энергии!)
	_laser_beam_mat = ShaderMaterial.new()
	_laser_beam_mat.shader = load("res://Shaders/LaserBeam3D.gdshader") as Shader

	var outer_cyl := CylinderMesh.new()
	outer_cyl.top_radius = 0.30
	outer_cyl.bottom_radius = 0.30
	outer_cyl.height = 1.0
	outer_cyl.radial_segments = 10
	outer_cyl.cap_top = false
	outer_cyl.cap_bottom = false

	_laser_beam_mesh = MeshInstance3D.new()
	_laser_beam_mesh.mesh = outer_cyl
	_laser_beam_mesh.material_override = _laser_beam_mat
	_laser_beam_mesh.visible = false
	add_child(_laser_beam_mesh)


func reset_glider() -> void:
	position = Vector3.ZERO
	target_pos = Vector2.ZERO
	current_vel = Vector2.ZERO
	if _hull_root != null:
		_hull_root.rotation = Vector3.ZERO
	_shield_flash = 0.0
	_damage_invuln_timer = 0.0
	_barrel_roll_timer = 0.0
	_barrel_roll_cd = 0.0
	_roll_ready_flash = 0.0
	_gun_recoil = 0.0
	_drone_recoil = 0.0
	_muzzle_flash_energy = 0.0
	if _muzzle_light != null:
		_muzzle_light.light_energy = 0.0
	if _gun_left != null:
		_gun_left.position.z = -0.58
	if _gun_right != null:
		_gun_right.position.z = -0.58
	if _drone_left != null:
		_drone_left.rotation = Vector3.ZERO
	if _drone_right != null:
		_drone_right.rotation = Vector3.ZERO
	hide_quantum_laser()


func trigger_barrel_roll(dir_sign: float = 1.0) -> bool:
	if _barrel_roll_timer > 0.0 or _barrel_roll_cd > 0.0:
		return false
	_barrel_roll_timer = BARREL_ROLL_DURATION
	_barrel_roll_cd = BARREL_ROLL_COOLDOWN * _barrel_roll_cd_mult
	_barrel_roll_dir = -1.0 if dir_sign < 0.0 else 1.0
	_shield_flash = maxf(_shield_flash, 0.72)
	move_target_by_delta(Vector2(_barrel_roll_dir * 1.45, 0.0))
	return true


func is_barrel_rolling() -> bool:
	return _barrel_roll_timer > 0.0


func get_barrel_roll_ready_ratio() -> float:
	var max_cd: float = maxf(0.1, BARREL_ROLL_COOLDOWN * _barrel_roll_cd_mult)
	return clampf(1.0 - (_barrel_roll_cd / max_cd), 0.0, 1.0)


func set_drones_active(active: bool) -> void:
	_drones_enabled = active
	if _drone_left != null:
		_drone_left.visible = active
	if _drone_right != null:
		_drone_right.visible = active


func apply_hull_skin(hull_id: int, barrel_cd_mult: float = 1.0) -> void:
	_barrel_roll_cd_mult = clampf(barrel_cd_mult, 0.5, 1.2)
	var hull_c := Color(0.14, 0.21, 0.35)
	var dark_c := Color(0.07, 0.11, 0.20)
	var cock_c := Color(0.15, 0.88, 1.0, 0.92)
	var neon_c := Color(0.22, 0.95, 1.0)
	var flame_c := Color(0.12, 0.86, 1.0, 1.0)
	var tail_c := Color(0.55, 0.18, 0.98, 1.0)

	if hull_id == 1:
		# АПЕКС-ПЕРЕХВАТЧИК: ало-рубиновый с золотисто-огненным неоном
		hull_c = Color(0.36, 0.09, 0.14)
		dark_c = Color(0.16, 0.05, 0.08)
		cock_c = Color(1.0, 0.72, 0.20, 0.94)
		neon_c = Color(1.0, 0.42, 0.22)
		flame_c = Color(1.0, 0.58, 0.16, 1.0)
		tail_c = Color(1.0, 0.18, 0.32, 1.0)
	elif hull_id == 2:
		# КРЕЙСЕР ТИТАН: изумрудно-стальной с золотыми акцентами
		hull_c = Color(0.12, 0.28, 0.24)
		dark_c = Color(0.06, 0.14, 0.13)
		cock_c = Color(0.28, 1.0, 0.72, 0.94)
		neon_c = Color(0.26, 1.0, 0.66)
		flame_c = Color(0.22, 1.0, 0.68, 1.0)
		tail_c = Color(0.96, 0.78, 0.20, 1.0)
	elif hull_id == 3:
		# ФАНТОМ ОМЕГА: тёмный обсидиан с аметистово-плазменным свечением
		hull_c = Color(0.13, 0.08, 0.24)
		dark_c = Color(0.05, 0.03, 0.11)
		cock_c = Color(0.88, 0.34, 1.0, 0.95)
		neon_c = Color(0.84, 0.32, 1.0)
		flame_c = Color(0.82, 0.28, 1.0, 1.0)
		tail_c = Color(0.24, 0.92, 1.0, 1.0)

	_hull_neon_color = neon_c
	_hull_flame_color = flame_c
	_hull_tail_color = tail_c

	if _mat_hull != null:
		_mat_hull.set_shader_parameter("armor_color", hull_c)
		_mat_hull.set_shader_parameter("rim_color", neon_c)
	if _mat_dark_armor != null:
		_mat_dark_armor.set_shader_parameter("armor_color", dark_c)
		_mat_dark_armor.set_shader_parameter("rim_color", neon_c)
	if _mat_cockpit != null:
		_mat_cockpit.albedo_color = cock_c
		_mat_cockpit.emission = Color(cock_c.r, cock_c.g, cock_c.b)
	if _mat_burner != null:
		_mat_burner.albedo_color = neon_c.lightened(0.45)
	if _wing_strip_mat != null:
		_wing_strip_mat.albedo_color = neon_c

	_active_hull_id = clampi(hull_id, 0, 3)
	if _kit_quantum != null:
		_kit_quantum.visible = (_active_hull_id == 0)
	if _kit_apex != null:
		_kit_apex.visible = (_active_hull_id == 1)
	if _kit_titan != null:
		_kit_titan.visible = (_active_hull_id == 2)
	if _kit_omega != null:
		_kit_omega.visible = (_active_hull_id == 3)


func get_active_hull_kit_index() -> int:
	return _active_hull_id


func get_hull_neon_color() -> Color:
	return _hull_neon_color


func set_dynamic_lights_enabled(enabled: bool) -> void:
	if _engine_light != null:
		_engine_light.visible = enabled
	if _muzzle_light != null:
		_muzzle_light.visible = enabled


func set_high_detail_geometry(enabled: bool) -> void:
	if _high_detail_inst != null:
		_high_detail_inst.visible = enabled


func trigger_shield_flash(is_damage: bool = true) -> void:
	_shield_flash = 1.0
	if is_damage:
		_damage_invuln_timer = 1.15


func trigger_muzzle_flash(is_heavy: bool = false) -> void:
	_muzzle_flash_energy = 2.2 if is_heavy else 1.25
	_gun_recoil = maxf(_gun_recoil, 0.24 if is_heavy else 0.11)
	if _muzzle_light != null:
		_muzzle_light.light_color = Color(0.25, 1.0, 0.62) if is_heavy else Color(0.20, 0.94, 1.0)
		_muzzle_light.light_energy = _muzzle_flash_energy


func trigger_drone_recoil() -> void:
	_drone_recoil = maxf(_drone_recoil, 0.16)


func is_damage_invulnerable() -> bool:
	return _damage_invuln_timer > 0.0


func move_target_by_delta(delta_xy: Vector2) -> void:
	target_pos.x = clampf(target_pos.x + delta_xy.x, -BOUNDS_X, BOUNDS_X)
	target_pos.y = clampf(target_pos.y + delta_xy.y, BOUNDS_Y_MIN, BOUNDS_Y_MAX)


func set_target_normalized(norm_xy: Vector2) -> void:
	target_pos.x = clampf(norm_xy.x * BOUNDS_X, -BOUNDS_X, BOUNDS_X)
	target_pos.y = clampf(lerpf(BOUNDS_Y_MIN, BOUNDS_Y_MAX, (norm_xy.y + 1.0) * 0.5), BOUNDS_Y_MIN, BOUNDS_Y_MAX)


func update_glider(
	delta: float,
	key_input: Vector2,
	responsiveness: float,
	is_hyper: bool,
	is_tunnel: bool,
	is_overdrive: bool,
	_shields_count: int
) -> void:
	_time_accum += delta
	if _damage_invuln_timer > 0.0:
		_damage_invuln_timer = maxf(0.0, _damage_invuln_timer - delta)
	if _shield_flash > 0.0:
		_shield_flash = maxf(0.0, _shield_flash - delta * 2.4)
	if _barrel_roll_cd > 0.0:
		_barrel_roll_cd = maxf(0.0, _barrel_roll_cd - delta)
		if _barrel_roll_cd <= 0.0:
			_roll_ready_flash = 1.0
	if _roll_ready_flash > 0.0:
		_roll_ready_flash = maxf(0.0, _roll_ready_flash - delta * 3.8)
	if _barrel_roll_timer > 0.0:
		_barrel_roll_timer = maxf(0.0, _barrel_roll_timer - delta)

	# Клавиатурное управление плавно сдвигает целевую точку в 3D-плоскости XY
	if key_input.length_squared() > 0.001:
		var key_speed: float = 15.0 * responsiveness
		target_pos.x = clampf(target_pos.x + key_input.x * key_speed * delta, -BOUNDS_X, BOUNDS_X)
		target_pos.y = clampf(target_pos.y + key_input.y * key_speed * delta, BOUNDS_Y_MIN, BOUNDS_Y_MAX)

	var prev_pos := Vector2(position.x, position.y)
	# FPS-независимое экспоненциальное скольжение (без ступенек при колебаниях времени кадра на 60/90/120 Гц)
	var follow_alpha: float = 1.0 - exp(-17.5 * responsiveness * delta)
	position.x = lerpf(position.x, target_pos.x, follow_alpha)
	position.y = lerpf(position.y, target_pos.y, follow_alpha)

	if delta > 0.0001:
		var inst_vel: Vector2 = (Vector2(position.x, position.y) - prev_pos) / delta
		var vel_alpha: float = 1.0 - exp(-22.0 * delta)
		current_vel = current_vel.lerp(inst_vel, vel_alpha)

	# Реалистичный воздушный 3D-крен (Roll), тангаж (Pitch) и рыскание (Yaw) при манёврах
	var norm_vx: float = clampf(current_vel.x / 12.5, -1.0, 1.0)
	var norm_vy: float = clampf(current_vel.y / 10.5, -1.0, 1.0)

	var desired_roll: float = deg_to_rad(-norm_vx * MAX_ROLL_DEG) + sin(_time_accum * 2.2) * 0.022
	var desired_pitch: float = deg_to_rad(norm_vy * MAX_PITCH_DEG) + cos(_time_accum * 1.8) * 0.014
	var desired_yaw: float = deg_to_rad(-norm_vx * MAX_YAW_DEG)

	if _hull_root != null:
		var rot_alpha: float = 1.0 - exp(-12.5 * delta)
		if _barrel_roll_timer > 0.0:
			var roll_t: float = 1.0 - (_barrel_roll_timer / BARREL_ROLL_DURATION)
			var eased_t: float = roll_t * roll_t * (3.0 - 2.0 * roll_t)
			_hull_root.rotation.z = desired_roll - _barrel_roll_dir * eased_t * TAU
		else:
			_hull_root.rotation.z = lerp_angle(_hull_root.rotation.z, desired_roll, rot_alpha)
		_hull_root.rotation.x = lerp_angle(_hull_root.rotation.x, desired_pitch, rot_alpha)
		_hull_root.rotation.y = lerp_angle(_hull_root.rotation.y, desired_yaw, rot_alpha)

	# Обновляем реактивную плазму из сопел глайдера
	var thrust_lvl: float = 1.85 if (is_hyper or is_tunnel) else (1.35 if is_overdrive else 1.0)
	thrust_lvl += clampf(current_vel.length() * 0.03, 0.0, 0.35)
	if _jet_mat != null:
		_jet_mat.set_shader_parameter("thrust_power", thrust_lvl)
		if is_hyper or is_tunnel:
			_jet_mat.set_shader_parameter("flame_color", Color(0.25, 1.0, 0.72, 1.0))
			_jet_mat.set_shader_parameter("tail_color", Color(0.96, 0.25, 0.92, 1.0))
		elif is_overdrive:
			_jet_mat.set_shader_parameter("flame_color", Color(1.0, 0.84, 0.24, 1.0))
			_jet_mat.set_shader_parameter("tail_color", Color(1.0, 0.28, 0.86, 1.0))
		else:
			_jet_mat.set_shader_parameter("flame_color", _hull_flame_color)
			_jet_mat.set_shader_parameter("tail_color", _hull_tail_color)

	if _jet_left != null and _jet_right != null:
		var jet_len_scale: float = lerpf(0.95, 1.55, clampf((thrust_lvl - 1.0) * 0.9, 0.0, 1.0))
		_jet_left.scale = Vector3(1.0, jet_len_scale, 1.0)
		_jet_right.scale = Vector3(1.0, jet_len_scale, 1.0)
		_jet_left.position.z = 1.25 + 1.25 * jet_len_scale
		_jet_right.position.z = 1.25 + 1.25 * jet_len_scale

	if _engine_light != null:
		_engine_light.light_energy = 2.2 * thrust_lvl
		_engine_light.light_color = Color(0.32, 1.0, 0.82) if (is_hyper or is_tunnel) else (Color(1.0, 0.78, 0.28) if is_overdrive else _hull_neon_color)

	if _muzzle_flash_energy > 0.0:
		_muzzle_flash_energy = maxf(0.0, _muzzle_flash_energy - delta * 14.0)
		if _muzzle_light != null:
			_muzzle_light.light_energy = _muzzle_flash_energy

	if _gun_recoil > 0.0:
		_gun_recoil = move_toward(_gun_recoil, 0.0, delta * 1.45)
		if _gun_left != null:
			_gun_left.position.z = -0.58 + _gun_recoil
		if _gun_right != null:
			_gun_right.position.z = -0.58 + _gun_recoil

	if _kit_omega != null and _kit_omega.visible and _omega_halo_ring != null:
		_omega_halo_ring.rotate_object_local(Vector3.UP, delta * 2.4)

	# Цвет неоновых кромок крыльев
	if _wing_strip_mat != null:
		if is_hyper or is_tunnel:
			var hue: float = fmod(_time_accum * 0.65, 1.0)
			_wing_strip_mat.albedo_color = Color.from_hsv(hue, 0.75, 1.0)
		elif is_overdrive:
			_wing_strip_mat.albedo_color = Color(1.0, 0.85, 0.24)
		else:
			_wing_strip_mat.albedo_color = _hull_neon_color.lerp(Color.WHITE, _roll_ready_flash * 0.72)

	# Обновляем френелевский купол 3D Грави-Щита (тонкая сотовая кромка в Гипер-режиме и яркий всплеск при попадании/сборе щита)
	if _shield_dome != null and _shield_shader_mat != null:
		var show_dome: bool = _shield_flash > 0.01 or is_hyper or is_tunnel or _damage_invuln_timer > 0.0
		_shield_dome.visible = show_dome
		if show_dome:
			var base_int: float = 0.36 if (is_hyper or is_tunnel) else 0.22
			var total_int: float = clampf(base_int + _shield_flash * 1.05, 0.0, 1.35)
			var shield_col := Color(0.20, 0.92, 1.0, 0.52)
			if _damage_invuln_timer > 0.0:
				shield_col = Color(1.0, 0.32, 0.52, 0.65)
			elif is_hyper or is_tunnel:
				shield_col = Color(0.32, 1.0, 0.78, 0.60)
			_shield_shader_mat.set_shader_parameter("shield_color", shield_col)
			_shield_shader_mat.set_shader_parameter("intensity", total_int)

	# Анимация боевых крыльевых 3D-дронов (держат курс по -Z, синхронно кренятся с глайдером и отдают при залпе!)
	if _drone_recoil > 0.0:
		_drone_recoil = maxf(0.0, _drone_recoil - delta * 1.45)
	if _drones_enabled and _drone_left != null and _drone_right != null:
		var bob: float = sin(_time_accum * 4.2) * 0.16
		var drone_rot_alpha: float = 1.0 - exp(-9.5 * delta)
		var target_d_roll: float = desired_roll * 0.85
		var target_d_pitch: float = desired_pitch * 0.78
		var target_d_yaw: float = desired_yaw * 0.75
		_drone_left.position = Vector3(-2.68, 0.24 + bob, -0.12 + _drone_recoil)
		_drone_right.position = Vector3(2.68, 0.24 - bob, -0.12 + _drone_recoil)
		_drone_left.rotation.z = lerp_angle(_drone_left.rotation.z, target_d_roll + 0.08, drone_rot_alpha)
		_drone_right.rotation.z = lerp_angle(_drone_right.rotation.z, target_d_roll - 0.08, drone_rot_alpha)
		_drone_left.rotation.x = lerp_angle(_drone_left.rotation.x, target_d_pitch, drone_rot_alpha)
		_drone_right.rotation.x = lerp_angle(_drone_right.rotation.x, target_d_pitch, drone_rot_alpha)
		_drone_left.rotation.y = lerp_angle(_drone_left.rotation.y, target_d_yaw, drone_rot_alpha)
		_drone_right.rotation.y = lerp_angle(_drone_right.rotation.y, target_d_yaw, drone_rot_alpha)


func update_target_lock(has_target: bool, target_world_pos: Vector3, delta: float) -> void:
	if _reticle_far == null or _reticle_mat == null or _hull_root == null:
		return
	var lerp_t: float = clampf(delta * 10.0, 0.0, 1.0)
	if has_target:
		var local_t: Vector3 = _hull_root.to_local(target_world_pos)
		var clamped_x: float = clampf(local_t.x * 0.45, -3.5, 3.5)
		var clamped_y: float = clampf(local_t.y * 0.45, -2.5, 2.5)
		_reticle_far.position = _reticle_far.position.lerp(Vector3(clamped_x, clamped_y, -26.0), lerp_t)
		var pulse_s: float = 1.0 + 0.10 * sin(_time_accum * 14.0)
		_reticle_far.scale = Vector3.ONE * pulse_s
		if _reticle_near != null:
			_reticle_near.visible = true
			_reticle_near.position = _reticle_near.position.lerp(Vector3(clamped_x * 0.38, clamped_y * 0.38, -14.0), lerp_t)
			_reticle_near.scale = Vector3.ONE * (0.88 + 0.07 * sin(_time_accum * 14.0 + 1.4))
		_reticle_mat.albedo_color = Color(0.28, 1.0, 0.62, 0.44)
	else:
		_reticle_far.position = _reticle_far.position.lerp(Vector3(0.0, 0.0, -28.0), lerp_t)
		_reticle_far.scale = Vector3.ONE
		if _reticle_near != null:
			_reticle_near.visible = false
		_reticle_mat.albedo_color = Color(0.22, 0.96, 1.0, 0.16)


func show_quantum_laser(target_world_pos: Vector3, is_overdrive: bool = false) -> void:
	if _laser_beam_mesh == null:
		return
	var start_pos: Vector3 = global_position + Vector3(0.0, 0.05, -2.2)
	if not FxManager3D.orient_cylinder_between(_laser_beam_mesh, start_pos, target_world_pos, 1.0, 0.5):
		_laser_beam_mesh.visible = false
		return

	_laser_beam_mesh.visible = true
	if _laser_beam_mat != null:
		var b_col: Color = Color(1.0, 0.36, 0.94, 0.96) if is_overdrive else Color(0.18, 0.94, 1.0, 0.94)
		_laser_beam_mat.set_shader_parameter("beam_color", b_col)


func hide_quantum_laser() -> void:
	if _laser_beam_mesh != null:
		_laser_beam_mesh.visible = false


func get_muzzle_positions() -> Array[Vector3]:
	if _hull_root == null:
		_muzzle_cache[0] = global_position + Vector3(-1.0, -0.1, -1.5)
		_muzzle_cache[1] = global_position + Vector3(1.0, -0.1, -1.5)
		return _muzzle_cache
	_muzzle_cache[0] = _hull_root.to_global(Vector3(-1.05, -0.14, -1.45))
	_muzzle_cache[1] = _hull_root.to_global(Vector3(1.05, -0.14, -1.45))
	return _muzzle_cache


func get_nose_muzzle_position() -> Vector3:
	if _hull_root == null:
		return global_position + Vector3(0.0, 0.0, -2.5)
	return _hull_root.to_global(Vector3(0.0, -0.02, -2.65))


func get_drone_muzzle_positions() -> Array[Vector3]:
	if not _drones_enabled or _drone_left == null or _drone_right == null:
		return _empty_vec3_cache
	_drone_muzzle_cache[0] = _drone_left.global_position + Vector3(0.0, -0.05, -0.88)
	_drone_muzzle_cache[1] = _drone_right.global_position + Vector3(0.0, -0.05, -0.88)
	return _drone_muzzle_cache


func get_wingtip_positions() -> Array[Vector3]:
	if _wingtip_beacon_left != null and _wingtip_beacon_right != null:
		_wingtip_cache[0] = _wingtip_beacon_left.global_position + Vector3(0.0, 0.0, 0.25)
		_wingtip_cache[1] = _wingtip_beacon_right.global_position + Vector3(0.0, 0.0, 0.25)
		return _wingtip_cache
	_wingtip_cache[0] = global_position + Vector3(-2.1, 0.1, 0.4)
	_wingtip_cache[1] = global_position + Vector3(2.1, 0.1, 0.4)
	return _wingtip_cache
