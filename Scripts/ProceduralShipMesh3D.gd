class_name ProceduralShipMesh3D
extends RefCounted

## Процедурный генератор гранёных 3D ArrayMesh для космического глайдера игрока,
## 4-х обвесов корпуса, вражеских кораблей (Перехватчик, Снайпер) и всех 4-х 3D-Боссов.
## Объединяет элементы в минимальное число поверхностей (Draw Calls) с гарантированно
## корректными внешними нормалями (CW-обход Godot 4) и чёткими sci-fi фасками.

static var _cache: Dictionary = {}


static func clear_static_caches() -> void:
	_cache.clear()


static func _add_outward_tri(
	st: SurfaceTool,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	center_ref: Vector3
) -> void:
	# В Godot 4 лицевая грань имеет CW-обход (внешняя нормаль = (v2 - v0) x (v1 - v0))
	var n: Vector3 = (v2 - v0).cross(v1 - v0)
	var tri_c: Vector3 = (v0 + v1 + v2) * (1.0 / 3.0)
	if n.dot(tri_c - center_ref) < 0.0:
		var tmp: Vector3 = v1
		v1 = v2
		v2 = tmp
		n = -n
	var n_len: float = n.length()
	if n_len < 0.00001:
		return
	n /= n_len
	st.set_normal(n)
	st.add_vertex(v0)
	st.set_normal(n)
	st.add_vertex(v1)
	st.set_normal(n)
	st.add_vertex(v2)


static func _add_quad(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	center_ref: Vector3
) -> void:
	_add_outward_tri(st, a, b, c, center_ref)
	_add_outward_tri(st, a, c, d, center_ref)


static func _make_oct_ring(z: float, rx: float, ry_top: float, ry_bot: float, y_off: float, bevel: float, x_off: float = 0.0) -> Array[Vector3]:
	var bx: float = rx * clampf(bevel, 0.25, 0.92)
	var by_t: float = ry_top * clampf(bevel, 0.25, 0.92)
	var by_b: float = ry_bot * clampf(bevel, 0.25, 0.92)
	return [
		Vector3(x_off - bx, y_off + ry_top, z),
		Vector3(x_off + bx, y_off + ry_top, z),
		Vector3(x_off + rx, y_off + by_t, z),
		Vector3(x_off + rx, y_off - by_b, z),
		Vector3(x_off + bx, y_off - ry_bot, z),
		Vector3(x_off - bx, y_off - ry_bot, z),
		Vector3(x_off - rx, y_off - by_b, z),
		Vector3(x_off - rx, y_off + by_t, z)
	]


static func _add_lofted_hull(st: SurfaceTool, sections: Array, x_off: float = 0.0, mirror_x: bool = false) -> void:
	var sides: Array[float] = [-1.0, 1.0]
	if not mirror_x:
		sides = [1.0]
	for s_mul: float in sides:
		var xo: float = x_off * s_mul
		var rings: Array = []
		var centers: Array[Vector3] = []
		for sec_var: Variant in sections:
			var sec: Dictionary = sec_var as Dictionary
			var z: float = float(sec.get("z", 0.0))
			var rx: float = float(sec.get("rx", 0.1))
			var ry_t: float = float(sec.get("ry_top", 0.1))
			var ry_b: float = float(sec.get("ry_bot", ry_t))
			var yo: float = float(sec.get("y_off", 0.0))
			var bev: float = float(sec.get("bevel", 0.62))
			rings.append(_make_oct_ring(z, rx, ry_t, ry_b, yo, bev, xo))
			centers.append(Vector3(xo, yo + (ry_t - ry_b) * 0.2, z))

		var r_count: int = rings.size()
		for i: int in range(r_count - 1):
			var r0: Array[Vector3] = rings[i]
			var r1: Array[Vector3] = rings[i + 1]
			var seg_c: Vector3 = (centers[i] + centers[i + 1]) * 0.5
			for k: int in range(8):
				var kn: int = (k + 1) % 8
				_add_quad(st, r0[k], r0[kn], r1[kn], r1[k], seg_c)

		# Передняя и задняя торцевые крышки
		if r_count >= 2:
			var first_r: Array[Vector3] = rings[0]
			var first_c: Vector3 = centers[0]
			var first_ref: Vector3 = centers[1]
			for k: int in range(8):
				_add_outward_tri(st, first_c, first_r[k], first_r[(k + 1) % 8], first_ref)

			var last_r: Array[Vector3] = rings[r_count - 1]
			var last_c: Vector3 = centers[r_count - 1]
			var last_ref: Vector3 = centers[r_count - 2]
			for k: int in range(8):
				_add_outward_tri(st, last_c, last_r[k], last_r[(k + 1) % 8], last_ref)


