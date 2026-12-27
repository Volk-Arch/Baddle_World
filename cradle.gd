extends RefCounted
## Early-development arenas outside the city (metres):
##   - `cradle`: narrow training corridor with two pairs of light sliding walls
##     directly within arm reach (high-density touch + load + retinal feedback).
##   - `tilt`: upright book on a neutral horizontal hinge right between both palms.

const CRADLE_ORIGIN := Vector3(45., 0., 90.)
const CRADLE_TILT := -0.36
const CORRIDOR_W := 1.70
const CORRIDOR_H := 2.60
const CORRIDOR_L := 6.20
const GATE1_Z := -0.58
const GATE2_Z := -2.15
const PANEL_W := 0.56
const PANEL_H := 1.35
const PANEL_D := 0.08
const PANEL_Y := 0.86
const PANEL_X0 := 0.34

const TILT_ORIGIN := Vector3(65., 0., 90.)
const TILT_HEAD := -0.38
const SHELF_Y := 0.78
const BOOK_POS := Vector3(0., 1.00, -0.56)
const BOOK_SIZE := Vector3(0.13, 0.34, 0.22)


static func _sliding_panel(f, p: Vector3, paint: String, stripe: String, inner_sign: float) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.set_meta("sound_material", "wood")
	body.set_meta("toy_kind", "panel")
	body.position = p
	body.mass = 0.24
	body.linear_damp = 1.8
	body.angular_damp = 8.0
	body.continuous_cd = true
	body.axis_lock_linear_y = true
	body.axis_lock_linear_z = true
	body.axis_lock_angular_x = true
	body.axis_lock_angular_y = true
	body.axis_lock_angular_z = true
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.15
	body.physics_material_override.bounce = 0.15
	f.add_child(body)
	var shape := BoxShape3D.new()
	shape.size = Vector3(PANEL_W, PANEL_H, PANEL_D)
	f.collider(body, shape)
	f.box(body, Vector3.ZERO, shape.size, paint)
	# Protruding vertical handle near the inner slit so lateral palm sweeps slide the wall easily.
	var hpos := Vector3(inner_sign * (PANEL_W * 0.5 - 0.08), 0.04, PANEL_D * 0.5 + 0.055)
	var hshape := BoxShape3D.new()
	hshape.size = Vector3(0.065, 0.42, 0.11)
	f.collider(body, hshape, hpos)
	f.box(body, hpos, hshape.size, stripe)
	for sx in [-0.18, 0.0, 0.18]:
		f.box(body, Vector3(sx, 0., PANEL_D * 0.505), Vector3(0.055, PANEL_H * 0.92, 0.004), stripe)
		f.box(body, Vector3(sx, 0., -PANEL_D * 0.505), Vector3(0.055, PANEL_H * 0.92, 0.004), stripe)
	return body


static func build_cradle(town) -> Array[RigidBody3D]:
	var f = town.f
	town.env.fog_enabled = false
	town.sun.rotation_degrees = Vector3(-72, 12, 0)
	town.sun.directional_shadow_max_distance = 10.
	town.fill.rotation_degrees = Vector3(-28, 175, 0)
	var o := CRADLE_ORIGIN
	var zc := -2.2
	f.solid(o + Vector3(0., -0.06, zc), Vector3(CORRIDOR_W + 0.6, 0.12, CORRIDOR_L), "8c908b")
	var ceil_m: MeshInstance3D = f.box(f, o + Vector3(0., CORRIDOR_H + 0.05, zc), Vector3(CORRIDOR_W + 0.6, 0.1, CORRIDOR_L), "eceae2")
	ceil_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1., 1.]:
		f.solid(o + Vector3(side * (CORRIDOR_W * 0.5 + 0.05), CORRIDOR_H * 0.5, zc), Vector3(0.10, CORRIDOR_H, CORRIDOR_L), "d9d6ce")
		for mz in [-0.2, -1.2, -2.6, -3.8]:
			f.box(f, o + Vector3(side * (CORRIDOR_W * 0.5 - 0.004), 1.15, mz), Vector3(0.008, 1.8, 0.09), "99a4ad")
	f.solid(o + Vector3(0., CORRIDOR_H * 0.5, 0.85), Vector3(CORRIDOR_W + 0.4, CORRIDOR_H, 0.10), "d9d6ce")
	f.solid(o + Vector3(0., CORRIDOR_H * 0.5, -5.25), Vector3(CORRIDOR_W + 0.4, CORRIDOR_H, 0.10), "d9d6ce")
	for gz in [GATE1_Z, GATE2_Z]:
		f.solid(o + Vector3(0., 0.03, gz), Vector3(CORRIDOR_W, 0.06, 0.12), "6b655c")
		f.solid(o + Vector3(0., 1.78, gz), Vector3(CORRIDOR_W, 0.10, 0.12), "6b655c")
	var p1_l := _sliding_panel(f, o + Vector3(-PANEL_X0, PANEL_Y, GATE1_Z), "d66048", "fff2d6", 1.0)
	var p1_r := _sliding_panel(f, o + Vector3(PANEL_X0, PANEL_Y, GATE1_Z), "e0823d", "fff2d6", -1.0)
	var p2_l := _sliding_panel(f, o + Vector3(-PANEL_X0, PANEL_Y, GATE2_Z), "277e84", "ffe7a0", 1.0)
	var p2_r := _sliding_panel(f, o + Vector3(PANEL_X0, PANEL_Y, GATE2_Z), "2e9478", "ffe7a0", -1.0)
	f.solid(o + Vector3(0., 0.45, -3.75), Vector3(0.42, 0.90, 0.42), "c49b6c")
	f.box(f, o + Vector3(0., 1.32, -4.45), Vector3(0.32, 1.50, 0.12), "f4b83b")
	var ball: RigidBody3D = f.toy(o + Vector3(0., 0.99, -3.75), 0.17, "ff270d", "ball", true)
	return [p1_l, p1_r, p2_l, p2_r, ball]


