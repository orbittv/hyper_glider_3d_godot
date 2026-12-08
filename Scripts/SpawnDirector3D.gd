class_name SpawnDirector3D
extends RefCounted

## Боевой 3D-режиссёр спавна объектов:
## - Генерирует потоки различных 3D-метеоритов (малые, средние, гигантские валуны, плазменные бомбы, кристаллы),
## - Выстраивает метеоритные арки/кольца и коридоры,
## - Спавнит энергетические сферы, щиты, капсулы спецоружия и порталы 3D Чёрных дыр,
## - Внутри 3D Гипер-туннеля выстраивает спиральные ленты энергетических сфер и бонусов!

const SPAWN_Z: float = -168.0
const TUNNEL_SPAWN_Z: float = -135.0

var _meteor_timer: float = 0.45
var _orb_timer: float = 1.6
var _pattern_timer: float = 5.5
var _black_hole_timer: float = 22.0
var _tunnel_ribbon_timer: float = 0.22
var _tunnel_angle: float = 0.0
var _tunnel_ring_step: int = 0
var _slalom_gate_timer: float = 0.65
var _slalom_phase: float = 0.0
var _slalom_step: int = 0


func reset_director() -> void:
	_meteor_timer = 0.35
	_orb_timer = 1.4
	_pattern_timer = 5.2
	_black_hole_timer = 21.0
	_tunnel_ribbon_timer = 0.15
	_tunnel_angle = 0.0
	_tunnel_ring_step = 0
	_slalom_gate_timer = 0.45
	_slalom_phase = 0.0
	_slalom_step = 0


func update_spawning(
	delta: float,
	entities_root: Node3D,
	wave_num: int,
	forward_speed: float,
	game_mode: GameConfig.GameMode,
	is_tunnel_mode: bool,
	has_active_black_hole: bool,
	has_active_boss: bool = false
) -> void:
	if is_tunnel_mode:
		_update_tunnel_spawns(delta, entities_root, forward_speed)
		return

	if game_mode == GameConfig.GameMode.BOSS_RUSH:
		_update_boss_rush_support_spawns(delta, entities_root, wave_num, forward_speed, has_active_boss)
		return

	if game_mode == GameConfig.GameMode.HYPER_SLALOM:
		_update_slalom_spawns(delta, entities_root, wave_num, forward_speed, has_active_black_hole, has_active_boss)
		return

	var is_assault_mode: bool = (game_mode == GameConfig.GameMode.ASSAULT)
	# Умный потолок плотности потока на высоких волнах (при битве с Боссом поток разрежен, чтобы не мешать дуэли)
	var raw_intensity: float = (1.28 if is_assault_mode else 1.0) * (1.0 + float(wave_num - 1) * 0.075)
	var meteor_intensity: float = clampf(raw_intensity, 1.0, 2.45) * (0.42 if has_active_boss else 1.0)
	var pattern_intensity: float = clampf(raw_intensity, 1.0, 1.85)

	# 1. Одиночные и парные 3D-метеориты и элитные корабли
	_meteor_timer -= delta * meteor_intensity
	if _meteor_timer <= 0.0:
		_meteor_timer = randf_range(0.34, 0.64)
		_spawn_random_meteor(entities_root, wave_num, forward_speed)
		if not has_active_boss and randf() < 0.38:
			_spawn_random_meteor(entities_root, wave_num, forward_speed, SPAWN_Z - randf_range(8.0, 16.0))

	# 2. Фигурные 3D-паттерны (на паузе во время дуэли с 3D-Боссом)
	if not has_active_boss:
		_pattern_timer -= delta
		if _pattern_timer <= 0.0:
			_pattern_timer = randf_range(5.2, 7.8) / pattern_intensity
			var pat: int = randi() % 4
			if pat == 0:
				_spawn_meteor_ring_gate(entities_root, wave_num, forward_speed)
			elif pat == 1:
				_spawn_diagonal_asteroid_wall(entities_root, wave_num, forward_speed)
			elif pat == 2:
				_spawn_plasma_cluster(entities_root, wave_num, forward_speed)
			else:
				_spawn_interceptor_squadron(entities_root, wave_num, forward_speed)

	# 3. Энергетические сферы и капсулы вооружения (продолжают выпадать и в бою с Боссом!)
	_orb_timer -= delta
	if _orb_timer <= 0.0:
		_orb_timer = randf_range(1.65, 2.65)
		_spawn_random_pickup(entities_root, forward_speed)

	# 4. Портал 3D Чёрной дыры (не спавнится во время боя с Боссом — Чёрная дыра открывается как награда за победу!)
	if not has_active_black_hole and not has_active_boss:
		_black_hole_timer -= delta
		if _black_hole_timer <= 0.0:
			_black_hole_timer = randf_range(24.0, 32.0)
			_spawn_black_hole_portal(entities_root, forward_speed)


