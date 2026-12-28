class_name SpaceEntity3D
extends Node3D

## 3D-объекты глубокого космоса, летящие навстречу глайдеру:
## - Процедурные 3D-метеориты (каменные, кристаллические, нестабильные зелёные и золотые плазменные метеориты-бомбы)
## - Энергетические 3D-сферы, капсулы Грави-Щита и 4 вида спецоружия
## - Гигантская 3D Чёрная дыра с горизонтом событий, фотонным гало и аккреционным диском (BlackHoleDisk3D.gdshader)

enum Kind {
	METEOR_ROCK,
	METEOR_PLASMA_GREEN,
	METEOR_PLASMA_GOLD,
	METEOR_CRYSTAL,
	ORB_ENERGY,
	ORB_HYPER_CORE,
	ORB_SHIELD,
	ORB_WEAPON_PLASMA,
	ORB_WEAPON_VULCAN,
	ORB_WEAPON_LASER,
	ORB_WEAPON_MISSILE,
	ORB_QUANTUM_CRYSTAL,
	BOOST_RING_3D,
	BLACK_HOLE_PORTAL,
	ENEMY_INTERCEPTOR,
	ENEMY_SNIPER_3D,
	ENEMY_BOSS_3D,
	LASER_BARRIER_GATE
}

enum BossArchetype {
	TITAN_CRUISER,
	PHANTOM_SNIPER,
	SWARM_CARRIER,
	OMEGA_DREADNOUGHT
}

var kind: Kind = Kind.METEOR_ROCK
var radius: float = 1.6
var max_hp: float = 40.0
var hp: float = 40.0
var score_value: int = 50
var crystal_value: int = 1
var velocity: Vector3 = Vector3(0.0, 0.0, 42.0)
var rot_speed: Vector3 = Vector3(1.0, 1.4, 0.7)
var grazed: bool = false
var is_destroyed: bool = false
var destroy_handled: bool = false
var age: float = 0.0
var boss_title: String = ""
var boss_archetype: BossArchetype = BossArchetype.TITAN_CRUISER
var boss_tier: int = 1
var boss_enraged: bool = false
var fire_cooldown: float = 1.4
var fire_interval: float = 1.6
var spawn_origin_xy: Vector2 = Vector2.ZERO
var attack_counter: int = 0
var is_boss_minion: bool = false
var sniper_aim_pos: Vector3 = Vector3.ZERO
var boss_aim_points: Array[Vector3] = []
var barrier_half_span: float = 3.20
var barrier_angle: float = 0.0
var barrier_rot_vel: float = 0.0

const BOSS_WARP_DURATION: float = 0.68
const SPAWN_FADE_DURATION: float = 0.24

var _visual_root: Node3D
var _rock_mesh_inst: MeshInstance3D
var _extra_hull_inst: MeshInstance3D
var _plasma_core_inst: MeshInstance3D
var _ring_inst: MeshInstance3D
var _sniper_sight_inst: MeshInstance3D
var _boss_aux_nodes: Array[Node3D] = []
var _boss_sight_insts: Array[MeshInstance3D] = []
var _barrier_pylons_cache: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _boss_dash_target: Vector2 = Vector2.ZERO
var _boss_dash_timer: float = 0.0
var _boss_warp_timer: float = 0.0
var _spawn_fade_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _hit_flash_cd: float = 0.0
var _base_rock_mat: Material

# Статический кэш процедурно сгенерированных 3D-скал и материалов
static var high_detail_geometry: bool = true
static var current_sector_index: int = 0
static var _rock_meshes_low: Array[ArrayMesh] = []
static var _rock_meshes_high: Array[ArrayMesh] = []
static var _crystal_meshes_low: Array[ArrayMesh] = []
static var _crystal_meshes_high: Array[ArrayMesh] = []
static var _mat_rock_brown: ShaderMaterial
static var _mat_rock_slate: ShaderMaterial
static var _mat_rock_ice_basalt: ShaderMaterial
static var _mat_rock_obsidian_ore: ShaderMaterial
static var _mat_rock_crystal: ShaderMaterial
static var _mat_rock_bomb_green: ShaderMaterial
static var _mat_rock_bomb_gold: ShaderMaterial
static var _mat_hit_flash: ShaderMaterial
static var _mat_plasma_green_core: StandardMaterial3D
static var _mat_plasma_gold_core: StandardMaterial3D
static var _mat_black_hole_void: StandardMaterial3D
static var _mat_black_hole_singularity: ShaderMaterial
static var _mat_enemy_hull: ShaderMaterial
static var _mat_enemy_neon: StandardMaterial3D
static var _mat_boss_phantom_neon: StandardMaterial3D
static var _mat_boss_carrier_hull: ShaderMaterial
static var _mat_boss_carrier_neon: StandardMaterial3D
static var _mat_boss_omega_hull: ShaderMaterial
static var _mat_boss_omega_neon: StandardMaterial3D
static var _mat_quantum_crystal: StandardMaterial3D
static var _mat_gold_crystal: StandardMaterial3D
static var _mat_sniper_hull: ShaderMaterial
static var _mat_sniper_sight: ShaderMaterial
static var _mat_barrier_beam: ShaderMaterial
static var _mat_boost_ring: StandardMaterial3D
static var _mat_boost_portal: StandardMaterial3D
static var _orb_materials: Dictionary = {}
static var _orb_colors_map: Dictionary = {}

static var _orb_sphere_mesh: SphereMesh
static var _orb_ring_mesh: TorusMesh
static var _boost_torus_mesh: TorusMesh
static var _boost_portal_mesh: CylinderMesh
static var _boost_pylon_mesh: ArrayMesh
static var _sniper_sight_mesh: CylinderMesh
static var _barrier_pylon_mesh: ArrayMesh
static var _barrier_beam_mesh: CylinderMesh
static var _crystal_octa_mesh: ArrayMesh
static var _bh_void_mesh: SphereMesh
static var _bh_disk_mesh: QuadMesh
static var _carrier_shield_pod_mesh: ArrayMesh

const WEAPON_ORB_KINDS: Array[Kind] = [
	Kind.ORB_WEAPON_PLASMA,
	Kind.ORB_WEAPON_VULCAN,
	Kind.ORB_WEAPON_LASER,
	Kind.ORB_WEAPON_MISSILE
]


static func pick_random_weapon_orb_kind() -> Kind:
	return WEAPON_ORB_KINDS[randi() % WEAPON_ORB_KINDS.size()]


func _exit_tree() -> void:
	_boss_aux_nodes.clear()
	_boss_sight_insts.clear()
	boss_aim_points.clear()
	_barrier_pylons_cache.clear()
	_extra_hull_inst = null
	_rock_mesh_inst = null


static func set_high_detail_geometry(enabled: bool) -> void:
	high_detail_geometry = enabled


static func clear_static_caches() -> void:
	_rock_meshes_low.clear()
	_rock_meshes_high.clear()
	_crystal_meshes_low.clear()
	_crystal_meshes_high.clear()
	ProceduralShipMesh3D.clear_static_caches()
	_orb_materials.clear()
	_orb_colors_map.clear()
	_mat_rock_brown = null
	_mat_rock_slate = null
	_mat_rock_ice_basalt = null
	_mat_rock_obsidian_ore = null
	_mat_rock_crystal = null
	_mat_rock_bomb_green = null
	_mat_rock_bomb_gold = null
	_mat_hit_flash = null
	_mat_plasma_green_core = null
	_mat_plasma_gold_core = null
	_mat_black_hole_void = null
	_mat_black_hole_singularity = null
	_mat_enemy_hull = null
	_mat_enemy_neon = null
	_mat_boss_phantom_neon = null
	_mat_boss_carrier_hull = null
	_mat_boss_carrier_neon = null
	_mat_boss_omega_hull = null
	_mat_boss_omega_neon = null
	_mat_quantum_crystal = null
	_mat_gold_crystal = null
	_mat_sniper_hull = null
	_mat_sniper_sight = null
	_mat_barrier_beam = null
	_mat_boost_ring = null
	_mat_boost_portal = null
	_orb_sphere_mesh = null
	_orb_ring_mesh = null
	_boost_torus_mesh = null
	_boost_portal_mesh = null
	_boost_pylon_mesh = null
	_sniper_sight_mesh = null
	_barrier_pylon_mesh = null
	_barrier_beam_mesh = null
	_crystal_octa_mesh = null
	_bh_void_mesh = null
	_bh_disk_mesh = null
	_carrier_shield_pod_mesh = null


static func warm_up_assets() -> void:
	_ensure_shared_assets()


static func build_shader_warmup_cluster() -> Node3D:
	_ensure_shared_assets()
	var root := Node3D.new()
	var mats: Array[Material] = [
		_mat_rock_brown,
		_mat_rock_slate,
		_mat_rock_ice_basalt,
		_mat_rock_obsidian_ore,
		_mat_rock_crystal,
		_mat_rock_bomb_green,
		_mat_rock_bomb_gold,
		_mat_black_hole_singularity,
		_mat_quantum_crystal,
		_mat_gold_crystal,
		_mat_enemy_hull,
		_mat_sniper_hull,
		_mat_sniper_sight,
		_mat_barrier_beam,
		_mat_boost_ring,
		_mat_boost_portal,
		_mat_boss_carrier_hull,
		_mat_boss_omega_hull,
		_mat_hit_flash,
		FxManager3D.get_shared_fx_material(),
		FxManager3D.get_shared_smoke_material(),
		FxManager3D.get_shared_wreck_material(),
		FxManager3D.get_shared_shard_material(),
		WeaponProjectile3D.get_shared_plasma_material(),
		WeaponProjectile3D.get_shared_enemy_trail_material()
	]
	for i: int in range(mats.size()):
		var mi := MeshInstance3D.new()
		var warmup_mesh: Mesh = _bh_disk_mesh if mats[i] == _mat_black_hole_singularity else (_rock_meshes_low[0] as Mesh)
		mi.mesh = warmup_mesh
		mi.material_override = mats[i]
		mi.scale = Vector3.ONE * 0.05
		mi.position = Vector3(float(i - 5) * 0.15, 0.0, 0.0)
		root.add_child(mi)
	return root


