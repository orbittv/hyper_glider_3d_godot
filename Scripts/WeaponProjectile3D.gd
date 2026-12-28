class_name WeaponProjectile3D
extends Node3D

## 3D-снаряды вооружения глайдера и врагов с поддержкой объектного пула (0 аллокаций нод в бою):
## - Базовая и Тяжёлая Плазма (светящееся плазменное ядро + ореол + шлейф)
## - Скорострельные трассеры «Вулкан»
## - Самонаводящиеся 3D-Ракеты с корпусом, боеголовкой и огненным факелом
## - Вражеские сгустки плазмы

enum Kind {
	PLASMA_BASE,
	PLASMA_HEAVY,
	VULCAN_BULLET,
	HOMING_MISSILE,
	ENEMY_PLASMA_BOLT
}

var kind: Kind = Kind.PLASMA_BASE
var is_active: bool = false
var is_enemy: bool = false
var active_pool_idx: int = -1
var velocity: Vector3 = Vector3(0.0, 0.0, -110.0)
var damage: float = 20.0
var hit_radius: float = 1.15
var splash_radius: float = 0.0
var lifetime: float = 2.4
var age: float = 0.0
var target_entity: Node3D = null

var _visual_root: Node3D
var _core_mesh: MeshInstance3D
var _trail_mesh: MeshInstance3D
var _ribbon_trail: Trail3D

# Кэш общих мешей, материалов и градиентов Trail3D (Godot 4.8, 0 аллокаций нод в бою!)
static var _sphere_core_mesh: SphereMesh
static var _bullet_mesh: BoxMesh
static var _missile_body_mesh: CylinderMesh
static var _trail_cyl_mesh: CylinderMesh

static var _mat_plasma_orb: ShaderMaterial
static var _mat_plasma_trail_base: ShaderMaterial
static var _mat_plasma_trail_heavy: ShaderMaterial
static var _mat_enemy_trail: ShaderMaterial
static var _mat_vulcan: StandardMaterial3D
static var _mat_missile_body: StandardMaterial3D
static var _mat_missile_flame: ShaderMaterial

static var _trail_width_curve: Curve
static var _grad_missile_trail: Gradient
static var _grad_heavy_trail: Gradient
static var _grad_enemy_trail: Gradient


static func clear_static_caches() -> void:
	_sphere_core_mesh = null
	_bullet_mesh = null
	_missile_body_mesh = null
	_trail_cyl_mesh = null
	_mat_plasma_orb = null
	_mat_plasma_trail_base = null
	_mat_plasma_trail_heavy = null
	_mat_enemy_trail = null
	_mat_vulcan = null
	_mat_missile_body = null
	_mat_missile_flame = null
	_trail_width_curve = null
	_grad_missile_trail = null
	_grad_heavy_trail = null
	_grad_enemy_trail = null


static func get_shared_plasma_material() -> ShaderMaterial:
	_ensure_shared_resources()
	return _mat_plasma_orb


static func get_shared_enemy_trail_material() -> ShaderMaterial:
	_ensure_shared_resources()
	return _mat_enemy_trail


static func warm_up_resources() -> void:
	_ensure_shared_resources()


