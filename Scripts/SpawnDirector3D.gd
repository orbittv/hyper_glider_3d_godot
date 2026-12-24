class_name SpawnDirector3D
extends RefCounted

## Боевой 3D-режиссёр спавна объектов:
## - Генерирует потоки различных 3D-метеоритов (малые, средние, гигантские валуны, плазменные бомбы, кристаллы),
## - Выстраивает метеоритные арки/кольца и коридоры,
## - Спавнит энергетические сферы, щиты, капсулы спецоружия и порталы 3D Чёрных дыр,
## - Внутри 3D Гипер-туннеля выстраивает спиральные ленты энергетических сфер и бонусов!

const SPAWN_Z: float = -168.0
const TUNNEL_SPAWN_Z: float = -135.0

var _meteor_timer: float = 0.75
var _orb_timer: float = 1.5
var _pattern_timer: float = 7.4
var _black_hole_timer: float = 46.0
var _tunnel_ribbon_timer: float = 0.22
var _tunnel_angle: float = 0.0
var _tunnel_ring_step: int = 0
var _slalom_gate_timer: float = 0.75
var _slalom_phase: float = 0.0
var _slalom_step: int = 0
var _pickups_since_weapon: int = 0


func reset_director() -> void:
	_meteor_timer = 0.68
	_orb_timer = 1.35
	_pattern_timer = 7.2
	_black_hole_timer = 46.0
	_tunnel_ribbon_timer = 0.15
	_tunnel_angle = 0.0
	_tunnel_ring_step = 0
	_slalom_gate_timer = 0.55
	_slalom_phase = 0.0
	_slalom_step = 0
	_pickups_since_weapon = 0


func reset_black_hole_timer(min_sec: float = 52.0, max_sec: float = 70.0) -> void:
	_black_hole_timer = randf_range(min_sec, max_sec)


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
	# Воздушный баланс космоса: просторный экран с видом на звёзды и планеты, плавный рост плотности без завалов камнями
	var wave_step: float = 0.048 if is_assault_mode else 0.042
	var raw_intensity: float = (1.18 if is_assault_mode else 1.0) * (1.0 + float(wave_num - 1) * wave_step)
	var max_cap: float = 1.80 if is_assault_mode else 1.60
	var meteor_intensity: float = clampf(raw_intensity, 1.0, max_cap) * (0.34 if has_active_boss else 1.0)
	var pattern_intensity: float = clampf(raw_intensity, 1.0, 1.42)

	# 1. Одиночные (и с 4-й волны редкие разнесённые парные) 3D-метеориты и элитные корабли
	_meteor_timer -= delta * meteor_intensity
	if _meteor_timer <= 0.0:
		_meteor_timer = randf_range(0.62, 1.02)
		var first_x: float = _spawn_random_meteor(entities_root, wave_num, forward_speed)
		var pair_chance: float = clampf(float(wave_num - 3) * 0.025, 0.0, 0.22)
		if not has_active_boss and wave_num >= 4 and randf() < pair_chance:
			var opp_x: float = clampf(-first_x + randf_range(-2.2, 2.2), -7.0, 7.0)
			_spawn_random_meteor(entities_root, wave_num, forward_speed, SPAWN_Z - randf_range(16.0, 26.0), opp_x)

	# 2. Фигурные 3D-паттерны (на паузе во время дуэли с 3D-Боссом; дают короткую паузу основному потоку, чтобы не наслаиваться!)
	if not has_active_boss:
		_pattern_timer -= delta
		if _pattern_timer <= 0.0:
			_pattern_timer = randf_range(7.4, 10.4) / pattern_intensity
			_meteor_timer = maxf(_meteor_timer, 1.15)
			var pat_count: int = 5 if wave_num >= 2 else 4
			var pat: int = randi() % pat_count
			if pat == 0:
				_spawn_meteor_ring_gate(entities_root, wave_num, forward_speed)
			elif pat == 1:
				_spawn_diagonal_asteroid_wall(entities_root, wave_num, forward_speed)
			elif pat == 2:
				_spawn_plasma_cluster(entities_root, wave_num, forward_speed)
			elif pat == 3:
				_spawn_interceptor_squadron(entities_root, wave_num, forward_speed)
			else:
				_spawn_laser_barrier_gate(entities_root, wave_num, forward_speed)

	# 3. Энергетические сферы и капсулы вооружения (щедро держат боевой ритм и арсенал в тонусе!)
	_orb_timer -= delta
	if _orb_timer <= 0.0:
		_orb_timer = randf_range(1.25, 1.95)
		_spawn_random_pickup(entities_root, forward_speed)

	# 4. Портал 3D Чёрной дыры (редкое зрелищное событие, не спавнится во время боя с Боссом!)
	if not has_active_black_hole and not has_active_boss:
		_black_hole_timer -= delta
		if _black_hole_timer <= 0.0:
			_black_hole_timer = randf_range(54.0, 72.0)
			_spawn_black_hole_portal(entities_root, forward_speed)