static func _ensure_shared_assets() -> void:
	if not _rock_meshes_low.is_empty():
		return

	# Генерируем икосферные 3D-астероиды (без полюсов!):
	# Эконом/обломки = subdiv 2 (320 тр.), Высокий (МАКС) = subdiv 3 (1280 тр.) + кратеры и запечённый vertex AO
	for i: int in range(6):
		var seed_i: int = 101 + i * 73
		_rock_meshes_low.append(_generate_icosphere_asteroid_mesh(seed_i, 2, false))
		_rock_meshes_high.append(_generate_icosphere_asteroid_mesh(seed_i, 3, false))
	# Кристаллоносные астероиды с торчащими 6-гранными кристаллическими шпилями
	for j: int in range(4):
		var seed_c: int = 521 + j * 97
		_crystal_meshes_low.append(_generate_icosphere_asteroid_mesh(seed_c, 2, true))
		_crystal_meshes_high.append(_generate_icosphere_asteroid_mesh(seed_c, 3, true))

	var rock_shader := load("res://Shaders/MeteorRock3D.gdshader") as Shader

	_mat_rock_brown = ShaderMaterial.new()
	_mat_rock_brown.shader = rock_shader
	_mat_rock_brown.set_shader_parameter("base_rock_color", Color(0.32, 0.25, 0.22))
	_mat_rock_brown.set_shader_parameter("ridge_color", Color(0.64, 0.54, 0.48))
	_mat_rock_brown.set_shader_parameter("rim_color", Color(0.28, 0.80, 1.0))
	_mat_rock_brown.set_shader_parameter("crack_intensity", 0.0)
	_mat_rock_brown.set_shader_parameter("metallic_val", 0.14)
	_mat_rock_brown.set_shader_parameter("roughness_val", 0.84)

	_mat_rock_slate = ShaderMaterial.new()
	_mat_rock_slate.shader = rock_shader
	_mat_rock_slate.set_shader_parameter("base_rock_color", Color(0.22, 0.27, 0.36))
	_mat_rock_slate.set_shader_parameter("ridge_color", Color(0.52, 0.60, 0.74))
	_mat_rock_slate.set_shader_parameter("rim_color", Color(0.38, 0.86, 1.0))
	_mat_rock_slate.set_shader_parameter("crack_intensity", 0.0)
	_mat_rock_slate.set_shader_parameter("metallic_val", 0.34)
	_mat_rock_slate.set_shader_parameter("roughness_val", 0.68)

	_mat_rock_ice_basalt = ShaderMaterial.new()
	_mat_rock_ice_basalt.shader = rock_shader
	_mat_rock_ice_basalt.set_shader_parameter("base_rock_color", Color(0.14, 0.26, 0.38))
	_mat_rock_ice_basalt.set_shader_parameter("ridge_color", Color(0.72, 0.90, 1.0))
	_mat_rock_ice_basalt.set_shader_parameter("rim_color", Color(0.36, 0.96, 1.0))
	_mat_rock_ice_basalt.set_shader_parameter("crack_color", Color(0.24, 0.92, 1.0))
	_mat_rock_ice_basalt.set_shader_parameter("crack_intensity", 0.16)
	_mat_rock_ice_basalt.set_shader_parameter("metallic_val", 0.42)
	_mat_rock_ice_basalt.set_shader_parameter("roughness_val", 0.52)

	_mat_rock_obsidian_ore = ShaderMaterial.new()
	_mat_rock_obsidian_ore.shader = rock_shader
	_mat_rock_obsidian_ore.set_shader_parameter("base_rock_color", Color(0.17, 0.13, 0.19))
	_mat_rock_obsidian_ore.set_shader_parameter("ridge_color", Color(0.74, 0.52, 0.34))
	_mat_rock_obsidian_ore.set_shader_parameter("rim_color", Color(1.0, 0.48, 0.36))
	_mat_rock_obsidian_ore.set_shader_parameter("crack_color", Color(1.0, 0.42, 0.18))
	_mat_rock_obsidian_ore.set_shader_parameter("crack_intensity", 0.28)
	_mat_rock_obsidian_ore.set_shader_parameter("metallic_val", 0.56)
	_mat_rock_obsidian_ore.set_shader_parameter("roughness_val", 0.56)

	_mat_rock_crystal = ShaderMaterial.new()
	_mat_rock_crystal.shader = rock_shader
	_mat_rock_crystal.set_shader_parameter("base_rock_color", Color(0.11, 0.24, 0.42))
	_mat_rock_crystal.set_shader_parameter("ridge_color", Color(0.46, 0.94, 1.0))
	_mat_rock_crystal.set_shader_parameter("rim_color", Color(0.66, 0.42, 1.0))
	_mat_rock_crystal.set_shader_parameter("crack_color", Color(0.28, 0.98, 1.0))
	_mat_rock_crystal.set_shader_parameter("crack_intensity", 0.85)
	_mat_rock_crystal.set_shader_parameter("metallic_val", 0.48)
	_mat_rock_crystal.set_shader_parameter("roughness_val", 0.56)

	_mat_rock_bomb_green = ShaderMaterial.new()
	_mat_rock_bomb_green.shader = rock_shader
	_mat_rock_bomb_green.set_shader_parameter("base_rock_color", Color(0.14, 0.24, 0.18))
	_mat_rock_bomb_green.set_shader_parameter("ridge_color", Color(0.38, 0.54, 0.44))
	_mat_rock_bomb_green.set_shader_parameter("rim_color", Color(0.22, 1.0, 0.56))
	_mat_rock_bomb_green.set_shader_parameter("crack_color", Color(0.18, 1.0, 0.48))
	_mat_rock_bomb_green.set_shader_parameter("crack_intensity", 1.75)
	_mat_rock_bomb_green.set_shader_parameter("metallic_val", 0.22)
	_mat_rock_bomb_green.set_shader_parameter("roughness_val", 0.65)

	_mat_rock_bomb_gold = ShaderMaterial.new()
	_mat_rock_bomb_gold.shader = rock_shader
	_mat_rock_bomb_gold.set_shader_parameter("base_rock_color", Color(0.28, 0.18, 0.12))
	_mat_rock_bomb_gold.set_shader_parameter("ridge_color", Color(0.62, 0.44, 0.30))
	_mat_rock_bomb_gold.set_shader_parameter("rim_color", Color(1.0, 0.72, 0.18))
	_mat_rock_bomb_gold.set_shader_parameter("crack_color", Color(1.0, 0.62, 0.12))
	_mat_rock_bomb_gold.set_shader_parameter("crack_intensity", 1.95)
	_mat_rock_bomb_gold.set_shader_parameter("metallic_val", 0.26)
	_mat_rock_bomb_gold.set_shader_parameter("roughness_val", 0.62)

	var armor_shader := load("res://Shaders/ShipArmor3D.gdshader") as Shader
	# Энергетический импульс попадания с ярким Fresnel-контуром (вместо сплошной белой заливки «кирпичом»!)
	_mat_hit_flash = ShaderMaterial.new()
	_mat_hit_flash.shader = armor_shader
	_mat_hit_flash.set_shader_parameter("armor_color", Color(0.30, 0.44, 0.62))
	_mat_hit_flash.set_shader_parameter("rim_color", Color(0.62, 0.98, 1.0))
	_mat_hit_flash.set_shader_parameter("rim_strength", 2.15)
	_mat_hit_flash.set_shader_parameter("rim_power", 2.1)
	_mat_hit_flash.set_shader_parameter("metallic_val", 0.65)
	_mat_hit_flash.set_shader_parameter("roughness_val", 0.22)
	_mat_hit_flash.set_shader_parameter("base_emission", 0.36)

	_mat_plasma_green_core = StandardMaterial3D.new()
	_mat_plasma_green_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_plasma_green_core.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_plasma_green_core.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_plasma_green_core.albedo_color = Color(0.18, 1.0, 0.52, 0.72)

	_mat_plasma_gold_core = StandardMaterial3D.new()
	_mat_plasma_gold_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_plasma_gold_core.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_plasma_gold_core.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_plasma_gold_core.albedo_color = Color(1.0, 0.68, 0.14, 0.76)

	_mat_black_hole_void = StandardMaterial3D.new()
	_mat_black_hole_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_black_hole_void.disable_fog = true
	_mat_black_hole_void.albedo_color = Color(0.0, 0.0, 0.0, 1.0)

	_mat_black_hole_singularity = ShaderMaterial.new()
	var sing_shader := load("res://Shaders/TunnelSingularity3D.gdshader") as Shader
	_mat_black_hole_singularity.shader = sing_shader
	_mat_black_hole_singularity.render_priority = -4
	_mat_black_hole_singularity.set_shader_parameter("intensity", 1.0)
	_mat_black_hole_singularity.set_shader_parameter("quad_half_size", 8.8)
	_mat_black_hole_singularity.set_shader_parameter("billboard_mode", true)
	_mat_black_hole_singularity.set_shader_parameter("spin_speed", 2.35)
	_mat_black_hole_singularity.set_shader_parameter("equatorial_disk", 1.05)

	_orb_sphere_mesh = SphereMesh.new()
	_orb_sphere_mesh.radius = 0.52
	_orb_sphere_mesh.height = 1.04
	_orb_sphere_mesh.radial_segments = 14
	_orb_sphere_mesh.rings = 8

	_orb_ring_mesh = TorusMesh.new()
	_orb_ring_mesh.inner_radius = 0.72
	_orb_ring_mesh.outer_radius = 0.84
	_orb_ring_mesh.rings = 18
	_orb_ring_mesh.ring_segments = 8

	# Внутренняя сфера-заслонка в Z-буфере (сдвинута чуть назад z = -2.3, поэтому НЕ пересекает плоскость воронки,
	# но гарантированно блокирует свет далёких звёзд позади Чёрной дыры!)
	_bh_void_mesh = SphereMesh.new()
	_bh_void_mesh.radius = 2.05
	_bh_void_mesh.height = 4.10
	_bh_void_mesh.radial_segments = 18
	_bh_void_mesh.rings = 10

	_bh_disk_mesh = QuadMesh.new()
	_bh_disk_mesh.size = Vector2(17.6, 17.6)

	_carrier_shield_pod_mesh = _generate_faceted_prism_pod_mesh(0.52, 1.38, 0.32)
	_boost_pylon_mesh = _generate_faceted_prism_pod_mesh(0.42, 0.64, 0.54)
	_barrier_pylon_mesh = _generate_faceted_prism_pod_mesh(0.62, 1.05, 0.78)

	_mat_enemy_hull = ShaderMaterial.new()
	_mat_enemy_hull.shader = armor_shader
	_mat_enemy_hull.set_shader_parameter("armor_color", Color(0.20, 0.08, 0.17))
	_mat_enemy_hull.set_shader_parameter("rim_color", Color(1.0, 0.26, 0.52))
	_mat_enemy_hull.set_shader_parameter("rim_strength", 0.85)
	_mat_enemy_hull.set_shader_parameter("metallic_val", 0.82)
	_mat_enemy_hull.set_shader_parameter("roughness_val", 0.25)

	_mat_enemy_neon = StandardMaterial3D.new()
	_mat_enemy_neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_enemy_neon.albedo_color = Color(1.0, 0.22, 0.45)

	_mat_boss_phantom_neon = StandardMaterial3D.new()
	_mat_boss_phantom_neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_boss_phantom_neon.albedo_color = Color(0.74, 0.28, 1.0)

	_mat_boss_carrier_hull = ShaderMaterial.new()
	_mat_boss_carrier_hull.shader = armor_shader
	_mat_boss_carrier_hull.set_shader_parameter("armor_color", Color(0.09, 0.24, 0.20))
	_mat_boss_carrier_hull.set_shader_parameter("rim_color", Color(0.24, 1.0, 0.68))
	_mat_boss_carrier_hull.set_shader_parameter("rim_strength", 0.88)
	_mat_boss_carrier_hull.set_shader_parameter("metallic_val", 0.80)
	_mat_boss_carrier_hull.set_shader_parameter("roughness_val", 0.25)

	_mat_boss_carrier_neon = StandardMaterial3D.new()
	_mat_boss_carrier_neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_boss_carrier_neon.albedo_color = Color(0.22, 1.0, 0.64)

	_mat_boss_omega_hull = ShaderMaterial.new()
	_mat_boss_omega_hull.shader = armor_shader
	_mat_boss_omega_hull.set_shader_parameter("armor_color", Color(0.26, 0.16, 0.09))
	_mat_boss_omega_hull.set_shader_parameter("rim_color", Color(1.0, 0.78, 0.24))
	_mat_boss_omega_hull.set_shader_parameter("rim_strength", 0.92)
	_mat_boss_omega_hull.set_shader_parameter("metallic_val", 0.88)
	_mat_boss_omega_hull.set_shader_parameter("roughness_val", 0.20)

	_mat_boss_omega_neon = StandardMaterial3D.new()
	_mat_boss_omega_neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_boss_omega_neon.albedo_color = Color(1.0, 0.78, 0.22)

	_crystal_octa_mesh = _generate_octahedron_crystal_mesh()

	_mat_quantum_crystal = StandardMaterial3D.new()
	_mat_quantum_crystal.albedo_color = Color(0.24, 0.94, 1.0, 0.95)
	_mat_quantum_crystal.metallic = 0.75
	_mat_quantum_crystal.roughness = 0.14
	_mat_quantum_crystal.emission_enabled = true
	_mat_quantum_crystal.emission = Color(0.32, 0.88, 1.0)
	_mat_quantum_crystal.emission_energy_multiplier = 1.65

	_mat_gold_crystal = StandardMaterial3D.new()
	_mat_gold_crystal.albedo_color = Color(1.0, 0.84, 0.22, 0.98)
	_mat_gold_crystal.metallic = 0.85
	_mat_gold_crystal.roughness = 0.12
	_mat_gold_crystal.emission_enabled = true
	_mat_gold_crystal.emission = Color(1.0, 0.72, 0.16)
	_mat_gold_crystal.emission_energy_multiplier = 2.05

	_mat_sniper_hull = ShaderMaterial.new()
	_mat_sniper_hull.shader = armor_shader
	_mat_sniper_hull.set_shader_parameter("armor_color", Color(0.18, 0.08, 0.30))
	_mat_sniper_hull.set_shader_parameter("rim_color", Color(0.86, 0.32, 1.0))
	_mat_sniper_hull.set_shader_parameter("rim_strength", 0.90)
	_mat_sniper_hull.set_shader_parameter("metallic_val", 0.86)
	_mat_sniper_hull.set_shader_parameter("roughness_val", 0.20)

	_mat_sniper_sight = ShaderMaterial.new()
	var beam_shader := load("res://Shaders/LaserBeam3D.gdshader") as Shader
	_mat_sniper_sight.shader = beam_shader
	_mat_sniper_sight.set_shader_parameter("beam_color", Color(1.0, 0.16, 0.48, 0.84))
	_mat_sniper_sight.set_shader_parameter("core_power", 4.2)
	_mat_sniper_sight.set_shader_parameter("pulse_speed", 16.0)

	_mat_barrier_beam = ShaderMaterial.new()
	_mat_barrier_beam.shader = beam_shader
	_mat_barrier_beam.set_shader_parameter("beam_color", Color(1.0, 0.26, 0.44, 0.96))
	_mat_barrier_beam.set_shader_parameter("core_power", 3.2)
	_mat_barrier_beam.set_shader_parameter("pulse_speed", 22.0)

	_mat_boost_ring = StandardMaterial3D.new()
	_mat_boost_ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_boost_ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_boost_ring.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_boost_ring.albedo_color = Color(0.24, 1.0, 0.78, 0.82)

	_mat_boost_portal = StandardMaterial3D.new()
	_mat_boost_portal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_boost_portal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_boost_portal.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_boost_portal.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_boost_portal.albedo_color = Color(0.20, 0.96, 0.84, 0.11)

	_boost_torus_mesh = TorusMesh.new()
	_boost_torus_mesh.inner_radius = 2.85
	_boost_torus_mesh.outer_radius = 3.18
	_boost_torus_mesh.rings = 28
	_boost_torus_mesh.ring_segments = 10

	_boost_portal_mesh = CylinderMesh.new()
	_boost_portal_mesh.top_radius = 2.82
	_boost_portal_mesh.bottom_radius = 2.82
	_boost_portal_mesh.height = 0.04
	_boost_portal_mesh.radial_segments = 24

	_sniper_sight_mesh = CylinderMesh.new()
	_sniper_sight_mesh.top_radius = 0.08
	_sniper_sight_mesh.bottom_radius = 0.08
	_sniper_sight_mesh.height = 1.0
	_sniper_sight_mesh.radial_segments = 8
	_sniper_sight_mesh.cap_top = false
	_sniper_sight_mesh.cap_bottom = false

	_barrier_beam_mesh = CylinderMesh.new()
	_barrier_beam_mesh.top_radius = 0.34
	_barrier_beam_mesh.bottom_radius = 0.34
	_barrier_beam_mesh.height = 1.0
	_barrier_beam_mesh.radial_segments = 10
	_barrier_beam_mesh.cap_top = false
	_barrier_beam_mesh.cap_bottom = false

	_orb_colors_map = {
		Kind.ORB_ENERGY: Color(0.20, 0.92, 1.0, 0.95),
		Kind.ORB_HYPER_CORE: Color(0.95, 0.25, 1.0, 0.98),
		Kind.ORB_SHIELD: Color(0.20, 1.0, 0.65, 0.98),
		Kind.ORB_WEAPON_PLASMA: Color(0.28, 1.0, 0.45, 0.98),
		Kind.ORB_WEAPON_VULCAN: Color(1.0, 0.84, 0.22, 0.98),
		Kind.ORB_WEAPON_LASER: Color(0.25, 0.96, 1.0, 0.98),
		Kind.ORB_WEAPON_MISSILE: Color(1.0, 0.36, 0.28, 0.98),
		Kind.ORB_QUANTUM_CRYSTAL: Color(0.36, 0.96, 1.0, 0.98)
	}
	_orb_materials.clear()
	for k: Kind in _orb_colors_map.keys():
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var oc: Color = _orb_colors_map[k]
		m.albedo_color = Color(oc.r, oc.g, oc.b, 0.68)
		_orb_materials[k] = m