static func _ensure_shared_resources() -> void:
	if _sphere_core_mesh != null:
		return

	_sphere_core_mesh = SphereMesh.new()
	_sphere_core_mesh.radius = 0.48
	_sphere_core_mesh.height = 0.96
	_sphere_core_mesh.radial_segments = 12
	_sphere_core_mesh.rings = 6

	_bullet_mesh = BoxMesh.new()
	_bullet_mesh.size = Vector3(0.14, 0.14, 1.55)

	_missile_body_mesh = CylinderMesh.new()
	_missile_body_mesh.top_radius = 0.06
	_missile_body_mesh.bottom_radius = 0.16
	_missile_body_mesh.height = 1.25
	_missile_body_mesh.radial_segments = 10

	_trail_cyl_mesh = CylinderMesh.new()
	_trail_cyl_mesh.top_radius = 0.20
	_trail_cyl_mesh.bottom_radius = 0.01
	_trail_cyl_mesh.height = 2.25
	_trail_cyl_mesh.radial_segments = 8
	_trail_cyl_mesh.cap_top = false
	_trail_cyl_mesh.cap_bottom = false

	_mat_plasma_orb = ShaderMaterial.new()
	_mat_plasma_orb.shader = load("res://Shaders/PlasmaOrb3D.gdshader") as Shader

	var jet_shader := load("res://Shaders/PlasmaJet3D.gdshader") as Shader
	_mat_plasma_trail_base = ShaderMaterial.new()
	_mat_plasma_trail_base.shader = jet_shader
	_mat_plasma_trail_base.set_shader_parameter("core_color", Color(0.88, 0.99, 1.0, 1.0))
	_mat_plasma_trail_base.set_shader_parameter("flame_color", Color(0.14, 0.88, 1.0, 1.0))
	_mat_plasma_trail_base.set_shader_parameter("tail_color", Color(0.32, 0.42, 1.0, 1.0))
	_mat_plasma_trail_base.set_shader_parameter("thrust_power", 0.95)

	_mat_plasma_trail_heavy = ShaderMaterial.new()
	_mat_plasma_trail_heavy.shader = jet_shader
	_mat_plasma_trail_heavy.set_shader_parameter("core_color", Color(0.96, 1.0, 0.82, 1.0))
	_mat_plasma_trail_heavy.set_shader_parameter("flame_color", Color(0.22, 1.0, 0.56, 1.0))
	_mat_plasma_trail_heavy.set_shader_parameter("tail_color", Color(1.0, 0.78, 0.20, 1.0))
	_mat_plasma_trail_heavy.set_shader_parameter("thrust_power", 1.15)

	_mat_enemy_trail = ShaderMaterial.new()
	_mat_enemy_trail.shader = jet_shader
	_mat_enemy_trail.set_shader_parameter("core_color", Color(1.0, 0.94, 0.72, 1.0))
	_mat_enemy_trail.set_shader_parameter("flame_color", Color(1.0, 0.28, 0.14, 1.0))
	_mat_enemy_trail.set_shader_parameter("tail_color", Color(0.95, 0.08, 0.42, 1.0))
	_mat_enemy_trail.set_shader_parameter("thrust_power", 1.25)

	_mat_vulcan = StandardMaterial3D.new()
	_mat_vulcan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_vulcan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_vulcan.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_vulcan.albedo_color = Color(1.0, 0.86, 0.28, 0.96)

	_mat_missile_body = StandardMaterial3D.new()
	_mat_missile_body.albedo_color = Color(0.92, 0.95, 1.0)
	_mat_missile_body.metallic = 0.65
	_mat_missile_body.roughness = 0.28
	_mat_missile_body.emission_enabled = true
	_mat_missile_body.emission = Color(1.0, 0.34, 0.22)
	_mat_missile_body.emission_energy_multiplier = 1.4

	_mat_missile_flame = ShaderMaterial.new()
	_mat_missile_flame.shader = jet_shader
	_mat_missile_flame.set_shader_parameter("core_color", Color(1.0, 0.96, 0.82, 1.0))
	_mat_missile_flame.set_shader_parameter("flame_color", Color(1.0, 0.55, 0.16, 1.0))
	_mat_missile_flame.set_shader_parameter("tail_color", Color(1.0, 0.18, 0.32, 1.0))
	_mat_missile_flame.set_shader_parameter("thrust_power", 1.15)

	# Кривая сужения и цветовые градиенты нативного Godot 4.8 Trail3D
	_trail_width_curve = Curve.new()
	_trail_width_curve.add_point(Vector2(0.0, 1.0))
	_trail_width_curve.add_point(Vector2(0.45, 0.58))
	_trail_width_curve.add_point(Vector2(1.0, 0.0))

	_grad_missile_trail = Gradient.new()
	_grad_missile_trail.set_color(0, Color(1.0, 0.92, 0.62, 0.92))
	_grad_missile_trail.add_point(0.35, Color(1.0, 0.48, 0.16, 0.72))
	_grad_missile_trail.set_color(_grad_missile_trail.get_point_count() - 1, Color(0.95, 0.14, 0.34, 0.0))

	_grad_heavy_trail = Gradient.new()
	_grad_heavy_trail.set_color(0, Color(0.48, 1.0, 0.74, 0.82))
	_grad_heavy_trail.add_point(0.45, Color(0.18, 0.92, 0.68, 0.46))
	_grad_heavy_trail.set_color(_grad_heavy_trail.get_point_count() - 1, Color(1.0, 0.82, 0.22, 0.0))

	_grad_enemy_trail = Gradient.new()
	_grad_enemy_trail.set_color(0, Color(1.0, 0.72, 0.34, 0.86))
	_grad_enemy_trail.add_point(0.40, Color(1.0, 0.24, 0.18, 0.58))
	_grad_enemy_trail.set_color(_grad_enemy_trail.get_point_count() - 1, Color(0.92, 0.08, 0.45, 0.0))


func _exit_tree() -> void:
	target_entity = null
	_ribbon_trail = null
	_core_mesh = null
	_trail_mesh = null
	_visual_root = null