func _spawn_random_meteor(
	entities_root: Node3D,
	wave_num: int,
	forward_speed: float,
	custom_z: float = SPAWN_Z,
	override_x: float = -999.0
) -> float:
	var spawn_x: float = override_x if override_x > -900.0 else randf_range(-7.0, 7.0)
	var pos := Vector3(
		spawn_x,
		randf_range(-4.1, 4.9),
		custom_z
	)

	var roll: float = randf()
	var kind: SpaceEntity3D.Kind = SpaceEntity3D.Kind.METEOR_ROCK
	var rad: float = randf_range(0.88, 1.55)
	# На высоких волнах (9..32+) вместо спама камней плавно растёт доля элитных Снайперов, Перехватчиков и Золотых бомб
	var elite_ratio: float = clampf(float(maxi(0, wave_num - 8)) / 24.0, 0.0, 1.0)
	var gold_cut: float = 0.22 + elite_ratio * 0.04
	var crystal_cut: float = gold_cut + 0.13
	var enemy_cut: float = crystal_cut + (0.14 if wave_num == 1 else 0.20) + elite_ratio * 0.10
	var sniper_share: float = 0.30 + elite_ratio * 0.22

	if roll < 0.14:
		kind = SpaceEntity3D.Kind.METEOR_PLASMA_GREEN
		rad = randf_range(1.18, 1.58)
	elif roll < gold_cut:
		kind = SpaceEntity3D.Kind.METEOR_PLASMA_GOLD
		rad = randf_range(1.30, 1.72)
	elif roll < crystal_cut:
		kind = SpaceEntity3D.Kind.METEOR_CRYSTAL
		rad = randf_range(1.12, 1.55)
	elif roll < enemy_cut:
		if wave_num >= 3 and randf() < sniper_share:
			kind = SpaceEntity3D.Kind.ENEMY_SNIPER_3D
			rad = 1.68
		else:
			kind = SpaceEntity3D.Kind.ENEMY_INTERCEPTOR
			rad = 1.55
	elif wave_num >= 3 and roll > 0.93:
		# Крупный валун (компактнее прежнего, не закрывает пол-экрана космоса!)
		rad = randf_range(1.85, 2.35)

	var ent := SpaceEntity3D.new()
	entities_root.add_child(ent)
	ent.setup_entity(kind, pos, forward_speed * randf_range(0.94, 1.08), rad, wave_num)
	return spawn_x


func _spawn_meteor_ring_gate(entities_root: Node3D, wave_num: int, forward_speed: float) -> void:
	var center_x: float = randf_range(-2.4, 2.4)
	var center_y: float = randf_range(-1.1, 1.8)
	var ring_r: float = 4.75
	var count: int = 6

	for i: int in range(count):
		var angle: float = (float(i) / float(count)) * TAU
		var pos := Vector3(
			clampf(center_x + cos(angle) * ring_r, -7.4, 7.4),
			clampf(center_y + sin(angle) * ring_r, -4.4, 5.4),
			SPAWN_Z - float(i % 2) * 3.0
		)
		var ent := SpaceEntity3D.new()
		entities_root.add_child(ent)
		ent.setup_entity(SpaceEntity3D.Kind.METEOR_ROCK, pos, forward_speed, 1.05, wave_num)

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
	for i: int in range(4):
		var t: float = float(i) / 3.0 - 0.5
		var pos := Vector3(
			t * 10.8 * dir_sign,
			t * 6.4,
			SPAWN_Z - float(i) * 6.8
		)
		var ent := SpaceEntity3D.new()
		entities_root.add_child(ent)
		var k: SpaceEntity3D.Kind = SpaceEntity3D.Kind.METEOR_PLASMA_GREEN if i == 1 else SpaceEntity3D.Kind.METEOR_ROCK
		ent.setup_entity(k, pos, forward_speed, 1.25, wave_num)