static func _add_swept_wing(
	st: SurfaceTool,
	root_x: float,
	tip_x: float,
	root_z_front: float,
	root_z_back: float,
	tip_z_front: float,
	tip_z_back: float,
	root_y: float,
	tip_y: float,
	root_thick: float,
	tip_thick: float,
	mirror_x: bool = true
) -> void:
	var sides: Array[float] = [-1.0, 1.0]
	if not mirror_x:
		sides = [1.0]
	for s_mul: float in sides:
		var rx: float = root_x * s_mul
		var tx: float = tip_x * s_mul
		var r_mid_z1: float = lerpf(root_z_front, root_z_back, 0.30)
		var r_mid_z2: float = lerpf(root_z_front, root_z_back, 0.72)
		var t_mid_z1: float = lerpf(tip_z_front, tip_z_back, 0.32)
		var t_mid_z2: float = lerpf(tip_z_front, tip_z_back, 0.72)
		var rh: float = root_thick * 0.5
		var th: float = tip_thick * 0.5

		# 6-точечный аэродинамический профиль (острая передняя и задняя кромки + гранёный верх/низ)
		var root_ring: Array[Vector3] = [
			Vector3(rx, root_y, root_z_front),
			Vector3(rx, root_y + rh, r_mid_z1),
			Vector3(rx, root_y + rh * 0.75, r_mid_z2),
			Vector3(rx, root_y, root_z_back),
			Vector3(rx, root_y - rh * 0.65, r_mid_z2),
			Vector3(rx, root_y - rh * 0.85, r_mid_z1)
		]
		var tip_ring: Array[Vector3] = [
			Vector3(tx, tip_y, tip_z_front),
			Vector3(tx, tip_y + th, t_mid_z1),
			Vector3(tx, tip_y + th * 0.75, t_mid_z2),
			Vector3(tx, tip_y, tip_z_back),
			Vector3(tx, tip_y - th * 0.65, t_mid_z2),
			Vector3(tx, tip_y - th * 0.85, t_mid_z1)
		]

		var wing_c := Vector3((rx + tx) * 0.5, (root_y + tip_y) * 0.5, (root_z_front + root_z_back + tip_z_front + tip_z_back) * 0.25)
		for k: int in range(6):
			var kn: int = (k + 1) % 6
			_add_quad(st, root_ring[k], root_ring[kn], tip_ring[kn], tip_ring[k], wing_c)

		var tip_c := Vector3(tx, tip_y, (tip_z_front + tip_z_back) * 0.5)
		var root_c := Vector3(rx, root_y, (root_z_front + root_z_back) * 0.5)
		for k: int in range(6):
			var kn: int = (k + 1) % 6
			_add_outward_tri(st, tip_c, tip_ring[k], tip_ring[kn], root_c)
			_add_outward_tri(st, root_c, root_ring[k], root_ring[kn], tip_c)