func _spawn_random_meteor(entities_root: Node3D, wave_num: int, forward_speed: float, custom_z: float = SPAWN_Z) -> void:
	var pos := Vector3(
		randf_range(-7.2, 7.2),
		randf_range(-4.4, 5.6),
		custom_z
	)

	var roll: float = randf()
	var kind: SpaceEntity3D.Kind = SpaceEntity3D.Kind.METEOR_ROCK
	var rad: float = randf_range(1.15, 2.35)
	# На высоких волнах (9..32+) вместо спама камней плавно растёт доля элитных Снайперов, Перехватчиков и Золотых бомб
	var elite_ratio: float = clampf(float(maxi(0, wave_num - 8)) / 24.0, 0.0, 1.0)
	var gold_cut: float = 0.23 + elite_ratio * 0.04
	var crystal_cut: float = gold_cut + 0.11
	var enemy_cut: float = crystal_cut + 0.14 + elite_ratio * 0.10
	var sniper_share: float = 0.34 + elite_ratio * 0.22

	if roll < 0.14:
		kind = SpaceEntity3D.Kind.METEOR_PLASMA_GREEN
		rad = randf_range(1.45, 2.05)
	elif roll < gold_cut:
		kind = SpaceEntity3D.Kind.METEOR_PLASMA_GOLD
		rad = randf_range(1.65, 2.25)
	elif roll < crystal_cut:
		kind = SpaceEntity3D.Kind.METEOR_CRYSTAL
		rad = randf_range(1.35, 1.95)
	elif roll < enemy_cut:
		if wave_num >= 2 and randf() < sniper_share:
			kind = SpaceEntity3D.Kind.ENEMY_SNIPER_3D
			rad = 1.75
		else:
			kind = SpaceEntity3D.Kind.ENEMY_INTERCEPTOR
			rad = 1.65
	elif roll > 0.88:
		# Гигантский валун
		rad = randf_range(2.55, 3.35)

	var ent := SpaceEntity3D.new()
	entities_root.add_child(ent)
	ent.setup_entity(kind, pos, forward_speed * randf_range(0.92, 1.15), rad, wave_num)


func _spawn_meteor_ring_gate(entities_root: Node3D, wave_num: int, forward_speed: float) -> void:
	var center_x: float = randf_range(-2.6, 2.6)
	var center_y: float = randf_range(-1.2, 2.0)
	var ring_r: float = 4.4
	var count: int = 8

	for i: int in range(count):
		var angle: float = (float(i) / float(count)) * TAU
		var pos := Vector3(
			clampf(center_x + cos(angle) * ring_r, -7.5, 7.5),
			clampf(center_y + sin(angle) * ring_r, -4.6, 5.8),
			SPAWN_Z - float(i % 2) * 3.0
		)
		var ent := SpaceEntity3D.new()
		entities_root.add_child(ent)
		ent.setup_entity(SpaceEntity3D.Kind.METEOR_ROCK, pos, forward_speed, 1.25, wave_num)

	# В центре кольца — Кольцо Ускорения и ценная сфера оружия / Гипер-Ядра!
	var boost_gate := SpaceEntity3D.new()
	entities_root.add_child(boost_gate)
	boost_gate.setup_entity(SpaceEntity3D.Kind.BOOST_RING_3D, Vector3(center_x, center_y, SPAWN_Z + 1.5), forward_speed, 3.15, wave_num)

	var center_orb := SpaceEntity3D.new()
	entities_root.add_child(center_orb)
	var orb_kind: SpaceEntity3D.Kind = _pick_weapon_or_hyper_kind()
	center_orb.setup_entity(orb_kind, Vector3(center_x, center_y, SPAWN_Z), forward_speed, 1.2, wave_num)