static func cradle_geometry(panels: Array[RigidBody3D], robot_pos: Vector3) -> Dictionary:
	return {
		"origin": [CRADLE_ORIGIN.x, CRADLE_ORIGIN.y, CRADLE_ORIGIN.z],
		"gate1_gap": maxf(0., (panels[1].position.x - panels[0].position.x) - PANEL_W),
		"gate2_gap": maxf(0., (panels[3].position.x - panels[2].position.x) - PANEL_W),
		"gate1_x": [panels[0].position.x - CRADLE_ORIGIN.x, panels[1].position.x - CRADLE_ORIGIN.x],
		"gate2_x": [panels[2].position.x - CRADLE_ORIGIN.x, panels[3].position.x - CRADLE_ORIGIN.x],
		"progress_z": CRADLE_ORIGIN.z - robot_pos.z,
	}


static func build_tilt(town) -> RigidBody3D:
	var f = town.f
	town.env.fog_enabled = false
	town.sun.rotation_degrees = Vector3(-74, 8, 0)
	town.sun.directional_shadow_max_distance = 7.
	town.fill.rotation_degrees = Vector3(-28, 180, 0)
	var o := TILT_ORIGIN
	f.solid(o - Vector3.UP * 0.06, Vector3(5.0, 0.12, 5.0), "868987")
	var ceil_m: MeshInstance3D = f.box(f, o + Vector3.UP * 3.2, Vector3(5.0, 0.1, 5.0), "e6e4dc")
	ceil_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1., 1.]:
		f.solid(o + Vector3(2.45 * side, 1.6, 0.), Vector3(0.1, 3.2, 5.0), "dcdcd6")
		f.solid(o + Vector3(0., 1.6, 2.45 * side), Vector3(5.0, 3.2, 0.1), "dcdcd6")
	f.solid(o + Vector3(0., SHELF_Y - 0.03, -0.58), Vector3(0.95, 0.06, 0.36), "c19b70")
	for lx in [-0.40, 0.40]:
		f.solid(o + Vector3(lx, (SHELF_Y - 0.06) * 0.5, -0.58), Vector3(0.055, SHELF_Y - 0.06, 0.055), "635c54")
	f.solid(o + Vector3(0., SHELF_Y + 0.30, -0.78), Vector3(0.95, 0.62, 0.04), "e4e1d8")
	f.box(f, o + Vector3(0., SHELF_Y + 0.30, -0.758), Vector3(0.03, 0.56, 0.004), "445668")
	for sx in [-1., 1.]:
		f.solid(o + Vector3(sx * 0.21, SHELF_Y + 0.04, -0.56), Vector3(0.04, 0.08, 0.20), "6b655c")
	var book := RigidBody3D.new()
	book.set_meta("sound_material", "wood")
	book.set_meta("toy_kind", "book")
	book.position = o + BOOK_POS
	book.mass = 0.22
	book.gravity_scale = 0.0
	book.angular_damp = 4.2
	book.continuous_cd = true
	book.axis_lock_linear_x = true
	book.axis_lock_linear_y = true
	book.axis_lock_linear_z = true
	book.axis_lock_angular_x = true
	book.axis_lock_angular_y = true
	book.physics_material_override = PhysicsMaterial.new()
	book.physics_material_override.friction = 0.35
	book.physics_material_override.bounce = 0.1
	f.add_child(book)
	var shape := BoxShape3D.new()
	shape.size = BOOK_SIZE
	f.collider(book, shape)
	f.box(book, Vector3.ZERO, BOOK_SIZE, "cc3328")
	f.box(book, Vector3(0., 0., BOOK_SIZE.z * 0.505), Vector3(BOOK_SIZE.x * 0.52, BOOK_SIZE.y * 0.84, 0.004), "fff2d6")
	f.box(book, Vector3(0., 0., -BOOK_SIZE.z * 0.505), Vector3(BOOK_SIZE.x * 0.52, BOOK_SIZE.y * 0.84, 0.004), "fff2d6")
	return book


static func tilt_geometry(index: int, book: RigidBody3D) -> Dictionary:
	return {
		"book": index,
		"origin": [TILT_ORIGIN.x, TILT_ORIGIN.y, TILT_ORIGIN.z],
		"angle_rad": book.rotation.z,
		"angle_deg": rad_to_deg(book.rotation.z),
	}