static func _add_beveled_fin(
	st: SurfaceTool,
	base_x: float,
	top_x: float,
	base_y: float,
	top_y: float,
	base_z_front: float,
	base_z_back: float,
	top_z_front: float,
	top_z_back: float,
	base_thick: float,
	top_thick: float,
	mirror_x: bool = true
) -> void:
	var sides: Array[float] = [-1.0, 1.0]
	if not mirror_x:
		sides = [1.0]
	for s_mul: float in sides:
		var bx: float = base_x * s_mul
		var tx: float = top_x * s_mul
		var bm_z: float = lerpf(base_z_front, base_z_back, 0.45)
		var tm_z: float = lerpf(top_z_front, top_z_back, 0.45)
		var bh: float = base_thick * 0.5
		var th: float = top_thick * 0.5

		# Ромбовидный 4-гранный профиль киля/стабилизатора
		var base_ring: Array[Vector3] = [
			Vector3(bx, base_y, base_z_front),
			Vector3(bx + bh, base_y, bm_z),
			Vector3(bx, base_y, base_z_back),
			Vector3(bx - bh, base_y, bm_z)
		]
		var top_ring: Array[Vector3] = [
			Vector3(tx, top_y, top_z_front),
			Vector3(tx + th, top_y, tm_z),
			Vector3(tx, top_y, top_z_back),
			Vector3(tx - th, top_y, tm_z)
		]

		var fin_c := Vector3((bx + tx) * 0.5, (base_y + top_y) * 0.5, (base_z_front + base_z_back + top_z_front + top_z_back) * 0.25)
		for k: int in range(4):
			var kn: int = (k + 1) % 4
			_add_quad(st, base_ring[k], base_ring[kn], top_ring[kn], top_ring[k], fin_c)

		var top_c := Vector3(tx, top_y, (top_z_front + top_z_back) * 0.5)
		var base_c := Vector3(bx, base_y, (base_z_front + base_z_back) * 0.5)
		for k: int in range(4):
			var kn: int = (k + 1) % 4
			_add_outward_tri(st, top_c, top_ring[k], top_ring[kn], base_c)
			_add_outward_tri(st, base_c, base_ring[k], base_ring[kn], top_c)


static func _add_chamfered_pod(
	st: SurfaceTool,
	center: Vector3,
	size: Vector3,
	taper_front: float = 0.72,
	taper_back: float = 0.80,
	mirror_x: bool = false
) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var secs: Array = [
		{"z": center.z - hz, "rx": hx * taper_front, "ry_top": hy * taper_front, "ry_bot": hy * taper_front, "y_off": center.y, "bevel": 0.62},
		{"z": center.z - hz * 0.55, "rx": hx, "ry_top": hy, "ry_bot": hy, "y_off": center.y, "bevel": 0.68},
		{"z": center.z + hz * 0.55, "rx": hx, "ry_top": hy, "ry_bot": hy, "y_off": center.y, "bevel": 0.68},
		{"z": center.z + hz, "rx": hx * taper_back, "ry_top": hy * taper_back, "ry_bot": hy * taper_back, "y_off": center.y, "bevel": 0.62}
	]
	_add_lofted_hull(st, secs, center.x, mirror_x)


# ==============================================================================
# ГЛАЙДЕР ИГРОКА (нос направлен строго в -Z, сопла в +Z)
# ==============================================================================