static func _generate_octahedron_crystal_mesh() -> ArrayMesh:
	var top := Vector3(0.0, 0.88, 0.0)
	var bot := Vector3(0.0, -0.88, 0.0)
	var ring: Array[Vector3] = [
		Vector3(0.56, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.56),
		Vector3(-0.56, 0.0, 0.0),
		Vector3(0.0, 0.0, -0.56)
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(4):
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % 4]
		var n_top: Vector3 = (b - top).cross(a - top).normalized()
		st.set_normal(n_top)
		st.add_vertex(top)
		st.set_normal(n_top)
		st.add_vertex(a)
		st.set_normal(n_top)
		st.add_vertex(b)

		var n_bot: Vector3 = (a - bot).cross(b - bot).normalized()
		st.set_normal(n_bot)
		st.add_vertex(bot)
		st.set_normal(n_bot)
		st.add_vertex(b)
		st.set_normal(n_bot)
		st.add_vertex(a)
	return st.commit()


static func _generate_faceted_prism_pod_mesh(rx: float, ry: float, rz: float) -> ArrayMesh:
	# Гранёный 6-угольный sci-fi броне-модуль со скошенными вершинами (для пилонов барьеров, колец и щитов Босса)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0.0, ry, 0.0)
	var bot := Vector3(0.0, -ry, 0.0)
	var waist_hi: Array[Vector3] = []
	var waist_lo: Array[Vector3] = []
	var sides: int = 6
	for i: int in range(sides):
		var a: float = float(i) * TAU / float(sides)
		var px: float = cos(a) * rx
		var pz: float = sin(a) * rz
		waist_hi.append(Vector3(px, ry * 0.46, pz))
		waist_lo.append(Vector3(px, -ry * 0.46, pz))
	var c_white := Color.WHITE
	for i: int in range(sides):
		var j: int = (i + 1) % sides
		_add_outward_tri(st, top, waist_hi[i], waist_hi[j], c_white, c_white, c_white, Vector3.ZERO)
		_add_outward_tri(st, waist_hi[i], waist_lo[i], waist_hi[j], c_white, c_white, c_white, Vector3.ZERO)
		_add_outward_tri(st, waist_hi[j], waist_lo[i], waist_lo[j], c_white, c_white, c_white, Vector3.ZERO)
		_add_outward_tri(st, bot, waist_lo[j], waist_lo[i], c_white, c_white, c_white, Vector3.ZERO)
	return st.commit()