func _ensure_visual_nodes() -> void:
	if _visual_root != null:
		return
	_visual_root = Node3D.new()
	add_child(_visual_root)

	_core_mesh = MeshInstance3D.new()
	_visual_root.add_child(_core_mesh)

	_trail_mesh = MeshInstance3D.new()
	_visual_root.add_child(_trail_mesh)

	_ribbon_trail = Trail3D.new()
	_ribbon_trail.limit_mode = Trail3D.LIMIT_MODE_LIFETIME
	_ribbon_trail.mesh_alignment = LineBase3D.MESH_ALIGNMENT_BILLBOARD
	_ribbon_trail.material_mode = LineBase3D.MATERIAL_MODE_ADD
	_ribbon_trail.width_curve = _trail_width_curve
	_ribbon_trail.min_section_length = 1.05
	_ribbon_trail.emitting = false
	_ribbon_trail.visible = false
	_visual_root.add_child(_ribbon_trail)


func _configure_ribbon_trail(enabled: bool, local_pos: Vector3 = Vector3.ZERO, width_val: float = 0.36, life_val: float = 0.20, grad: Gradient = null) -> void:
	if _ribbon_trail == null:
		return
	_ribbon_trail.emitting = false
	_ribbon_trail.position = local_pos
	_ribbon_trail.clear()
	if not enabled:
		_ribbon_trail.visible = false
		return
	_ribbon_trail.width = width_val
	_ribbon_trail.lifetime = life_val
	if grad != null:
		_ribbon_trail.color_gradient = grad
	_ribbon_trail.visible = true
	_ribbon_trail.emitting = true


func deactivate_projectile() -> void:
	is_active = false
	active_pool_idx = -1
	visible = false
	target_entity = null
	if _ribbon_trail != null:
		_ribbon_trail.emitting = false
		_ribbon_trail.clear()
		_ribbon_trail.visible = false


func convert_to_reflected_player_bolt(new_vel: Vector3, new_damage: float) -> void:
	is_enemy = false
	kind = Kind.PLASMA_HEAVY
	damage = new_damage
	hit_radius = 1.15
	splash_radius = 3.6
	lifetime = 2.4
	age = 0.0
	velocity = new_vel
	target_entity = null
	_configure_plasma_visual(true, true)
	if velocity.length_squared() > 1.0 and _visual_root != null:
		var fwd: Vector3 = velocity.normalized()
		if absf(fwd.dot(Vector3.UP)) < 0.98:
			_visual_root.look_at(global_position + fwd, Vector3.UP)


func setup_projectile(
	p_kind: Kind,
	start_pos: Vector3,
	init_vel: Vector3,
	dmg_bonus: float = 0.0,
	homing_target: Node3D = null
) -> void:
	_ensure_shared_resources()
	_ensure_visual_nodes()
	kind = p_kind
	is_active = true
	visible = true
	age = 0.0
	position = start_pos
	velocity = init_vel
	target_entity = homing_target
	_visual_root.rotation = Vector3.ZERO

	match kind:
		Kind.PLASMA_BASE:
			is_enemy = false
			damage = 25.0 + dmg_bonus
			hit_radius = 1.32
			splash_radius = 0.0
			lifetime = 2.1
			_configure_plasma_visual(false)
		Kind.PLASMA_HEAVY:
			is_enemy = false
			damage = 50.0 + dmg_bonus * 1.45
			hit_radius = 1.88
			splash_radius = 5.4
			lifetime = 2.3
			_configure_plasma_visual(true)
		Kind.VULCAN_BULLET:
			is_enemy = false
			damage = 16.5 + dmg_bonus * 0.55
			hit_radius = 1.12
			splash_radius = 0.0
			lifetime = 1.8
			_configure_vulcan_visual()
		Kind.HOMING_MISSILE:
			is_enemy = false
			damage = 80.0 + dmg_bonus * 1.85
			hit_radius = 2.10
			splash_radius = 6.8
			lifetime = 3.2
			_configure_missile_visual()
		Kind.ENEMY_PLASMA_BOLT:
			is_enemy = true
			damage = 1.0
			hit_radius = 1.18
			splash_radius = 0.0
			lifetime = 4.2
			_configure_enemy_bolt_visual()