static func get_glider_meshes() -> Dictionary:
	if _cache.has("glider"):
		return _cache["glider"] as Dictionary

	# 1. Основная броня (фюзеляж с гранёным носом + стреловидные аэродинамические крылья)
	var st_hull := SurfaceTool.new()
	st_hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lofted_hull(st_hull, [
		{"z": -2.84, "rx": 0.03, "ry_top": 0.025, "ry_bot": 0.025, "y_off": -0.02, "bevel": 0.60},
		{"z": -1.85, "rx": 0.30, "ry_top": 0.14, "ry_bot": 0.11, "y_off": -0.01, "bevel": 0.62},
		{"z": -0.85, "rx": 0.48, "ry_top": 0.24, "ry_bot": 0.19, "y_off": 0.0, "bevel": 0.66},
		{"z": 0.45, "rx": 0.52, "ry_top": 0.23, "ry_bot": 0.20, "y_off": 0.0, "bevel": 0.68},
		{"z": 1.15, "rx": 0.44, "ry_top": 0.18, "ry_bot": 0.16, "y_off": 0.0, "bevel": 0.64}
	])
	# Основные стреловидные крылья с острой передней кромкой
	_add_swept_wing(st_hull, 0.44, 2.12, -0.58, 0.62, 0.14, 0.84, -0.02, -0.07, 0.16, 0.07, true)
	# Передние наплывы-корни крыльев (LERX) для хищного силуэта истребителя
	_add_swept_wing(st_hull, 0.32, 0.88, -1.48, -0.42, -0.68, -0.15, -0.02, -0.03, 0.14, 0.08, true)

	# 2. Тёмная броня (V-образные хвостовые кили + законцовки-винглеты + боковые воздухозаборники)
	var st_dark := SurfaceTool.new()
	st_dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Наклонные V-tail стабилизаторы
	_add_beveled_fin(st_dark, 0.46, 0.78, 0.12, 0.76, 0.08, 0.98, 0.48, 1.06, 0.11, 0.055, true)
	# Угловые винглеты на концах крыльев
	_add_beveled_fin(st_dark, 2.08, 2.26, -0.08, 0.34, 0.14, 0.82, 0.34, 0.88, 0.085, 0.045, true)
	# Боковые кожухи двигателей/воздухозаборников
	_add_chamfered_pod(st_dark, Vector3(0.46, -0.04, 0.64), Vector3(0.24, 0.24, 1.08), 0.75, 0.85, true)

	# 3. Гранёный кокпит пилота (истребительный многогранный фонарь)
	var st_cockpit := SurfaceTool.new()
	st_cockpit.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lofted_hull(st_cockpit, [
		{"z": -1.36, "rx": 0.05, "ry_top": 0.03, "ry_bot": 0.02, "y_off": 0.15, "bevel": 0.55},
		{"z": -0.88, "rx": 0.24, "ry_top": 0.18, "ry_bot": 0.04, "y_off": 0.20, "bevel": 0.58},
		{"z": -0.32, "rx": 0.26, "ry_top": 0.19, "ry_bot": 0.04, "y_off": 0.21, "bevel": 0.58},
		{"z": 0.16, "rx": 0.12, "ry_top": 0.08, "ry_bot": 0.03, "y_off": 0.17, "bevel": 0.55}
	])

	# 4. Неоновые световоды (кромки крыльев + вершины V-килей + габариты винглетов)
	var st_neon := SurfaceTool.new()
	st_neon.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_swept_wing(st_neon, 0.50, 2.08, -0.60, -0.46, 0.12, 0.24, 0.03, -0.03, 0.055, 0.04, true)
	_add_beveled_fin(st_neon, 0.76, 0.81, 0.73, 0.80, 0.48, 1.04, 0.50, 1.06, 0.075, 0.06, true)
	_add_beveled_fin(st_neon, 2.24, 2.29, 0.31, 0.38, 0.34, 0.86, 0.36, 0.88, 0.065, 0.05, true)

	# 5. Микро-детализация для высокого режима графики (High / МАКС)
	var st_high := SurfaceTool.new()
	st_high.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Подкрыльевые пилоны вооружения и кормовые ребра радиаторов
	_add_beveled_fin(st_high, 1.05, 1.05, -0.15, -0.02, -0.35, 0.25, -0.25, 0.20, 0.08, 0.06, true)
	_add_chamfered_pod(st_high, Vector3(0.24, 0.22, 0.74), Vector3(0.11, 0.07, 0.52), 0.70, 0.70, true)
	_add_chamfered_pod(st_high, Vector3(0.0, -0.21, -0.30), Vector3(0.22, 0.08, 1.40), 0.55, 0.65, false)

	var res: Dictionary = {
		"hull": st_hull.commit(),
		"dark": st_dark.commit(),
		"cockpit": st_cockpit.commit(),
		"neon": st_neon.commit(),
		"high_detail": st_high.commit()
	}
	_cache["glider"] = res
	return res