func _spawn_diagonal_asteroid_wall(entities_root: Node3D, wave_num: int, forward_speed: float) -> void:
	var dir_sign: float = 1.0 if randi() % 2 == 0 else -1.0
	for i: int in range(5):
		var t: float = float(i) / 4.0 - 0.5
		var pos := Vector3(
			t * 11.5 * dir_sign,
			t * 7.2,
			SPAWN_Z - float(i) * 5.5
		)
		var ent := SpaceEntity3D.new()
		entities_root.add_child(ent)
		var k: SpaceEntity3D.Kind = SpaceEntity3D.Kind.METEOR_PLASMA_GREEN if i == 2 else SpaceEntity3D.Kind.METEOR_ROCK
		ent.setup_entity(k, pos, forward_speed, 1.55, wave_num)


func _spawn_plasma_cluster(entities_root: Node3D, wave_num: int, forward_speed: float) -> void:
	var cx: float = randf_range(-3.8, 3.8)
	var cy: float = randf_range(-2.2, 2.8)

	var bomb := SpaceEntity3D.new()
	entities_root.add_child(bomb)
	var b_kind: SpaceEntity3D.Kind = SpaceEntity3D.Kind.METEOR_PLASMA_GOLD if randf() < 0.45 else SpaceEntity3D.Kind.METEOR_PLASMA_GREEN
	bomb.setup_entity(b_kind, Vector3(cx, cy, SPAWN_Z), forward_speed, 1.85, wave_num)

	for offset: Vector3 in [Vector3(-2.8, 1.4, -4.0), Vector3(2.8, -1.4, -4.0), Vector3(0.0, 2.6, -7.0)]:
		var rock := SpaceEntity3D.new()
		entities_root.add_child(rock)
		rock.setup_entity(
			SpaceEntity3D.Kind.METEOR_ROCK,
			Vector3(clampf(cx + offset.x, -7.2, 7.2), clampf(cy + offset.y, -4.5, 5.6), SPAWN_Z + offset.z),
			forward_speed,
			1.35,
			wave_num
		)


func _spawn_interceptor_squadron(entities_root: Node3D, wave_num: int, forward_speed: float) -> void:
	for side_x: float in [-3.4, 3.4]:
		var fighter := SpaceEntity3D.new()
		entities_root.add_child(fighter)
		fighter.setup_entity(
			SpaceEntity3D.Kind.ENEMY_INTERCEPTOR,
			Vector3(side_x, randf_range(-1.8, 2.2), SPAWN_Z - absf(side_x) * 1.5),
			forward_speed,
			1.65,
			wave_num
		)
	# На волнах 12+ эскадрилью прикрывает элитный 3D Снайпер-Фантом по центру!
	if wave_num >= 12:
		var sniper := SpaceEntity3D.new()
		entities_root.add_child(sniper)
		sniper.setup_entity(
			SpaceEntity3D.Kind.ENEMY_SNIPER_3D,
			Vector3(0.0, randf_range(-0.6, 2.4), SPAWN_Z - 9.0),
			forward_speed,
			1.75,
			wave_num
		)


func spawn_boss_3d(entities_root: Node3D, wave_num: int, forward_speed: float, override_boss_index: int = -1) -> SpaceEntity3D:
	var boss := SpaceEntity3D.new()
	entities_root.add_child(boss)
	boss.setup_entity(
		SpaceEntity3D.Kind.ENEMY_BOSS_3D,
		Vector3(0.0, 1.2, -135.0),
		forward_speed,
		3.85,
		wave_num,
		override_boss_index
	)
	return boss