func _spawn_plasma_cluster(entities_root: Node3D, wave_num: int, forward_speed: float) -> void:
	var cx: float = randf_range(-3.6, 3.6)
	var cy: float = randf_range(-2.0, 2.5)

	var bomb := SpaceEntity3D.new()
	entities_root.add_child(bomb)
	var b_kind: SpaceEntity3D.Kind = SpaceEntity3D.Kind.METEOR_PLASMA_GOLD if randf() < 0.45 else SpaceEntity3D.Kind.METEOR_PLASMA_GREEN
	bomb.setup_entity(b_kind, Vector3(cx, cy, SPAWN_Z), forward_speed, 1.55, wave_num)

	for offset: Vector3 in [Vector3(-2.7, 1.2, -4.5), Vector3(2.7, -1.2, -4.5)]:
		var rock := SpaceEntity3D.new()
		entities_root.add_child(rock)
		rock.setup_entity(
			SpaceEntity3D.Kind.METEOR_ROCK,
			Vector3(clampf(cx + offset.x, -7.2, 7.2), clampf(cy + offset.y, -4.4, 5.4), SPAWN_Z + offset.z),
			forward_speed,
			1.08,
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


func _spawn_laser_barrier_gate(entities_root: Node3D, wave_num: int, forward_speed: float) -> void:
	var cx: float = randf_range(-2.5, 2.5)
	var cy: float = randf_range(-1.3, 1.9)
	var half_span: float = randf_range(2.85, 3.35)

	var gate := SpaceEntity3D.new()
	entities_root.add_child(gate)
	gate.setup_entity(SpaceEntity3D.Kind.LASER_BARRIER_GATE, Vector3(cx, cy, SPAWN_Z), forward_speed, half_span, wave_num)

	# Награда на безопасной траектории облёта (или за прорыв 360°-Бочкой / снос пилона!)
	var perp := Vector2(-sin(gate.barrier_angle), cos(gate.barrier_angle))
	var side_s: float = -1.0 if (cy > 0.4 and perp.y > 0.0) else 1.0
	var bonus_pos := Vector3(
		clampf(cx + perp.x * 2.35 * side_s, -5.6, 5.6),
		clampf(cy + perp.y * 2.35 * side_s, -3.2, 3.6),
		SPAWN_Z - 2.5
	)
	var reward_orb := SpaceEntity3D.new()
	entities_root.add_child(reward_orb)
	var r_kind: SpaceEntity3D.Kind = _pick_weapon_or_hyper_kind() if randf() < 0.55 else SpaceEntity3D.Kind.ORB_HYPER_CORE
	reward_orb.setup_entity(r_kind, bonus_pos, forward_speed, 1.15, wave_num)

	# На волнах 8+ иногда выстраивается двойной встречный лазерный шлюз (шикана)
	if wave_num >= 8 and randf() < 0.38:
		var gate2 := SpaceEntity3D.new()
		entities_root.add_child(gate2)
		gate2.setup_entity(
			SpaceEntity3D.Kind.LASER_BARRIER_GATE,
			Vector3(clampf(-cx, -2.6, 2.6), clampf(-cy * 0.7, -1.5, 1.8), SPAWN_Z - 23.0),
			forward_speed,
			half_span,
			wave_num
		)
		gate2.barrier_angle = gate.barrier_angle + PI * 0.5
		if gate2.get_child_count() > 0:
			var vr := gate2.get_child(0) as Node3D
			if vr != null:
				vr.rotation.z = gate2.barrier_angle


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
	# В «Охоте на Боссов» во время дуэли летят очень редкие одиночные камни/бомбы и капсулы снабжения (чистая арена!)
	if has_active_boss:
		_meteor_timer -= delta * 0.36
		if _meteor_timer <= 0.0:
			_meteor_timer = randf_range(1.15, 1.80)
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
	# В «Гипер-Слаломе 3D» просторная скоростная трасса из Колец Ускорения с аккуратными пилонами снаружи коридора
	var slalom_tempo: float = clampf(1.0 + float(wave_num - 1) * 0.04, 1.0, 1.48) * (0.45 if has_active_boss else 1.0)
	_slalom_gate_timer -= delta * slalom_tempo
	if _slalom_gate_timer <= 0.0:
		_slalom_gate_timer = randf_range(1.32, 1.68)
		_slalom_step += 1
		_slalom_phase += randf_range(0.68, 1.08)
		var gx: float = clampf(sin(_slalom_phase) * 4.5, -5.2, 5.2)
		var gy: float = clampf(cos(_slalom_phase * 0.76) * 2.0 + 0.35, -2.6, 2.8)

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
			var pylon_x: float = clampf(gx + flank_sign * 4.95, -7.2, 7.2)
			var pylon_y: float = clampf(gy + randf_range(-1.2, 1.2), -4.1, 4.9)
			var pylon := SpaceEntity3D.new()
			entities_root.add_child(pylon)
			var p_kind: SpaceEntity3D.Kind = SpaceEntity3D.Kind.METEOR_ROCK
			var p_rad: float = 1.25
			if _slalom_step % 5 == 0 and wave_num >= 3:
				p_kind = SpaceEntity3D.Kind.ENEMY_SNIPER_3D
				p_rad = 1.68
			elif _slalom_step % 4 == 0:
				p_kind = SpaceEntity3D.Kind.METEOR_PLASMA_GOLD if randf() < 0.4 else SpaceEntity3D.Kind.METEOR_PLASMA_GREEN
				p_rad = 1.45
			elif _slalom_step % 3 == 0:
				p_kind = SpaceEntity3D.Kind.METEOR_CRYSTAL
				p_rad = 1.30
			pylon.setup_entity(p_kind, Vector3(pylon_x, pylon_y, SPAWN_Z - 4.0), forward_speed, p_rad, wave_num)

	# Редкие одиночные объекты вдали, чтобы космос в Гипер-Слаломе оставался чистым и просторным
	_meteor_timer -= delta * (0.25 if has_active_boss else 0.38)
	if _meteor_timer <= 0.0:
		_meteor_timer = randf_range(1.10, 1.65)
		_spawn_random_meteor(entities_root, wave_num, forward_speed, SPAWN_Z - 14.0)

	_orb_timer -= delta
	if _orb_timer <= 0.0:
		_orb_timer = randf_range(2.1, 3.2)
		_spawn_random_pickup(entities_root, forward_speed)

	if not has_active_black_hole and not has_active_boss:
		_black_hole_timer -= delta
		if _black_hole_timer <= 0.0:
			_black_hole_timer = randf_range(52.0, 68.0)
			_spawn_black_hole_portal(entities_root, forward_speed)


func _spawn_random_pickup(entities_root: Node3D, forward_speed: float) -> void:
	var pos := Vector3(
		randf_range(-5.2, 5.2),
		randf_range(-3.0, 3.6),
		SPAWN_Z
	)
	var roll: float = randf()
	var kind: SpaceEntity3D.Kind = SpaceEntity3D.Kind.ORB_ENERGY
	if _pickups_since_weapon >= 2 or roll >= 0.52:
		kind = _pick_weapon_or_hyper_kind()
		_pickups_since_weapon = 0
	elif roll < 0.28:
		kind = SpaceEntity3D.Kind.ORB_ENERGY
		_pickups_since_weapon += 1
	elif roll < 0.42:
		kind = SpaceEntity3D.Kind.ORB_HYPER_CORE
		_pickups_since_weapon += 1
	else:
		kind = SpaceEntity3D.Kind.ORB_SHIELD
		_pickups_since_weapon += 1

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