static func get_wing_drone_meshes() -> Dictionary:
	if _cache.has("wing_drone"):
		return _cache["wing_drone"] as Dictionary

	# 1. Основная гранёная броня боевого модуля (клиновидный корпус + стреловидные мини-крылья, нос в -Z)
	var st_hull := SurfaceTool.new()
	st_hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lofted_hull(st_hull, [
		{"z": -0.74, "rx": 0.04, "ry_top": 0.03, "ry_bot": 0.03, "y_off": 0.0, "bevel": 0.58},
		{"z": -0.32, "rx": 0.24, "ry_top": 0.13, "ry_bot": 0.10, "y_off": 0.0, "bevel": 0.62},
		{"z": 0.22, "rx": 0.28, "ry_top": 0.14, "ry_bot": 0.11, "y_off": 0.0, "bevel": 0.66},
		{"z": 0.54, "rx": 0.18, "ry_top": 0.10, "ry_bot": 0.09, "y_off": 0.0, "bevel": 0.62}
	])
	# Хищные стреловидные боевые крылышки
	_add_swept_wing(st_hull, 0.22, 0.64, -0.26, 0.34, 0.08, 0.44, 0.0, -0.05, 0.11, 0.045, true)

	# 2. Тёмная оружейная броня (спаренные передние плазменные стволы + наклонные кили-стабилизаторы)
	var st_dark := SurfaceTool.new()
	st_dark.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Спаренные боевые стволы-пушки под носом (-Z)
	_add_chamfered_pod(st_dark, Vector3(0.20, -0.06, -0.52), Vector3(0.10, 0.09, 0.68), 0.58, 0.85, true)
	# Наклонные V-стабилизаторы дрона
	_add_beveled_fin(st_dark, 0.22, 0.38, 0.08, 0.34, -0.04, 0.42, 0.16, 0.48, 0.065, 0.035, true)

	# 3. Неоновые элементы (визор целеуказания на носу + световоды кромок крыльев + спинной реактор)
	var st_neon := SurfaceTool.new()
	st_neon.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_chamfered_pod(st_neon, Vector3(0.0, 0.12, -0.26), Vector3(0.28, 0.055, 0.24), 0.55, 0.82, false)
	_add_swept_wing(st_neon, 0.25, 0.62, -0.27, -0.18, 0.07, 0.15, 0.035, -0.02, 0.038, 0.028, true)
	_add_chamfered_pod(st_neon, Vector3(0.20, -0.06, -0.84), Vector3(0.07, 0.06, 0.08), 0.70, 0.85, true)

	var res: Dictionary = {
		"hull": st_hull.commit(),
		"dark": st_dark.commit(),
		"neon": st_neon.commit()
	}
	_cache["wing_drone"] = res
	return res


static func get_glider_kit_meshes(kit_id: int) -> Dictionary:
	var key: String = "kit_%d" % kit_id
	if _cache.has(key):
		return _cache[key] as Dictionary

	var res: Dictionary = {}
	match kit_id:
		1:
			# Корпус 1 («АПЕКС-ПЕРЕХВАТЧИК»): носовые ПГО-канарды + внутренние скоростные кили-лезвия
			var st_h := SurfaceTool.new()
			st_h.begin(Mesh.PRIMITIVE_TRIANGLES)
			_add_swept_wing(st_h, 0.28, 1.04, -1.68, -1.24, -1.32, -1.04, -0.01, -0.06, 0.085, 0.04, true)
			var st_d := SurfaceTool.new()
			st_d.begin(Mesh.PRIMITIVE_TRIANGLES)
			_add_beveled_fin(st_d, 0.25, 0.34, 0.16, 0.64, -0.10, 0.62, 0.18, 0.68, 0.075, 0.04, true)
			var st_n := SurfaceTool.new()
			st_n.begin(Mesh.PRIMITIVE_TRIANGLES)
			_add_swept_wing(st_n, 0.30, 1.02, -1.69, -1.58, -1.33, -1.24, 0.02, -0.04, 0.04, 0.03, true)
			res = {"hull": st_h.commit(), "dark": st_d.commit(), "neon": st_n.commit()}
		2:
			# Корпус 2 («КРЕЙСЕР ТИТАН»): тяжёлые скошенные броне-спонсоны вдоль бортов
			var st_d := SurfaceTool.new()
			st_d.begin(Mesh.PRIMITIVE_TRIANGLES)
			_add_chamfered_pod(st_d, Vector3(0.78, 0.11, -0.06), Vector3(0.44, 0.26, 1.62), 0.62, 0.78, true)
			var st_n := SurfaceTool.new()
			st_n.begin(Mesh.PRIMITIVE_TRIANGLES)
			_add_chamfered_pod(st_n, Vector3(0.94, 0.22, -0.06), Vector3(0.09, 0.07, 1.38), 0.60, 0.60, true)
			res = {"dark": st_d.commit(), "neon": st_n.commit()}
		3:
			# Корпус 3 («ФАНТОМ ОМЕГА»): хищные внешние серповидные перья крыльев
			var st_h := SurfaceTool.new()
			st_h.begin(Mesh.PRIMITIVE_TRIANGLES)
			_add_swept_wing(st_h, 1.82, 2.74, 0.14, 0.66, -0.46, -0.08, 0.02, 0.24, 0.09, 0.04, true)
			var st_n := SurfaceTool.new()
			st_n.begin(Mesh.PRIMITIVE_TRIANGLES)
			_add_swept_wing(st_n, 1.84, 2.72, 0.12, 0.24, -0.48, -0.36, 0.06, 0.26, 0.045, 0.035, true)
			res = {"hull": st_h.commit(), "neon": st_n.commit()}
		_:
			# Корпус 0 («КВАНТ-СТРАЖ»): гранёный спинной гребень стабилизации
			var st_d := SurfaceTool.new()
			st_d.begin(Mesh.PRIMITIVE_TRIANGLES)
			_add_beveled_fin(st_d, 0.0, 0.0, 0.18, 0.36, -0.18, 1.02, 0.05, 0.96, 0.13, 0.055, false)
			var st_n := SurfaceTool.new()
			st_n.begin(Mesh.PRIMITIVE_TRIANGLES)
			_add_beveled_fin(st_n, 0.0, 0.0, 0.34, 0.40, 0.05, 0.96, 0.08, 0.94, 0.06, 0.045, false)
			res = {"dark": st_d.commit(), "neon": st_n.commit()}

	_cache[key] = res
	return res