func _update_boss_rush_support_spawns(
	delta: float,
	entities_root: Node3D,
	wave_num: int,
	forward_speed: float,
	has_active_boss: bool
) -> void:
	# В «Охоте на Боссов» во время дуэли летят редкие метеориты/бомбы (для цепного взрыва и манёвра «На грани») и капсулы снабжения
	if has_active_boss:
		_meteor_timer -= delta * 0.52
		if _meteor_timer <= 0.0:
			_meteor_timer = randf_range(0.75, 1.25)
			_spawn_random_meteor(entities_root, wave_num * 3, forward_speed)

	_orb_timer -= delta
	if _orb_timer <= 0.0:
		_orb_timer = randf_range(1.35, 2.15)
		_spawn_random_pickup(entities_root, forward_speed)


func _update_slalom_spawns(
	delta: float,
	entities_root: Node3D,
	wave_num: int,
	forward_speed: float,
	has_active_black_hole: bool,
	has_active_boss: bool
) -> void:
	# В «Гипер-Слаломе 3D» выстраивается скоростная извилистая трасса из Колец Ускорения с пилонами-преградами по краям
	var slalom_tempo: float = clampf(1.0 + float(wave_num - 1) * 0.05, 1.0, 1.65) * (0.48 if has_active_boss else 1.0)
	_slalom_gate_timer -= delta * slalom_tempo
	if _slalom_gate_timer <= 0.0:
		_slalom_gate_timer = randf_range(1.12, 1.48)
		_slalom_step += 1
		_slalom_phase += randf_range(0.72, 1.18)
		var gx: float = clampf(sin(_slalom_phase) * 4.7, -5.4, 5.4)
		var gy: float = clampf(cos(_slalom_phase * 0.76) * 2.1 + 0.35, -2.7, 2.9)

		var ring := SpaceEntity3D.new()
		entities_root.add_child(ring)
		ring.setup_entity(SpaceEntity3D.Kind.BOOST_RING_3D, Vector3(gx, gy, SPAWN_Z), forward_speed, 3.15, wave_num)

		# Внутри каждого 2-го кольца — энергетическая сфера или капсула вооружения на траектории слалома
		if _slalom_step % 2 == 0:
			var bonus_orb := SpaceEntity3D.new()
			entities_root.add_child(bonus_orb)
			var b_kind: SpaceEntity3D.Kind = _pick_weapon_or_hyper_kind() if _slalom_step % 6 == 0 else SpaceEntity3D.Kind.ORB_ENERGY
			bonus_orb.setup_entity(b_kind, Vector3(gx, gy, SPAWN_Z - 1.5), forward_speed, 1.15, wave_num)

		# Пилоны-преграды снаружи безопасного коридора кольца (позволяют делать «На грани» на вираже!)
		if not has_active_boss:
			var flank_sign: float = -1.0 if gx > 0.0 else 1.0
			var pylon_x: float = clampf(gx + flank_sign * 4.75, -7.2, 7.2)
			var pylon_y: float = clampf(gy + randf_range(-1.4, 1.4), -4.2, 5.2)
			var pylon := SpaceEntity3D.new()
			entities_root.add_child(pylon)
			var p_kind: SpaceEntity3D.Kind = SpaceEntity3D.Kind.METEOR_ROCK
			var p_rad: float = 1.55
			if _slalom_step % 5 == 0 and wave_num >= 2:
				p_kind = SpaceEntity3D.Kind.ENEMY_SNIPER_3D
				p_rad = 1.75
			elif _slalom_step % 4 == 0:
				p_kind = SpaceEntity3D.Kind.METEOR_PLASMA_GOLD if randf() < 0.4 else SpaceEntity3D.Kind.METEOR_PLASMA_GREEN
				p_rad = 1.70
			elif _slalom_step % 3 == 0:
				p_kind = SpaceEntity3D.Kind.METEOR_CRYSTAL
				p_rad = 1.55
			pylon.setup_entity(p_kind, Vector3(pylon_x, pylon_y, SPAWN_Z - 4.0), forward_speed, p_rad, wave_num)

	# Дополнительные одиночные угрозы и сферы поддержки между воротами слалома
	_meteor_timer -= delta * (0.35 if has_active_boss else 0.72)
	if _meteor_timer <= 0.0:
		_meteor_timer = randf_range(0.62, 1.05)
		_spawn_random_meteor(entities_root, wave_num, forward_speed, SPAWN_Z - 12.0)

	_orb_timer -= delta
	if _orb_timer <= 0.0:
		_orb_timer = randf_range(2.1, 3.2)
		_spawn_random_pickup(entities_root, forward_speed)

	if not has_active_black_hole and not has_active_boss:
		_black_hole_timer -= delta
		if _black_hole_timer <= 0.0:
			_black_hole_timer = randf_range(26.0, 34.0)
			_spawn_black_hole_portal(entities_root, forward_speed)