func _configure_plasma_visual(is_heavy: bool, is_golden_deflect: bool = false) -> void:
	var scale_mult: float = 1.42 if is_heavy else 0.96
	_core_mesh.visible = true
	_core_mesh.mesh = _sphere_core_mesh
	_core_mesh.material_override = _mat_plasma_orb
	var p_col: Color = Color(1.0, 0.86, 0.24, 0.99) if is_golden_deflect else (Color(0.22, 1.0, 0.56, 0.98) if is_heavy else Color(0.14, 0.90, 1.0, 0.95))
	_core_mesh.set_instance_shader_parameter("plasma_color", p_col)
	_core_mesh.set_instance_shader_parameter("core_sharpness", 4.4 if is_heavy else 5.2)
	_core_mesh.rotation = Vector3.ZERO
	_core_mesh.position = Vector3.ZERO
	_core_mesh.scale = Vector3(scale_mult, scale_mult, scale_mult * 1.95)

	_trail_mesh.visible = true
	_trail_mesh.mesh = _trail_cyl_mesh
	_trail_mesh.material_override = _mat_plasma_trail_heavy if is_heavy else _mat_plasma_trail_base
	_trail_mesh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_trail_mesh.position = Vector3(0.0, 0.0, 1.15 * scale_mult)
	_trail_mesh.scale = Vector3(scale_mult, scale_mult, scale_mult)
	_configure_ribbon_trail(is_heavy, Vector3(0.0, 0.0, 0.45), 0.42, 0.16, _grad_heavy_trail)


func _configure_vulcan_visual() -> void:
	_core_mesh.visible = true
	_core_mesh.mesh = _bullet_mesh
	_core_mesh.material_override = _mat_vulcan
	_core_mesh.rotation = Vector3.ZERO
	_core_mesh.position = Vector3.ZERO
	_core_mesh.scale = Vector3.ONE

	_trail_mesh.visible = false
	_configure_ribbon_trail(false)


func _configure_missile_visual() -> void:
	_core_mesh.visible = true
	_core_mesh.mesh = _missile_body_mesh
	_core_mesh.material_override = _mat_missile_body
	_core_mesh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_core_mesh.position = Vector3.ZERO
	_core_mesh.scale = Vector3.ONE

	_trail_mesh.visible = true
	_trail_mesh.mesh = _trail_cyl_mesh
	_trail_mesh.material_override = _mat_missile_flame
	_trail_mesh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_trail_mesh.position = Vector3(0.0, 0.0, 1.45)
	_trail_mesh.scale = Vector3(1.1, 1.1, 1.1)
	_configure_ribbon_trail(true, Vector3(0.0, 0.0, 0.72), 0.50, 0.30, _grad_missile_trail)


func _configure_enemy_bolt_visual() -> void:
	# Высококонтрастный огненно-алый плазменный снаряд врага/Босса с длинным шлейфом Trail3D (отчётливо читается на любом фоне!)
	_core_mesh.visible = true
	_core_mesh.mesh = _sphere_core_mesh
	_core_mesh.material_override = _mat_plasma_orb
	_core_mesh.set_instance_shader_parameter("plasma_color", Color(1.0, 0.28, 0.14, 1.0))
	_core_mesh.set_instance_shader_parameter("core_sharpness", 3.6)
	_core_mesh.rotation = Vector3.ZERO
	_core_mesh.position = Vector3.ZERO
	_core_mesh.scale = Vector3(1.52, 1.52, 2.05)

	_trail_mesh.visible = true
	_trail_mesh.mesh = _trail_cyl_mesh
	_trail_mesh.material_override = _mat_enemy_trail
	_trail_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_trail_mesh.position = Vector3(0.0, 0.0, -1.45)
	_trail_mesh.scale = Vector3(1.22, 1.45, 1.22)
	_configure_ribbon_trail(true, Vector3(0.0, 0.0, -0.45), 0.38, 0.18, _grad_enemy_trail)


func update_projectile(delta: float) -> bool:
	age += delta
	if age >= lifetime or position.z < -210.0 or position.z > 20.0:
		return false

	if kind == Kind.HOMING_MISSILE:
		if is_instance_valid(target_entity) and target_entity.is_inside_tree() and not target_entity.is_queued_for_deletion():
			var aim_pt: Vector3 = (target_entity.call("get_aim_target_position", global_position) as Vector3) if target_entity.has_method("get_aim_target_position") else target_entity.global_position
			var to_target: Vector3 = aim_pt - global_position
			if to_target.length_squared() > 0.25:
				var desired_dir: Vector3 = to_target.normalized()
				var current_speed: float = maxf(velocity.length(), 92.0)
				var new_dir: Vector3 = velocity.normalized().lerp(desired_dir, clampf(delta * 7.5, 0.0, 1.0)).normalized()
				velocity = new_dir * minf(current_speed + delta * 42.0, 145.0)
		else:
			target_entity = null
			velocity.z -= delta * 35.0

		if velocity.length_squared() > 1.0 and _visual_root != null:
			var forward_dir: Vector3 = velocity.normalized()
			if absf(forward_dir.dot(Vector3.UP)) < 0.98:
				_visual_root.look_at(global_position + forward_dir, Vector3.UP)

	position += velocity * delta
	return true