# ==============================================================================
# ВРАЖЕСКИЕ КОРАБЛИ И 4 3D-БОССА (нос направлен в +Z, навстречу игроку!)
# ==============================================================================

static func get_interceptor_meshes() -> Dictionary:
	if _cache.has("enemy_interceptor"):
		return _cache["enemy_interceptor"] as Dictionary

	var st_h := SurfaceTool.new()
	st_h.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lofted_hull(st_h, [
		{"z": -1.18, "rx": 0.46, "ry_top": 0.20, "ry_bot": 0.18, "y_off": 0.0, "bevel": 0.65},
		{"z": 0.30, "rx": 0.56, "ry_top": 0.26, "ry_bot": 0.22, "y_off": 0.0, "bevel": 0.64},
		{"z": 1.35, "rx": 0.34, "ry_top": 0.16, "ry_bot": 0.13, "y_off": 0.0, "bevel": 0.60},
		{"z": 2.25, "rx": 0.03, "ry_top": 0.025, "ry_bot": 0.025, "y_off": 0.0, "bevel": 0.55}
	])
	# Обратная/агрессивная стреловидность хищного перехватчика
	_add_swept_wing(st_h, 0.48, 1.72, 0.48, -0.68, 0.92, 0.12, 0.0, -0.10, 0.16, 0.06, true)
	_add_beveled_fin(st_h, 0.40, 0.62, 0.14, 0.54, -0.30, -1.05, -0.52, -1.12, 0.09, 0.04, true)

	var st_n := SurfaceTool.new()
	st_n.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_swept_wing(st_n, 0.52, 1.68, 0.50, 0.34, 0.94, 0.78, 0.06, -0.05, 0.055, 0.04, true)

	var res: Dictionary = {"hull": st_h.commit(), "neon": st_n.commit()}
	_cache["enemy_interceptor"] = res
	return res


static func get_sniper_meshes() -> Dictionary:
	if _cache.has("enemy_sniper"):
		return _cache["enemy_sniper"] as Dictionary

	var st_h := SurfaceTool.new()
	st_h.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lofted_hull(st_h, [
		{"z": -1.45, "rx": 0.42, "ry_top": 0.20, "ry_bot": 0.18, "y_off": 0.0, "bevel": 0.64},
		{"z": 0.25, "rx": 0.52, "ry_top": 0.28, "ry_bot": 0.22, "y_off": 0.0, "bevel": 0.60},
		{"z": 1.65, "rx": 0.28, "ry_top": 0.15, "ry_bot": 0.12, "y_off": 0.0, "bevel": 0.58},
		{"z": 2.85, "rx": 0.03, "ry_top": 0.025, "ry_bot": 0.025, "y_off": 0.0, "bevel": 0.55}
	])
	# Узкие кинжальные крылья рельсотрона
	_add_swept_wing(st_h, 0.44, 1.92, 0.72, -0.58, -0.42, -1.12, 0.02, -0.22, 0.15, 0.05, true)
	_add_beveled_fin(st_h, 0.0, 0.0, 0.22, 0.64, 0.75, -0.85, 0.15, -1.05, 0.12, 0.045, false)

	var st_n := SurfaceTool.new()
	st_n.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_swept_wing(st_n, 0.48, 1.86, 0.74, 0.58, -0.40, -0.54, 0.07, -0.18, 0.05, 0.035, true)
	_add_chamfered_pod(st_n, Vector3(0.0, 0.24, 1.15), Vector3(0.09, 0.07, 1.85), 0.45, 0.75, false)

	var res: Dictionary = {"hull": st_h.commit(), "neon": st_n.commit()}
	_cache["enemy_sniper"] = res
	return res