static func _add_outward_tri(
	st: SurfaceTool,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	c0: Color,
	c1: Color,
	c2: Color,
	center_ref: Vector3
) -> void:
	# В Godot 4 лицевая грань имеет CW-обход (внешняя нормаль = (v2 - v0) x (v1 - v0))
	var n: Vector3 = (v2 - v0).cross(v1 - v0)
	var tri_center: Vector3 = (v0 + v1 + v2) * (1.0 / 3.0)
	if n.dot(tri_center - center_ref) < 0.0:
		var tmp_v: Vector3 = v1
		v1 = v2
		v2 = tmp_v
		var tmp_c: Color = c1
		c1 = c2
		c2 = tmp_c
		n = -n
	var n_len: float = n.length()
	if n_len < 0.00001:
		return
	n /= n_len
	st.set_normal(n)
	st.set_color(c0)
	st.add_vertex(v0)
	st.set_normal(n)
	st.set_color(c1)
	st.add_vertex(v1)
	st.set_normal(n)
	st.set_color(c2)
	st.add_vertex(v2)


static func _build_unit_icosphere_tris(subdivisions: int) -> Array[Vector3]:
	var t: float = (1.0 + sqrt(5.0)) * 0.5
	var base_verts: Array[Vector3] = [
		Vector3(-1.0, t, 0.0).normalized(),
		Vector3(1.0, t, 0.0).normalized(),
		Vector3(-1.0, -t, 0.0).normalized(),
		Vector3(1.0, -t, 0.0).normalized(),
		Vector3(0.0, -1.0, t).normalized(),
		Vector3(0.0, 1.0, t).normalized(),
		Vector3(0.0, -1.0, -t).normalized(),
		Vector3(0.0, 1.0, -t).normalized(),
		Vector3(t, 0.0, -1.0).normalized(),
		Vector3(t, 0.0, 1.0).normalized(),
		Vector3(-t, 0.0, -1.0).normalized(),
		Vector3(-t, 0.0, 1.0).normalized()
	]
	var face_idx: Array[int] = [
		0, 11, 5,  0, 5, 1,   0, 1, 7,   0, 7, 10,  0, 10, 11,
		1, 5, 9,   5, 11, 4,  11, 10, 2, 10, 7, 6,  7, 1, 8,
		3, 9, 4,   3, 4, 2,   3, 2, 6,   3, 6, 8,   3, 8, 9,
		4, 9, 5,   2, 4, 11,  6, 2, 10,  8, 6, 7,   9, 8, 1
	]
	var tris: Array[Vector3] = []
	tris.resize(face_idx.size())
	for i: int in range(face_idx.size()):
		tris[i] = base_verts[face_idx[i]]

	for _s: int in range(subdivisions):
		var next_tris: Array[Vector3] = []
		next_tris.resize(tris.size() * 4)
		var out_i: int = 0
		for i: int in range(0, tris.size(), 3):
			var a: Vector3 = tris[i]
			var b: Vector3 = tris[i + 1]
			var c: Vector3 = tris[i + 2]
			var ab: Vector3 = (a + b).normalized()
			var bc: Vector3 = (b + c).normalized()
			var ca: Vector3 = (c + a).normalized()
			next_tris[out_i] = a;  next_tris[out_i + 1] = ab; next_tris[out_i + 2] = ca
			next_tris[out_i + 3] = b;  next_tris[out_i + 4] = bc; next_tris[out_i + 5] = ab
			next_tris[out_i + 6] = c;  next_tris[out_i + 7] = ca; next_tris[out_i + 8] = bc
			next_tris[out_i + 9] = ab; next_tris[out_i + 10] = bc; next_tris[out_i + 11] = ca
			out_i += 12
		tris = next_tris
	return tris


static func _append_crystal_spire(
	st: SurfaceTool,
	base_dir: Vector3,
	base_radius: float,
	shaft_len: float,
	tip_len: float,
	rng: RandomNumberGenerator
) -> void:
	var axis: Vector3 = base_dir.normalized()
	var ref_up: Vector3 = Vector3.UP if absf(axis.y) < 0.85 else Vector3.RIGHT
	var tangent: Vector3 = axis.cross(ref_up).normalized()
	var bitangent: Vector3 = axis.cross(tangent).normalized()

	var root_center: Vector3 = axis * 0.62
	var shoulder_center: Vector3 = axis * (0.86 + shaft_len)
	var tip_pos: Vector3 = axis * (0.86 + shaft_len + tip_len)
	var spire_center: Vector3 = (root_center + tip_pos) * 0.5

	var sides: int = 6
	var rot_off: float = rng.randf_range(0.0, TAU)
	var root_ring: Array[Vector3] = []
	var top_ring: Array[Vector3] = []
	for i: int in range(sides):
		var a: float = rot_off + float(i) * (TAU / float(sides))
		var radial: Vector3 = tangent * cos(a) + bitangent * sin(a)
		root_ring.append(root_center + radial * (base_radius * 1.12))
		top_ring.append(shoulder_center + radial * (base_radius * 0.78))

	var col_root := Color(0.46, 1.0, 0.25, 1.0)
	var col_mid := Color(0.92, 1.0, 0.0, 1.0)
	var col_tip := Color(1.0, 1.0, 0.0, 1.0)

	for i: int in range(sides):
		var j: int = (i + 1) % sides
		var r0: Vector3 = root_ring[i]
		var r1: Vector3 = root_ring[j]
		var t0: Vector3 = top_ring[i]
		var t1: Vector3 = top_ring[j]
		_add_outward_tri(st, r0, r1, t0, col_root, col_root, col_mid, spire_center)
		_add_outward_tri(st, r1, t1, t0, col_root, col_mid, col_mid, spire_center)
		_add_outward_tri(st, t0, t1, tip_pos, col_mid, col_mid, col_tip, spire_center)