func _spawn_random_pickup(entities_root: Node3D, forward_speed: float) -> void:
	var pos := Vector3(
		randf_range(-6.2, 6.2),
		randf_range(-3.6, 4.6),
		SPAWN_Z
	)
	var roll: float = randf()
	var kind: SpaceEntity3D.Kind = SpaceEntity3D.Kind.ORB_ENERGY
	if roll < 0.42:
		kind = SpaceEntity3D.Kind.ORB_ENERGY
	elif roll < 0.58:
		kind = SpaceEntity3D.Kind.ORB_HYPER_CORE
	elif roll < 0.68:
		kind = SpaceEntity3D.Kind.ORB_SHIELD
	else:
		kind = _pick_weapon_or_hyper_kind()

	var orb := SpaceEntity3D.new()
	entities_root.add_child(orb)
	orb.setup_entity(kind, pos, forward_speed, 1.15, 1)


func _pick_weapon_or_hyper_kind() -> SpaceEntity3D.Kind:
	return SpaceEntity3D.pick_random_weapon_orb_kind()


func _spawn_black_hole_portal(entities_root: Node3D, forward_speed: float) -> void:
	var pos := Vector3(
		randf_range(-3.5, 3.5),
		randf_range(-1.5, 2.5),
		SPAWN_Z - 15.0
	)
	var bh := SpaceEntity3D.new()
	entities_root.add_child(bh)
	bh.setup_entity(SpaceEntity3D.Kind.BLACK_HOLE_PORTAL, pos, forward_speed, 4.6, 1)


func _update_tunnel_spawns(delta: float, entities_root: Node3D, forward_speed: float) -> void:
	# Внутри 3D Гипер-туннеля спавним спиральные ленты сфер, кристаллов и Кольца Гипер-Ускорения!
	_tunnel_ribbon_timer -= delta
	if _tunnel_ribbon_timer > 0.0:
		return
	_tunnel_ribbon_timer = 0.16
	_tunnel_angle += 0.52
	_tunnel_ring_step += 1

	var rad: float = 3.8
	var pos := Vector3(
		cos(_tunnel_angle) * rad,
		sin(_tunnel_angle) * rad * 0.78 + 0.5,
		TUNNEL_SPAWN_Z
	)

	if _tunnel_ring_step % 11 == 0:
		var gate := SpaceEntity3D.new()
		entities_root.add_child(gate)
		gate.setup_entity(SpaceEntity3D.Kind.BOOST_RING_3D, pos, forward_speed * 1.25, 3.15, 1)

	var kind: SpaceEntity3D.Kind = SpaceEntity3D.Kind.ORB_ENERGY
	var r: float = randf()
	if r < 0.18:
		kind = _pick_weapon_or_hyper_kind()
	elif r < 0.34:
		kind = SpaceEntity3D.Kind.ORB_HYPER_CORE
	elif r < 0.58:
		kind = SpaceEntity3D.Kind.ORB_QUANTUM_CRYSTAL

	var orb := SpaceEntity3D.new()
	entities_root.add_child(orb)
	orb.setup_entity(kind, pos, forward_speed * 1.25, 1.25, 1)