static func get_boss_meshes(archetype: int) -> Dictionary:
	var key: String = "boss_%d" % archetype
	if _cache.has(key):
		return _cache[key] as Dictionary

	var st_h := SurfaceTool.new()
	st_h.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_n := SurfaceTool.new()
	st_n.begin(Mesh.PRIMITIVE_TRIANGLES)

	match archetype:
		1:
			# PHANTOM_SNIPER — хищный стелс-ассасин с двойным носом-рельсотроном и серповидными крыльями
			_add_lofted_hull(st_h, [
				{"z": -2.90, "rx": 1.08, "ry_top": 0.48, "ry_bot": 0.42, "y_off": 0.0, "bevel": 0.62},
				{"z": 0.45, "rx": 1.38, "ry_top": 0.64, "ry_bot": 0.52, "y_off": 0.0, "bevel": 0.60},
				{"z": 2.95, "rx": 0.82, "ry_top": 0.38, "ry_bot": 0.30, "y_off": 0.0, "bevel": 0.56},
				{"z": 5.10, "rx": 0.08, "ry_top": 0.06, "ry_bot": 0.06, "y_off": 0.0, "bevel": 0.55}
			])
			_add_swept_wing(st_h, 1.18, 4.65, 1.65, -1.25, -1.05, -2.55, 0.05, -0.58, 0.44, 0.14, true)
			_add_swept_wing(st_h, 0.95, 2.55, 2.45, 0.85, 3.65, 2.55, -0.08, -0.18, 0.28, 0.10, true)
			_add_beveled_fin(st_h, 0.92, 1.48, 0.42, 1.68, -0.35, -2.35, -1.15, -2.75, 0.24, 0.09, true)
			# Неоновые каналы прицеливания
			_add_swept_wing(st_n, 1.24, 4.52, 1.68, 1.28, -1.02, -1.36, 0.22, -0.45, 0.12, 0.08, true)
			_add_chamfered_pod(st_n, Vector3(0.0, 0.56, 1.75), Vector3(0.24, 0.16, 4.40), 0.40, 0.85, false)

		2:
			# SWARM_CARRIER — массивный двухкорпусный авианосец-катамаран с ангарными отсеками
			_add_lofted_hull(st_h, [
				{"z": -2.55, "rx": 2.05, "ry_top": 0.62, "ry_bot": 0.54, "y_off": 0.05, "bevel": 0.70},
				{"z": 0.35, "rx": 2.35, "ry_top": 0.78, "ry_bot": 0.66, "y_off": 0.05, "bevel": 0.72},
				{"z": 2.35, "rx": 1.65, "ry_top": 0.48, "ry_bot": 0.42, "y_off": 0.0, "bevel": 0.68},
				{"z": 3.05, "rx": 0.75, "ry_top": 0.26, "ry_bot": 0.22, "y_off": 0.0, "bevel": 0.65}
			])
			# Две тяжёлые ангарные гондолы по бокам (x = ±3.45)
			_add_lofted_hull(st_h, [
				{"z": -2.65, "rx": 0.88, "ry_top": 0.56, "ry_bot": 0.50, "y_off": -0.15, "bevel": 0.68},
				{"z": 1.95, "rx": 0.96, "ry_top": 0.62, "ry_bot": 0.54, "y_off": -0.15, "bevel": 0.68},
				{"z": 4.25, "rx": 0.14, "ry_top": 0.12, "ry_bot": 0.10, "y_off": -0.15, "bevel": 0.58}
			], 3.45, true)
			# Мощные броне-перемычки к ангарам
			_add_swept_wing(st_h, 1.85, 3.35, 1.35, -1.65, 1.55, -1.55, 0.0, -0.12, 0.54, 0.44, true)
			# Неоновые направляющие стартовых катапульт
			_add_chamfered_pod(st_n, Vector3(3.45, 0.44, 0.45), Vector3(0.28, 0.14, 4.10), 0.55, 0.80, true)
			_add_chamfered_pod(st_n, Vector3(0.0, 0.74, -0.35), Vector3(1.85, 0.14, 0.36), 0.85, 0.85, false)

		3:
			# OMEGA_DREADNOUGHT — колоссальный флагман с двойными дельта-крыльями и башнями-пилонами
			_add_lofted_hull(st_h, [
				{"z": -2.95, "rx": 1.75, "ry_top": 0.68, "ry_bot": 0.60, "y_off": 0.0, "bevel": 0.66},
				{"z": 0.55, "rx": 2.05, "ry_top": 0.84, "ry_bot": 0.72, "y_off": 0.0, "bevel": 0.66},
				{"z": 2.95, "rx": 1.25, "ry_top": 0.52, "ry_bot": 0.42, "y_off": 0.0, "bevel": 0.62},
				{"z": 4.95, "rx": 0.10, "ry_top": 0.08, "ry_bot": 0.08, "y_off": 0.0, "bevel": 0.58}
			])
			# Двойные массивные дельта-крылья
			_add_swept_wing(st_h, 1.70, 4.85, 2.05, -1.95, 0.45, -1.75, 0.02, -0.25, 0.56, 0.22, true)
			# Надстройка командного мостика и парные боевые башни-пилоны
			_add_chamfered_pod(st_h, Vector3(0.0, 0.86, -0.65), Vector3(1.55, 0.52, 2.35), 0.58, 0.78, false)
			_add_chamfered_pod(st_h, Vector3(3.75, 0.36, 0.35), Vector3(0.84, 0.66, 2.65), 0.45, 0.75, true)
			_add_beveled_fin(st_h, 1.55, 2.15, 0.52, 1.75, -0.45, -2.45, -1.15, -2.75, 0.28, 0.10, true)
			# Золотистые энергоканалы Омеги
			_add_swept_wing(st_n, 1.80, 4.72, 2.08, 1.62, 0.48, 0.12, 0.24, -0.10, 0.14, 0.10, true)
			_add_chamfered_pod(st_n, Vector3(3.75, 0.72, 0.55), Vector3(0.28, 0.16, 2.15), 0.55, 0.75, true)

		_:
			# TITAN_CRUISER — тяжёлый клиновидный крейсер-линкор с угловатыми крыльями и носовым тараном
			_add_lofted_hull(st_h, [
				{"z": -2.75, "rx": 1.55, "ry_top": 0.60, "ry_bot": 0.52, "y_off": 0.0, "bevel": 0.66},
				{"z": 0.45, "rx": 1.82, "ry_top": 0.74, "ry_bot": 0.62, "y_off": 0.0, "bevel": 0.65},
				{"z": 2.75, "rx": 1.08, "ry_top": 0.44, "ry_bot": 0.36, "y_off": 0.0, "bevel": 0.60},
				{"z": 4.65, "rx": 0.09, "ry_top": 0.07, "ry_bot": 0.07, "y_off": 0.0, "bevel": 0.56}
			])
			_add_swept_wing(st_h, 1.50, 4.35, 1.75, -1.65, 0.25, -1.45, 0.0, -0.22, 0.48, 0.18, true)
			_add_chamfered_pod(st_h, Vector3(0.0, 0.74, -0.55), Vector3(1.30, 0.44, 2.05), 0.60, 0.78, false)
			_add_chamfered_pod(st_h, Vector3(2.35, -0.12, 0.95), Vector3(0.54, 0.38, 1.85), 0.50, 0.75, true)
			_add_swept_wing(st_n, 1.58, 4.24, 1.78, 1.38, 0.28, -0.04, 0.20, -0.08, 0.13, 0.09, true)

	var res: Dictionary = {"hull": st_h.commit(), "neon": st_n.commit()}
	_cache[key] = res
	return res