static func _generate_icosphere_asteroid_mesh(seed_val: int, subdivisions: int, with_crystal_spires: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.88
	noise.fractal_octaves = 3

	var ridge_noise := FastNoiseLite.new()
	ridge_noise.seed = seed_val + 409
	ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	ridge_noise.frequency = 1.65
	ridge_noise.fractal_octaves = 2

	# Детерминированные ударные кратеры с параболической чашей и приподнятым валом выброса
	var crater_count: int = 7 if subdivisions >= 3 else 5
	var crater_dirs: Array[Vector3] = []
	var crater_rads: Array[float] = []
	var crater_depths: Array[float] = []
	var crater_rims: Array[float] = []
	for _c: int in range(crater_count):
		var c_dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		if c_dir.length_squared() < 0.001:
			c_dir = Vector3.UP
		crater_dirs.append(c_dir.normalized())
		crater_rads.append(rng.randf_range(0.28, 0.56))
		crater_depths.append(rng.randf_range(0.12, 0.23))
		crater_rims.append(rng.randf_range(0.045, 0.088))

	# Индивидуальная асимметрия глыбы для каждого сида
	var stretch := Vector3(
		rng.randf_range(0.92, 1.15),
		rng.randf_range(0.80, 0.98),
		rng.randf_range(0.90, 1.14)
	)

	var unit_tris: Array[Vector3] = _build_unit_icosphere_tris(subdivisions)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i: int in range(0, unit_tris.size(), 3):
		var pts: Array[Vector3] = []
		var cols: Array[Color] = []
		pts.resize(3)
		cols.resize(3)
		for k: int in range(3):
			var dir: Vector3 = unit_tris[i + k]
			var n_macro: float = noise.get_noise_3dv(dir * 1.25)
			var n_ridge: float = 1.0 - absf(ridge_noise.get_noise_3dv(dir * 2.15))
			var n_fine: float = noise.get_noise_3dv(dir * 4.1)

			var disp: float = 1.0 + n_macro * 0.21 + (n_ridge - 0.55) * 0.14 + n_fine * 0.04
			var ao: float = clampf(0.84 + n_macro * 0.16 + (n_ridge - 0.5) * 0.14, 0.55, 1.0)
			var crevice: float = clampf((0.55 - n_ridge) * 1.1, 0.0, 1.0)

			for c_idx: int in range(crater_count):
				var chord: float = dir.distance_to(crater_dirs[c_idx])
				var x: float = chord / crater_rads[c_idx]
				if x < 1.0:
					var bowl: float = 1.0 - x * x
					disp -= crater_depths[c_idx] * bowl
					ao -= bowl * 0.42
					crevice = maxf(crevice, bowl * 0.92)
				if x >= 0.72 and x < 1.52:
					var rim_t: float = exp(-pow((x - 1.04) / 0.21, 2.0))
					disp += crater_rims[c_idx] * rim_t
					ao += rim_t * 0.11

			pts[k] = dir * maxf(0.62, disp) * stretch
			cols[k] = Color(clampf(ao, 0.36, 1.0), 0.0, clampf(crevice, 0.0, 1.0), 1.0)

		_add_outward_tri(st, pts[0], pts[1], pts[2], cols[0], cols[1], cols[2], Vector3.ZERO)

	if with_crystal_spires:
		var spire_count: int = 9 if subdivisions >= 3 else 7
		var golden_angle: float = PI * (3.0 - sqrt(5.0))
		for s_i: int in range(spire_count):
			var y: float = 1.0 - (float(s_i) + 0.5) / float(spire_count) * 2.0
			var r_ring: float = sqrt(maxf(0.0, 1.0 - y * y))
			var theta: float = golden_angle * float(s_i) + rng.randf_range(-0.35, 0.35)
			var s_dir := Vector3(cos(theta) * r_ring, y, sin(theta) * r_ring).normalized()
			var base_r: float = rng.randf_range(0.15, 0.24)
			var shaft_l: float = rng.randf_range(0.24, 0.46)
			var tip_l: float = rng.randf_range(0.16, 0.28)
			_append_crystal_spire(st, s_dir, base_r, shaft_l, tip_l, rng)

	return st.commit()


static func get_shared_rock_mesh(idx: int) -> ArrayMesh:
	_ensure_shared_assets()
	return _rock_meshes_low[posmod(idx, _rock_meshes_low.size())]


func setup_entity(
	p_kind: Kind,
	start_pos: Vector3,
	forward_vel_z: float,
	scale_radius: float = 1.6,
	wave_num: int = 1,
	override_boss_index: int = -1
) -> void:
	_ensure_shared_assets()
	kind = p_kind
	is_boss_minion = false
	sniper_aim_pos = Vector3.ZERO
	_boss_warp_timer = 0.0
	position = start_pos
	radius = scale_radius
	velocity = Vector3(randf_range(-0.62, 0.62), randf_range(-0.46, 0.46), forward_vel_z)
	rot_speed = Vector3(
		randf_range(-1.4, 1.4),
		randf_range(-1.8, 1.8),
		randf_range(-1.2, 1.2)
	)

	_visual_root = Node3D.new()
	add_child(_visual_root)
	_spawn_fade_timer = 0.0
	if p_kind != Kind.ENEMY_BOSS_3D and start_pos.z <= -115.0:
		_spawn_fade_timer = SPAWN_FADE_DURATION
		_visual_root.scale = Vector3.ONE * 0.16

	# Плавная воздушная кривая прочности: на ранних волнах обычные камни разлетаются с 1 залпа спаренной плазмы,
	# до 18-й волны мягкий рост +9%/волна, далее +4.5%/волна под прокачку и Оверклок
	var w_delta: int = maxi(0, wave_num - 1)
	var hp_wave_mult: float = 1.0 + float(mini(w_delta, 17)) * 0.09 + float(maxi(0, w_delta - 17)) * 0.045

	match kind:
		Kind.METEOR_ROCK:
			max_hp = (14.0 + radius * 13.0) * hp_wave_mult
			hp = max_hp
			score_value = int(round(35.0 + radius * 25.0))
			_build_meteor_visual(0)
		Kind.METEOR_PLASMA_GREEN:
			max_hp = (22.0 + radius * 14.0) * hp_wave_mult
			hp = max_hp
			score_value = 140
			_build_meteor_visual(1)
		Kind.METEOR_PLASMA_GOLD:
			max_hp = (30.0 + radius * 16.0) * hp_wave_mult
			hp = max_hp
			score_value = 210
			_build_meteor_visual(2)
		Kind.METEOR_CRYSTAL:
			max_hp = (26.0 + radius * 15.0) * hp_wave_mult
			hp = max_hp
			score_value = 180
			_build_meteor_visual(3)
		Kind.BLACK_HOLE_PORTAL:
			radius = 4.6
			velocity = Vector3(0.0, 0.0, forward_vel_z * 0.78)
			score_value = 500
			_build_black_hole_visual()
		Kind.ENEMY_INTERCEPTOR:
			radius = 1.55
			max_hp = 42.0 * hp_wave_mult
			hp = max_hp
			score_value = 190
			spawn_origin_xy = Vector2(start_pos.x, start_pos.y)
			velocity = Vector3(0.0, 0.0, forward_vel_z * 0.76)
			fire_interval = maxf(1.05, 1.90 - float(wave_num) * 0.05)
			fire_cooldown = randf_range(0.70, 1.25)
			_build_interceptor_visual()
		Kind.ENEMY_SNIPER_3D:
			radius = 1.68
			max_hp = 56.0 * hp_wave_mult
			hp = max_hp
			score_value = 280
			spawn_origin_xy = Vector2(start_pos.x, start_pos.y)
			velocity = Vector3(0.0, 0.0, forward_vel_z * 0.84)
			fire_interval = maxf(1.65, 2.35 - float(wave_num) * 0.045)
			fire_cooldown = 1.45
			_build_sniper_visual()
		Kind.BOOST_RING_3D:
			radius = 3.15
			velocity = Vector3(0.0, 0.0, forward_vel_z * 0.96)
			score_value = 180
			_build_boost_ring_visual()
		Kind.LASER_BARRIER_GATE:
			barrier_half_span = clampf(scale_radius, 2.55, 3.55)
			radius = barrier_half_span
			max_hp = 36.0 * hp_wave_mult
			hp = max_hp
			score_value = 240
			velocity = Vector3(0.0, 0.0, forward_vel_z * 0.94)
			var angle_presets: Array[float] = [0.0, 0.56, -0.56, PI * 0.5]
			barrier_angle = angle_presets[randi() % angle_presets.size()]
			barrier_rot_vel = (0.44 if randi() % 2 == 0 else -0.44) if (wave_num >= 6 and randf() < 0.36) else 0.0
			_build_laser_barrier_visual()
		Kind.ENEMY_BOSS_3D:
			var boss_idx: int = override_boss_index if override_boss_index >= 0 else maxi(0, floori(float(wave_num) / 3.0) - 1)
			boss_tier = 1 + floori(float(boss_idx) / 4.0)
			var arch_idx: int = posmod(boss_idx, 4)
			# Босс чувствуется настоящим флагманом: защищён варп-щитом на выходе из гиперпространства,
			# успевает раскрыть все фазы атаки и перейти в Фазу Ярости соразмерно росту DPS игрока!
			var w_clamped: float = float(mini(wave_num, 24))
			var w_extra: float = float(maxi(0, wave_num - 24))
			var base_boss_hp: float = 2350.0 + w_clamped * 640.0 + w_clamped * w_clamped * 24.0 + w_extra * 1220.0
			var tier_fire_mult: float = pow(0.91, float(mini(boss_tier - 1, 5)))
			var tier_suffix: String = ""
			if boss_tier == 2:
				tier_suffix = " MK-II"
			elif boss_tier == 3:
				tier_suffix = " MK-III"
			elif boss_tier == 4:
				tier_suffix = " MK-IV"
			elif boss_tier >= 5:
				tier_suffix = " MK-%d" % boss_tier
			spawn_origin_xy = Vector2(0.0, 1.2)
			velocity = Vector3(0.0, 0.0, forward_vel_z * 0.85)
			score_value = 1200 + (boss_tier - 1) * 450
			if arch_idx == 1:
				boss_archetype = BossArchetype.PHANTOM_SNIPER
				radius = 3.55
				max_hp = base_boss_hp * 0.95
				boss_title = "ПРИЗРАК «ФАНТОМ-СНАЙПЕР»" + tier_suffix
				fire_interval = maxf(1.05, 1.65 * tier_fire_mult)
				fire_cooldown = 0.85
				_boss_dash_target = Vector2(3.6, 1.2)
				_boss_dash_timer = 1.4
			elif arch_idx == 2:
				boss_archetype = BossArchetype.SWARM_CARRIER
				radius = 4.05
				max_hp = base_boss_hp * 1.12
				boss_title = "АВИАНОСЕЦ «РОЙ-МАТКА»" + tier_suffix
				fire_interval = maxf(0.95, 1.48 * tier_fire_mult)
				fire_cooldown = 0.80
			elif arch_idx == 3:
				boss_archetype = BossArchetype.OMEGA_DREADNOUGHT
				radius = 4.15
				max_hp = base_boss_hp * 1.18
				boss_title = "ДРЕДНОУТ «ЯДРО ОМЕГА-3D»" + tier_suffix
				fire_interval = maxf(0.80, 1.18 * tier_fire_mult)
				fire_cooldown = 0.72
			else:
				boss_archetype = BossArchetype.TITAN_CRUISER
				radius = 3.85
				max_hp = base_boss_hp
				boss_title = "КРЕЙСЕР «ТИТАН-3D»" + tier_suffix
				fire_interval = maxf(0.84, 1.28 * tier_fire_mult)
				fire_cooldown = 0.75
			hp = max_hp
			_boss_warp_timer = BOSS_WARP_DURATION
			_build_boss_3d_visual()
			_visual_root.scale = Vector3(0.42, 0.42, 3.35)
		Kind.ORB_QUANTUM_CRYSTAL:
			radius = 1.0
			velocity = Vector3(randf_range(-2.2, 2.2), randf_range(-1.6, 1.6), forward_vel_z * 0.9)
			score_value = 60
			_build_quantum_crystal_visual()
		_:
			radius = 1.15
			velocity = Vector3(0.0, 0.0, forward_vel_z * 0.88)
			score_value = 90
			_build_orb_visual()


func _build_meteor_visual(variant_type: int) -> void:
	_rock_mesh_inst = MeshInstance3D.new()
	if variant_type == 3:
		var c_pool: Array[ArrayMesh] = _crystal_meshes_high if high_detail_geometry else _crystal_meshes_low
		_rock_mesh_inst.mesh = c_pool[randi() % c_pool.size()]
	else:
		var r_pool: Array[ArrayMesh] = _rock_meshes_high if high_detail_geometry else _rock_meshes_low
		_rock_mesh_inst.mesh = r_pool[randi() % r_pool.size()]
	_rock_mesh_inst.scale = Vector3.ONE * radius

	if variant_type == 1:
		_base_rock_mat = _mat_rock_bomb_green
	elif variant_type == 2:
		_base_rock_mat = _mat_rock_bomb_gold
	elif variant_type == 3:
		_base_rock_mat = _mat_rock_crystal
	else:
		# Привязка пород астероидов к текущему сектору космоса (ледяной базальт, сланец, бурый хондрит, обсидиановая руда)
		var sec: int = posmod(current_sector_index, 4)
		var pick: int = randi() % 3
		if sec == 0:
			_base_rock_mat = _mat_rock_ice_basalt if pick < 2 else _mat_rock_slate
		elif sec == 1:
			_base_rock_mat = _mat_rock_slate if pick == 0 else (_mat_rock_ice_basalt if pick == 1 else _mat_rock_brown)
		elif sec == 2:
			_base_rock_mat = _mat_rock_obsidian_ore if pick < 2 else _mat_rock_brown
		else:
			_base_rock_mat = _mat_rock_obsidian_ore if pick == 0 else (_mat_rock_brown if pick == 1 else _mat_rock_ice_basalt)

	_rock_mesh_inst.material_override = _base_rock_mat
	_visual_root.add_child(_rock_mesh_inst)

	# Если это нестабильный плазменный метеорит-бомба, добавляем орбитальное плазменное кольцо вокруг раскалённой породы
	if variant_type == 1 or variant_type == 2:
		var core_mat: StandardMaterial3D = _mat_plasma_green_core if variant_type == 1 else _mat_plasma_gold_core
		_ring_inst = _add_mesh_part(_visual_root, _orb_ring_mesh, core_mat, Vector3.ZERO, Vector3.ONE * (radius * 1.52), Vector3(68.0, 18.0, 0.0))


func _add_mesh_part(
	parent: Node3D,
	mesh_res: Mesh,
	mat_res: Material,
	pos: Vector3 = Vector3.ZERO,
	scale_v: Vector3 = Vector3.ONE,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh_res
	mi.material_override = mat_res
	if pos != Vector3.ZERO:
		mi.position = pos
	if scale_v != Vector3.ONE:
		mi.scale = scale_v
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_volumetric_plasma_sphere(parent: Node3D, col: Color, pos: Vector3, scale_v: Vector3, sharpness: float = 4.2) -> MeshInstance3D:
	var mi: MeshInstance3D = _add_mesh_part(parent, _orb_sphere_mesh, WeaponProjectile3D.get_shared_plasma_material(), pos, scale_v)
	mi.set_instance_shader_parameter("plasma_color", col)
	mi.set_instance_shader_parameter("core_sharpness", sharpness)
	return mi


func _build_orb_visual() -> void:
	var orb_col: Color = _orb_colors_map.get(kind, Color(0.20, 0.92, 1.0, 0.95))
	var mat_orb: StandardMaterial3D = _orb_materials.get(kind, _orb_materials.get(Kind.ORB_ENERGY)) as StandardMaterial3D
	_plasma_core_inst = _add_volumetric_plasma_sphere(_visual_root, orb_col, Vector3.ZERO, Vector3.ONE * 1.22, 4.2)
	_ring_inst = _add_mesh_part(_visual_root, _orb_ring_mesh, mat_orb, Vector3.ZERO, Vector3.ONE * 1.22, Vector3(68.0, 0.0, 0.0))


func _build_quantum_crystal_visual() -> void:
	_plasma_core_inst = _add_mesh_part(_visual_root, _crystal_octa_mesh, _mat_quantum_crystal, Vector3.ZERO, Vector3.ONE * 0.95)
	_add_volumetric_plasma_sphere(_visual_root, Color(0.45, 0.55, 1.0, 0.62), Vector3.ZERO, Vector3.ONE * 1.18, 2.8)


func set_crystal_tier(val: int) -> void:
	crystal_value = maxi(1, val)
	if kind == Kind.ORB_QUANTUM_CRYSTAL and _plasma_core_inst != null:
		if crystal_value >= 2:
			_plasma_core_inst.material_override = _mat_gold_crystal
			_plasma_core_inst.scale = Vector3.ONE * 1.26
		else:
			_plasma_core_inst.material_override = _mat_quantum_crystal
			_plasma_core_inst.scale = Vector3.ONE * 0.95


func _build_boost_ring_visual() -> void:
	_ring_inst = _add_mesh_part(_visual_root, _boost_torus_mesh, _mat_boost_ring, Vector3.ZERO, Vector3.ONE, Vector3(90.0, 0.0, 0.0))
	_add_mesh_part(_visual_root, _boost_torus_mesh, _mat_gold_crystal, Vector3.ZERO, Vector3.ONE * 0.88, Vector3(90.0, 0.0, 0.0))
	_add_mesh_part(_visual_root, _boost_portal_mesh, _mat_boost_portal, Vector3.ZERO, Vector3.ONE, Vector3(90.0, 0.0, 0.0))
	# 4 гранёных sci-fi пилона-генератора по периметру Кольца Ускорения
	for p_i: int in range(4):
		var ang: float = float(p_i) * (PI * 0.5) + PI * 0.25
		var p_pos := Vector3(cos(ang) * 3.16, sin(ang) * 3.16, 0.0)
		var pylon: MeshInstance3D = _add_mesh_part(_visual_root, _boost_pylon_mesh, _mat_sniper_hull, p_pos)
		pylon.rotation.z = ang + PI * 0.5
		var tip_pos := Vector3(cos(ang) * 2.66, sin(ang) * 2.66, 0.0)
		_add_mesh_part(_visual_root, _crystal_octa_mesh, _mat_quantum_crystal, tip_pos, Vector3.ONE * 0.28, Vector3(0.0, 0.0, rad_to_deg(ang)))


func _build_laser_barrier_visual() -> void:
	_base_rock_mat = _mat_boss_omega_hull
	_visual_root.rotation.z = barrier_angle
	# Два бронированных 3D пилона-излучателя по краям и мощный плазменный луч-стенка между ними
	for s_i: int in range(2):
		var side_s: float = -1.0 if s_i == 0 else 1.0
		var p_pos := Vector3(side_s * barrier_half_span, 0.0, 0.0)
		var pylon_mi: MeshInstance3D = _add_mesh_part(_visual_root, _barrier_pylon_mesh, _mat_boss_omega_hull, p_pos, Vector3.ONE, Vector3(0.0, 0.0, side_s * 90.0))
		if s_i == 0:
			_rock_mesh_inst = pylon_mi
		else:
			_extra_hull_inst = pylon_mi
		_add_mesh_part(_visual_root, _orb_ring_mesh, _mat_enemy_neon, Vector3(side_s * (barrier_half_span - 0.35), 0.0, 0.0), Vector3.ONE * 0.78, Vector3(0.0, 0.0, 90.0))
		_add_volumetric_plasma_sphere(_visual_root, Color(1.0, 0.30, 0.46, 0.95), Vector3(side_s * (barrier_half_span - 0.42), 0.0, 0.0), Vector3.ONE * 0.85, 4.0)

	var beam_len: float = maxf(1.2, (barrier_half_span - 0.36) * 2.0)
	_ring_inst = _add_mesh_part(_visual_root, _barrier_beam_mesh, _mat_barrier_beam, Vector3.ZERO, Vector3(1.15, beam_len, 1.15), Vector3(0.0, 0.0, 90.0))


func _build_sniper_visual() -> void:
	_base_rock_mat = _mat_sniper_hull
	var meshes: Dictionary = ProceduralShipMesh3D.get_sniper_meshes()
	_rock_mesh_inst = _add_mesh_part(_visual_root, meshes["hull"] as ArrayMesh, _mat_sniper_hull)
	_add_mesh_part(_visual_root, meshes["neon"] as ArrayMesh, _mat_boss_phantom_neon)
	_add_mesh_part(_visual_root, _orb_ring_mesh, _mat_enemy_neon, Vector3.ZERO, Vector3.ONE * 1.45, Vector3(90.0, 0.0, 0.0))
	_plasma_core_inst = _add_volumetric_plasma_sphere(_visual_root, Color(0.92, 0.28, 1.0, 0.95), Vector3(0.0, 0.14, 0.45), Vector3.ONE * 1.05, 4.4)
	_add_volumetric_plasma_sphere(_visual_root, Color(0.84, 0.28, 1.0, 0.88), Vector3(0.0, 0.0, -1.25), Vector3(0.58, 0.50, 1.25), 3.8)

	# Луч лазерного целеуказателя Снайпера (ориентируется в мировых координатах на глайдера)
	_sniper_sight_inst = _add_mesh_part(self, _sniper_sight_mesh, _mat_sniper_sight)
	_sniper_sight_inst.visible = false


func _build_black_hole_visual() -> void:
	# 1. Сфера-заслонка позади плоскости вихря (z = -2.35) блокирует свет фоновых звёзд сквозь бездну без единого шва!
	# 2. Единая глубинная воронка сингулярности с гравитационным линзированием, экваториальным диском и затуханием света за горизонтом!
	_add_mesh_part(_visual_root, _bh_void_mesh, _mat_black_hole_void, Vector3(0.0, 0.0, -2.35))
	_ring_inst = _add_mesh_part(_visual_root, _bh_disk_mesh, _mat_black_hole_singularity)


func _build_interceptor_visual() -> void:
	_base_rock_mat = _mat_enemy_hull
	var meshes: Dictionary = ProceduralShipMesh3D.get_interceptor_meshes()
	_rock_mesh_inst = _add_mesh_part(_visual_root, meshes["hull"] as ArrayMesh, _mat_enemy_hull)
	_add_mesh_part(_visual_root, meshes["neon"] as ArrayMesh, _mat_enemy_neon)
	_plasma_core_inst = _add_volumetric_plasma_sphere(_visual_root, Color(1.0, 0.24, 0.50, 0.94), Vector3(0.0, 0.18, 0.25), Vector3.ONE * 0.92, 4.4)
	for side_th: float in [-0.42, 0.42]:
		_add_volumetric_plasma_sphere(_visual_root, Color(1.0, 0.24, 0.48, 0.86), Vector3(side_th, 0.0, -0.95), Vector3(0.48, 0.40, 1.05), 3.8)


func _build_boss_3d_visual() -> void:
	_boss_aux_nodes.clear()
	_boss_sight_insts.clear()
	boss_aim_points.clear()

	match boss_archetype:
		BossArchetype.PHANTOM_SNIPER:
			_base_rock_mat = _mat_sniper_hull
			var bm_p: Dictionary = ProceduralShipMesh3D.get_boss_meshes(1)
			_rock_mesh_inst = _add_mesh_part(_visual_root, bm_p["hull"] as ArrayMesh, _mat_sniper_hull)
			_add_mesh_part(_visual_root, bm_p["neon"] as ArrayMesh, _mat_boss_phantom_neon)
			_plasma_core_inst = _add_volumetric_plasma_sphere(_visual_root, Color(0.86, 0.28, 1.0, 0.96), Vector3(0.0, 0.18, 0.85), Vector3.ONE * 2.45, 4.2)
			_ring_inst = _add_mesh_part(_visual_root, _orb_ring_mesh, _mat_boss_phantom_neon, Vector3.ZERO, Vector3.ONE * 3.85)

			# До 3 лазерных целеуказателей Босса-Снайпера (2 в обычной фазе, 3 в Ярости)
			for _i: int in range(3):
				var sight: MeshInstance3D = _add_mesh_part(self, _sniper_sight_mesh, _mat_sniper_sight)
				sight.visible = false
				_boss_sight_insts.append(sight)

		BossArchetype.SWARM_CARRIER:
			_base_rock_mat = _mat_boss_carrier_hull
			var bm_c: Dictionary = ProceduralShipMesh3D.get_boss_meshes(2)
			_rock_mesh_inst = _add_mesh_part(_visual_root, bm_c["hull"] as ArrayMesh, _mat_boss_carrier_hull)
			_add_mesh_part(_visual_root, bm_c["neon"] as ArrayMesh, _mat_boss_carrier_neon)
			for side: float in [-1.0, 1.0]:
				_add_volumetric_plasma_sphere(_visual_root, Color(0.24, 1.0, 0.68, 0.94), Vector3(side * 3.45, -0.15, 2.35), Vector3(1.25, 0.95, 0.95), 3.8)
			_plasma_core_inst = _add_volumetric_plasma_sphere(_visual_root, Color(0.24, 1.0, 0.68, 0.96), Vector3.ZERO, Vector3.ONE * 2.8, 4.2)
			_ring_inst = _add_mesh_part(_visual_root, _orb_ring_mesh, _mat_boss_carrier_neon, Vector3.ZERO, Vector3.ONE * 4.6)

			# 3 вращающихся орбитальных гранёных 3D энерго-щита вокруг Авианосца
			var orbit_pivot := Node3D.new()
			_visual_root.add_child(orbit_pivot)
			_boss_aux_nodes.append(orbit_pivot)
			for s_i: int in range(3):
				var ang: float = float(s_i) * (TAU / 3.0)
				var pod_pos := Vector3(cos(ang) * 4.55, sin(ang) * 3.15, 1.25)
				var shield_pod: MeshInstance3D = _add_mesh_part(orbit_pivot, _carrier_shield_pod_mesh, _mat_boss_carrier_hull, pod_pos, Vector3(0.95, 1.05, 0.95))
				shield_pod.rotation.z = ang
				var pod_core: MeshInstance3D = _add_mesh_part(orbit_pivot, _orb_ring_mesh, _mat_boss_carrier_neon, pod_pos, Vector3.ONE * 0.92)
				pod_core.rotation.z = ang + PI * 0.5

		BossArchetype.OMEGA_DREADNOUGHT:
			_base_rock_mat = _mat_boss_omega_hull
			var bm_o: Dictionary = ProceduralShipMesh3D.get_boss_meshes(3)
			_rock_mesh_inst = _add_mesh_part(_visual_root, bm_o["hull"] as ArrayMesh, _mat_boss_omega_hull)
			_add_mesh_part(_visual_root, bm_o["neon"] as ArrayMesh, _mat_boss_omega_neon)
			_plasma_core_inst = _add_volumetric_plasma_sphere(_visual_root, Color(1.0, 0.66, 0.16, 0.96), Vector3.ZERO, Vector3.ONE * 3.15, 4.2)
			_ring_inst = _add_mesh_part(_visual_root, _orb_ring_mesh, _mat_boss_omega_neon, Vector3.ZERO, Vector3.ONE * 4.65)
			var ring_b: MeshInstance3D = _add_mesh_part(_visual_root, _orb_ring_mesh, _mat_enemy_neon, Vector3.ZERO, Vector3.ONE * 3.9, Vector3(65.0, 35.0, 0.0))
			_boss_aux_nodes.append(ring_b)

		_:
			# TITAN_CRUISER
			_base_rock_mat = _mat_enemy_hull
			var bm_t: Dictionary = ProceduralShipMesh3D.get_boss_meshes(0)
			_rock_mesh_inst = _add_mesh_part(_visual_root, bm_t["hull"] as ArrayMesh, _mat_enemy_hull)
			_add_mesh_part(_visual_root, bm_t["neon"] as ArrayMesh, _mat_enemy_neon)
			_plasma_core_inst = _add_volumetric_plasma_sphere(_visual_root, Color(1.0, 0.26, 0.52, 0.96), Vector3.ZERO, Vector3.ONE * 2.85, 4.2)
			_ring_inst = _add_mesh_part(_visual_root, _orb_ring_mesh, _mat_enemy_neon, Vector3.ZERO, Vector3.ONE * 4.2)

	# Реактивные плазменные ядра кормовых двигателей 3D-Босса (-Z)
	var boss_thruster_col: Color = Color(1.0, 0.26, 0.52, 0.90)
	if boss_archetype == BossArchetype.PHANTOM_SNIPER:
		boss_thruster_col = Color(0.84, 0.28, 1.0, 0.90)
	elif boss_archetype == BossArchetype.SWARM_CARRIER:
		boss_thruster_col = Color(0.24, 1.0, 0.68, 0.90)
	elif boss_archetype == BossArchetype.OMEGA_DREADNOUGHT:
		boss_thruster_col = Color(1.0, 0.72, 0.20, 0.90)
	for side_bt: float in [-1.65, 1.65]:
		_add_volumetric_plasma_sphere(_visual_root, boss_thruster_col, Vector3(side_bt, 0.0, -1.95), Vector3(1.10, 0.92, 2.25), 3.6)


func is_meteor() -> bool:
	return (
		kind == Kind.METEOR_ROCK
		or kind == Kind.METEOR_PLASMA_GREEN
		or kind == Kind.METEOR_PLASMA_GOLD
		or kind == Kind.METEOR_CRYSTAL
	)


func is_enemy_ship() -> bool:
	return kind == Kind.ENEMY_INTERCEPTOR or kind == Kind.ENEMY_SNIPER_3D or kind == Kind.ENEMY_BOSS_3D


func is_laser_barrier() -> bool:
	return kind == Kind.LASER_BARRIER_GATE


func is_hostile() -> bool:
	return is_meteor() or is_enemy_ship() or is_laser_barrier()


func set_barrier_angle(angle_rad: float) -> void:
	barrier_angle = angle_rad
	if _visual_root != null:
		_visual_root.rotation.z = barrier_angle


func set_boss_enraged_visual(enabled: bool) -> void:
	boss_enraged = enabled
	if _rock_mesh_inst != null:
		_rock_mesh_inst.set_instance_shader_parameter("rage_seam_boost", 0.55 if enabled else 0.0)


func get_barrier_pylon_positions_at(center_world: Vector3) -> Array[Vector3]:
	var dir := Vector3(cos(barrier_angle), sin(barrier_angle), 0.0)
	if _barrier_pylons_cache.size() != 2:
		_barrier_pylons_cache.resize(2)
	_barrier_pylons_cache[0] = center_world - dir * barrier_half_span
	_barrier_pylons_cache[1] = center_world + dir * barrier_half_span
	return _barrier_pylons_cache


func get_barrier_pylon_positions_world() -> Array[Vector3]:
	return get_barrier_pylon_positions_at(global_position)


func get_aim_target_position(from_pos: Vector3) -> Vector3:
	if kind == Kind.LASER_BARRIER_GATE:
		var dir := Vector3(cos(barrier_angle), sin(barrier_angle), 0.0)
		var gp: Vector3 = global_position
		var p0: Vector3 = gp - dir * barrier_half_span
		var p1: Vector3 = gp + dir * barrier_half_span
		var d0: float = Vector2(p0.x - from_pos.x, p0.y - from_pos.y).length_squared()
		var d1: float = Vector2(p1.x - from_pos.x, p1.y - from_pos.y).length_squared()
		return p0 if d0 <= d1 else p1
	return global_position


func is_plasma_bomb() -> bool:
	return kind == Kind.METEOR_PLASMA_GREEN or kind == Kind.METEOR_PLASMA_GOLD


func is_pickup_orb() -> bool:
	return (
		kind == Kind.ORB_ENERGY
		or kind == Kind.ORB_HYPER_CORE
		or kind == Kind.ORB_SHIELD
		or kind == Kind.ORB_WEAPON_PLASMA
		or kind == Kind.ORB_WEAPON_VULCAN
		or kind == Kind.ORB_WEAPON_LASER
		or kind == Kind.ORB_WEAPON_MISSILE
		or kind == Kind.ORB_QUANTUM_CRYSTAL
	)


func apply_damage(amount: float) -> bool:
	if is_destroyed or not is_hostile():
		return false
	hp -= amount
	if _hit_flash_cd <= 0.0:
		_hit_flash_timer = 0.055
		_hit_flash_cd = 0.14
		if _mat_hit_flash != null:
			if _rock_mesh_inst != null:
				_rock_mesh_inst.material_override = _mat_hit_flash
			if _extra_hull_inst != null:
				_extra_hull_inst.material_override = _mat_hit_flash
	if kind == Kind.ENEMY_BOSS_3D and not boss_enraged and hp > 0.0 and hp <= max_hp * 0.45:
		fire_interval = maxf(0.58, fire_interval * 0.68)
		set_boss_enraged_visual(true)
	if hp <= 0.0:
		is_destroyed = true
		return true
	return false


func update_entity(delta: float, speed_mult: float, glider_pos: Vector3, magnet_radius: float) -> bool:
	age += delta
	if _spawn_fade_timer > 0.0:
		_spawn_fade_timer = maxf(0.0, _spawn_fade_timer - delta)
		if _visual_root != null and kind != Kind.ENEMY_BOSS_3D:
			var ft: float = 1.0 - (_spawn_fade_timer / SPAWN_FADE_DURATION)
			var ease_s: float = lerpf(0.16, 1.0, 1.0 - pow(1.0 - ft, 3.0))
			_visual_root.scale = Vector3.ONE * ease_s
	if _hit_flash_cd > 0.0:
		_hit_flash_cd = maxf(0.0, _hit_flash_cd - delta)

	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0 and _base_rock_mat != null:
			if _rock_mesh_inst != null:
				_rock_mesh_inst.material_override = _base_rock_mat
			if _extra_hull_inst != null:
				_extra_hull_inst.material_override = _base_rock_mat

	# Магнитное притяжение сфер и бонусов к 3D-глайдеру (у Квантовых Кристаллов увеличенный радиус захвата)
	if is_pickup_orb():
		if kind == Kind.ORB_QUANTUM_CRYSTAL:
			velocity.x = move_toward(velocity.x, 0.0, 8.5 * delta)
			velocity.y = move_toward(velocity.y, 0.0, 8.5 * delta)
		var eff_magnet: float = magnet_radius * (1.28 if kind == Kind.ORB_QUANTUM_CRYSTAL else 1.0)
		var to_glider: Vector3 = glider_pos - global_position
		var dist: float = to_glider.length()
		if dist < eff_magnet and dist > 0.05:
			var pull_strength: float = lerpf(38.0, 14.0, clampf(dist / eff_magnet, 0.0, 1.0))
			position += to_glider.normalized() * pull_strength * delta

	# Притяжение самого глайдера или визуальное вращение для Чёрной дыры
	if kind == Kind.BLACK_HOLE_PORTAL:
		position.z += velocity.z * speed_mult * delta
		if _ring_inst != null:
			_ring_inst.rotation.z -= delta * 1.8
		return position.z < 18.0

	# Кольцо Гипер-Ускорения (вращается навстречу игроку)
	if kind == Kind.BOOST_RING_3D:
		position.z += velocity.z * speed_mult * delta
		if _visual_root != null:
			_visual_root.rotation.z += delta * 2.2
		return position.z < 16.0

	# Лазерный Барьер / Энерго-Шлюз из двух пилонов и плазменного луча
	if kind == Kind.LASER_BARRIER_GATE:
		position.z += velocity.z * speed_mult * delta
		barrier_angle += barrier_rot_vel * delta
		if _visual_root != null:
			_visual_root.rotation.z = barrier_angle
		return position.z < 18.0

	# Поведение тяжёлых 3D Боссов (4 уникальных архетипа движения + 3D Warp-In выход из гиперпространства!)
	if kind == Kind.ENEMY_BOSS_3D:
		var hover_z: float = -38.0 if boss_archetype == BossArchetype.PHANTOM_SNIPER else -34.0
		if _boss_warp_timer > 0.0:
			_boss_warp_timer = maxf(0.0, _boss_warp_timer - delta)
			var wt: float = 1.0 - (_boss_warp_timer / BOSS_WARP_DURATION)
			var ease_w: float = 1.0 - pow(1.0 - wt, 3.0)
			position.z = maxf(position.z, lerpf(-135.0, hover_z, ease_w))
			if _visual_root != null:
				_visual_root.scale = Vector3(
					lerpf(0.42, 1.0, ease_w),
					lerpf(0.42, 1.0, ease_w),
					lerpf(3.35, 1.0, ease_w)
				)
		else:
			if _visual_root != null and _visual_root.scale != Vector3.ONE:
				_visual_root.scale = Vector3.ONE
			if position.z < hover_z:
				position.z = minf(hover_z, position.z + velocity.z * speed_mult * delta)

		var spd: float = 1.65 if boss_enraged else 1.05
		match boss_archetype:
			BossArchetype.PHANTOM_SNIPER:
				_boss_dash_timer -= delta
				if _boss_dash_timer <= 0.0:
					_boss_dash_timer = 1.65 if boss_enraged else 2.35
					var next_sign: float = -1.0 if position.x >= 0.0 else 1.0
					_boss_dash_target = Vector2(next_sign * randf_range(3.0, 5.4), randf_range(-1.0, 2.8))
				var prev_x: float = position.x
				position.x = lerpf(position.x, _boss_dash_target.x, clampf(delta * (5.2 if boss_enraged else 3.6), 0.0, 1.0))
				position.y = lerpf(position.y, _boss_dash_target.y, clampf(delta * 3.4, 0.0, 1.0))
				if _visual_root != null:
					_visual_root.rotation.z = clampf(-(position.x - prev_x) * 4.5, -0.45, 0.45)

				# 2 (или 3 в Ярости) лазерных прицела Босса-Снайпера с фиксацией за 0.24с до залпа!
				var beam_count: int = 3 if boss_enraged else 2
				var show_sights: bool = position.z >= -44.0 and fire_cooldown > 0.0 and fire_cooldown <= 0.95
				if show_sights:
					while boss_aim_points.size() < beam_count:
						boss_aim_points.append(glider_pos)
					if boss_aim_points.size() > beam_count:
						boss_aim_points.resize(beam_count)
				elif not boss_aim_points.is_empty():
					boss_aim_points.clear()
				var pulse_w: float = 2.05 if (fire_cooldown < 0.26 and int(age * 36.0) % 2 == 0) else 1.15
				for b_i: int in range(_boss_sight_insts.size()):
					var s_inst: MeshInstance3D = _boss_sight_insts[b_i]
					var active_b: bool = show_sights and b_i < beam_count
					s_inst.visible = active_b
					if active_b:
						var fan_off: float = (float(b_i) - float(beam_count - 1) * 0.5) * 2.5
						var desired_pt: Vector3 = glider_pos + Vector3(fan_off, sin(float(b_i) * 2.1 + age) * 0.45, 0.0)
						if fire_cooldown > 0.24:
							boss_aim_points[b_i] = boss_aim_points[b_i].lerp(desired_pt, clampf(delta * 9.5, 0.0, 1.0))
						var muzzle_off_x: float = (float(b_i) - float(beam_count - 1) * 0.5) * 1.65
						var muzzle_w: Vector3 = global_position + Vector3(muzzle_off_x, 0.1, 1.8)
						FxManager3D.orient_cylinder_between(s_inst, muzzle_w, boss_aim_points[b_i], pulse_w, 0.5)

			BossArchetype.SWARM_CARRIER:
				position.x = sin(age * spd * 0.72) * 5.2
				position.y = 1.35 + cos(age * spd * 0.95) * 1.55
				if _visual_root != null:
					_visual_root.rotation.z = -cos(age * spd * 0.72) * 0.12
				if not _boss_aux_nodes.is_empty():
					_boss_aux_nodes[0].rotation.z -= delta * (2.8 if boss_enraged else 1.45)

			BossArchetype.OMEGA_DREADNOUGHT:
				position.x = sin(age * spd * 0.85) * 4.3
				position.y = 1.05 + sin(age * spd * 1.35) * 1.85
				if _visual_root != null:
					_visual_root.rotation.z = -cos(age * spd * 0.85) * 0.15
				if not _boss_aux_nodes.is_empty():
					_boss_aux_nodes[0].rotation.y += delta * (3.6 if boss_enraged else 2.1)
					_boss_aux_nodes[0].rotation.z -= delta * (2.4 if boss_enraged else 1.3)

			_:
				position.x = sin(age * spd) * 4.8
				position.y = 1.1 + sin(age * spd * 1.7) * 2.2
				if _visual_root != null:
					_visual_root.rotation.z = -cos(age * spd) * 0.18

		if _ring_inst != null:
			_ring_inst.rotation.z += delta * (3.8 if boss_enraged else 1.9)
			_ring_inst.rotation.x = sin(age * 2.0) * 0.55
		if _plasma_core_inst != null:
			var base_core: float = 3.1 if boss_archetype == BossArchetype.OMEGA_DREADNOUGHT else (2.4 if boss_archetype == BossArchetype.PHANTOM_SNIPER else 2.8)
			var tele: float = base_core * (1.28 if fire_cooldown < 0.35 else 1.0)
			_plasma_core_inst.scale = Vector3.ONE * tele
		return true

	# Поведение Элитного 3D Снайпера-Фантома (зависает на рубеже z = -44 на 5.5 сек, наводит 3D лазерный прицел и бьёт плазменным копьём)
	if kind == Kind.ENEMY_SNIPER_3D:
		if position.z < -44.0 or age > 6.2:
			position.z += velocity.z * speed_mult * delta
		position.x = clampf(spawn_origin_xy.x + sin(age * 1.6 + spawn_origin_xy.y) * 2.4, -6.6, 6.6)
		position.y = clampf(spawn_origin_xy.y + cos(age * 1.3) * 1.2, -3.4, 3.6)
		if _visual_root != null:
			_visual_root.rotation.z = -cos(age * 1.6 + spawn_origin_xy.y) * 0.24
		# Лазерный прицел включается за 0.85с до выстрела и фиксирует точку за 0.22с до залпа (давая окно на уворот или 360°-Бочку!)
		if _sniper_sight_inst != null:
			var show_sight: bool = position.z < -12.0 and position.z > -78.0 and fire_cooldown > 0.0 and fire_cooldown <= 0.88
			_sniper_sight_inst.visible = show_sight
			if show_sight:
				if fire_cooldown > 0.22 or sniper_aim_pos == Vector3.ZERO:
					sniper_aim_pos = sniper_aim_pos.lerp(glider_pos, clampf(delta * 10.0, 0.0, 1.0)) if sniper_aim_pos != Vector3.ZERO else glider_pos
				var muzzle_w: Vector3 = global_position + Vector3(0.0, 0.05, 1.5)
				var pulse_w: float = 1.85 if (fire_cooldown < 0.25 and int(age * 36.0) % 2 == 0) else 1.0
				FxManager3D.orient_cylinder_between(_sniper_sight_inst, muzzle_w, sniper_aim_pos, pulse_w, 0.5)
			else:
				sniper_aim_pos = Vector3.ZERO
		return position.z < 18.0

	# Поведение 3D Катера-Перехватчика (маневрирует по синусоиде навстречу глайдеру)
	if kind == Kind.ENEMY_INTERCEPTOR:
		position.z += velocity.z * speed_mult * delta
		position.x = clampf(spawn_origin_xy.x + sin(age * 2.8 + spawn_origin_xy.y) * 2.8, -7.2, 7.2)
		position.y = clampf(spawn_origin_xy.y + cos(age * 2.1) * 1.4, -4.2, 4.8)
		if _visual_root != null:
			_visual_root.rotation.z = -cos(age * 2.8 + spawn_origin_xy.y) * 0.35
		return position.z < 18.0

	position.x += velocity.x * delta
	position.y += velocity.y * delta
	position.z += velocity.z * speed_mult * delta

	# Мягкое отражение от границ коридора полёта по X и Y (бонусы и кристаллы строго в пределах досягаемости глайдера!)
	var max_x: float = 6.8 if is_pickup_orb() else 8.8
	var min_y: float = -3.9 if is_pickup_orb() else -5.5
	var max_y: float = 3.5 if is_pickup_orb() else 6.0
	if absf(position.x) > max_x:
		position.x = clampf(position.x, -max_x, max_x)
		velocity.x = -velocity.x * (0.5 if is_pickup_orb() else 1.0)
	if position.y < min_y or position.y > max_y:
		position.y = clampf(position.y, min_y, max_y)
		velocity.y = -velocity.y * (0.5 if is_pickup_orb() else 1.0)

	if _visual_root != null:
		if is_meteor():
			_visual_root.rotation += rot_speed * delta
		elif is_pickup_orb():
			_visual_root.rotation.y += delta * (4.2 if kind == Kind.ORB_QUANTUM_CRYSTAL else 2.4)
			if _ring_inst != null:
				_ring_inst.rotation.x += delta * 3.1

	if _plasma_core_inst != null and is_plasma_bomb():
		var pulse: float = 1.0 + 0.14 * sin(age * 9.5)
		_plasma_core_inst.scale = Vector3.ONE * (radius * 2.15 * pulse)

	return position.z < 18.0
