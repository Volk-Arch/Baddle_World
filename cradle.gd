extends RefCounted
## Open city pavilion ("06 • КОЛЫБЕЛЬ") sitting right on the main avenue:
##   - Left wing (`cradle`): wide 2.60 m corridor with two pairs of light sliding
##     curtain-panels (max clear opening 1.36 m, >2.6x robot width) leading out
##     through a wide-open doorway directly onto the sunlit city avenue.
##   - Right wing (`tilt`): shelf with a neutrally balanced hinged book directly
##     between both palms for wave-interference / Zeigarnik straightening.

const ORIGIN := Vector3(24.5, 0., 1.4)
const PAV_W := 6.0
const PAV_D := 6.0
const PAV_H := 2.9

const LANE_X := 23.15
const CRADLE_START := Vector3(LANE_X, 0., -0.95)
const CRADLE_YAW := PI          # faces +Z: through Gate 1 -> Gate 2 -> open avenue
const CRADLE_TILT := -0.30
const CORRIDOR_W := 2.60
const GATE1_Z := -0.35
const GATE2_Z := 1.45
const PANEL_W := 0.72
const PANEL_H := 1.35
const PANEL_D := 0.06
const PANEL_Y := 0.86
const PANEL_X0 := 0.44          # initial gap = 0.16 m; hinge at ±0.80 m -> 1.48 m clear opening!

const TILT_START := Vector3(26.15, 0., 1.25)
const TILT_YAW := 0.0           # faces -Z toward the shelf
const TILT_HEAD := -0.38
const SHELF_Y := 0.78
const BOOK_POS := Vector3(26.15, 1.00, 0.69)
const BOOK_SIZE := Vector3(0.13, 0.34, 0.22)

const PUSH_START := Vector3(24.5, 0., 5.25)
const PUSH_YAW := PI            # faces +Z onto the open avenue & park
const PUSH_HEAD := -0.18


static func _sliding_panel(f, hinge: Vector3, paint: String, stripe: String, inner_sign: float) -> RigidBody3D:
	# Light swinging curtain-door pivoted on its outer vertical hinge (`hinge`).
	# Both lateral palm sweeps AND gentle forward pushes swing it effortlessly open 0..95 deg!
	var body := RigidBody3D.new()
	body.set_meta("sound_material", "wood")
	body.set_meta("toy_kind", "panel")
	body.position = hinge
	body.mass = 0.10
	body.gravity_scale = 0.0
	body.angular_damp = 1.8
	body.continuous_cd = true
	body.axis_lock_linear_x = true
	body.axis_lock_linear_y = true
	body.axis_lock_linear_z = true
	body.axis_lock_angular_x = true
	body.axis_lock_angular_z = true
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.06
	body.physics_material_override.bounce = 0.10
	f.add_child(body)
	var offset := Vector3(inner_sign * (PANEL_W * 0.5), 0., 0.)
	var shape := BoxShape3D.new()
	shape.size = Vector3(PANEL_W, PANEL_H, PANEL_D)
	f.collider(body, shape, offset)
	f.box(body, offset, shape.size, paint)
	# Slim vertical grip strip near the inner slit so palms catch it without snagging open hinges
	var hpos := Vector3(inner_sign * (PANEL_W - 0.08), 0.04, -(PANEL_D * 0.5 + 0.018))
	var hshape := BoxShape3D.new()
	hshape.size = Vector3(0.045, 0.46, 0.035)
	f.collider(body, hshape, hpos)
	f.box(body, hpos, hshape.size, stripe)
	for sx in [-0.20, 0.0, 0.20]:
		f.box(body, offset + Vector3(sx, 0., PANEL_D * 0.505), Vector3(0.055, PANEL_H * 0.92, 0.004), stripe)
		f.box(body, offset + Vector3(sx, 0., -PANEL_D * 0.505), Vector3(0.055, PANEL_H * 0.92, 0.004), stripe)
	return body


static func _build_book_station(f) -> RigidBody3D:
	var sx := BOOK_POS.x
	var sz := BOOK_POS.z
	f.solid(Vector3(sx, SHELF_Y - 0.03, sz - 0.02), Vector3(0.95, 0.06, 0.36), "c19b70")
	for lx in [-0.40, 0.40]:
		f.solid(Vector3(sx + lx, (SHELF_Y - 0.06) * 0.5, sz - 0.02), Vector3(0.055, SHELF_Y - 0.06, 0.055), "635c54")
	f.solid(Vector3(sx, SHELF_Y + 0.30, sz - 0.22), Vector3(0.95, 0.62, 0.04), "e4e1d8")
	f.box(f, Vector3(sx, SHELF_Y + 0.30, sz - 0.198), Vector3(0.03, 0.56, 0.004), "445668")
	for dx in [-1., 1.]:
		f.solid(Vector3(sx + dx * 0.21, SHELF_Y + 0.04, sz), Vector3(0.04, 0.08, 0.20), "6b655c")
	var book := RigidBody3D.new()
	book.set_meta("sound_material", "wood")
	book.set_meta("toy_kind", "book")
	book.position = BOOK_POS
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


static func build_pavilion(town) -> Dictionary:
	var f = town.f
	var o := ORIGIN
	town.b(o.x, -0.004, o.z, PAV_W, 0.014, PAV_D, "dfd5c1")
	town.b(o.x, -0.006, o.z + PAV_D * 0.5 + 1.2, 4.4, 0.012, 2.4, "c9bea6")
	town.roof(o + Vector3(0., PAV_H + 0.14, 0.), Vector3(PAV_W + 0.4, 0.22, PAV_D + 0.4), town.TEAL)
	town.roof(Vector3(o.x, PAV_H - 0.16, o.z + PAV_D * 0.5 + 0.05), Vector3(PAV_W, 0.52, 0.16), town.TEAL)
	var sign_lbl: Label3D = town.label_at(Vector3(o.x, PAV_H - 0.16, o.z + PAV_D * 0.5 + 0.15), "06   •   КОЛЫБЕЛЬ", 0.40)
	sign_lbl.layers = town.ROOFS
	f.solid(o + Vector3(0., PAV_H * 0.5, -PAV_D * 0.5), Vector3(PAV_W, PAV_H, 0.12), "e6e2d8")
	f.solid(o + Vector3(-PAV_W * 0.5, PAV_H * 0.5, 0.), Vector3(0.12, PAV_H, PAV_D), "e6e2d8")
	f.solid(o + Vector3(PAV_W * 0.5, PAV_H * 0.5, 0.), Vector3(0.12, PAV_H, PAV_D), "e6e2d8")
	var div_x := LANE_X + CORRIDOR_W * 0.5 + 0.05
	f.solid(Vector3(div_x, PAV_H * 0.5, o.z - 0.7), Vector3(0.10, PAV_H, 4.4), "dcd8ce")
	for side in [-1., 1.]:
		for mz in [-0.8, 0.5, 2.2]:
			f.box(f, Vector3(LANE_X + side * (CORRIDOR_W * 0.5 - 0.01), 1.15, mz), Vector3(0.012, 1.8, 0.10), "99a4ad")
	for gz in [GATE1_Z, GATE2_Z]:
		f.solid(Vector3(LANE_X, 1.76, gz), Vector3(CORRIDOR_W, 0.10, 0.12), "6b655c")
	var hinge_x := PANEL_X0 + PANEL_W * 0.5
	var p1_l := _sliding_panel(f, Vector3(LANE_X - hinge_x, PANEL_Y, GATE1_Z), "d66048", "fff2d6", 1.0)
	var p1_r := _sliding_panel(f, Vector3(LANE_X + hinge_x, PANEL_Y, GATE1_Z), "e0823d", "fff2d6", -1.0)
	var p2_l := _sliding_panel(f, Vector3(LANE_X - hinge_x, PANEL_Y, GATE2_Z), "277e84", "ffe7a0", 1.0)
	var p2_r := _sliding_panel(f, Vector3(LANE_X + hinge_x, PANEL_Y, GATE2_Z), "2e9478", "ffe7a0", -1.0)
	f.box(f, Vector3(LANE_X, 1.18, 4.05), Vector3(0.28, 1.35, 0.12), "f4b83b")
	var ball: RigidBody3D = f.toy(Vector3(LANE_X, 0.10, 3.20), 0.19, "ff270d", "ball", true)
	var book := _build_book_station(f)
	# Visible bright striped soft-bumper sled for `spawn == "push"` (hidden in other spawns).
	var pusher := Node3D.new()
	pusher.visible = false
	f.add_child(pusher)
	f.box(pusher, Vector3(0., 0.62, 0.), Vector3(0.36, 0.32, 0.22), "f4b83b")
	f.box(pusher, Vector3(0., 0.62, -0.115), Vector3(0.32, 0.14, 0.01), "233d54")
	f.box(pusher, Vector3(0., 0.30, 0.), Vector3(0.14, 0.56, 0.14), "cc3328")
	return {"panels": [p1_l, p1_r, p2_l, p2_r], "ball": ball, "book": book, "pusher": pusher, "push_active": false, "push_dir": [0., 0.]}


static func advance_push(pav: Dictionary, robot, elapsed: float, dt: float) -> void:
	# Every 4.2 s, visibly glide in from front -> right -> left, gently shove the robot
	# for 0.55 s (real displacement + bump + speed/spin), then retreat so its free reaction is visible.
	var pusher: Node3D = pav["pusher"]
	pusher.visible = true
	var cycle := 4.2
	var idx := int(floor(elapsed / cycle))
	var phase := fmod(elapsed, cycle)
	var angles := [0.0, 1.15, -1.15]   # relative to robot's facing (-Z in robot frame): front, right, left
	var rel: float = angles[idx % angles.size()]
	var forward: Vector3 = -robot.base.basis.z
	var approach := forward.rotated(Vector3.UP, rel).normalized()
	var dist := 1.85
	var pushing := false
	if phase < 1.0:
		dist = lerpf(1.85, 0.38, phase / 1.0)
	elif phase < 1.55:
		dist = 0.35
		pushing = true
		var shove_dir := -approach
		var step := shove_dir * 0.62 * dt
		robot.base.move_and_collide(step)
		robot.speed = shove_dir.dot(forward) * 0.62
		robot.spin = clampf(rel * 0.55, -0.8, 0.8)
		robot.impact(0.45)
	elif phase < 2.25:
		dist = lerpf(0.35, 1.85, (phase - 1.55) / 0.70)
	pusher.position = robot.base.position + approach * dist
	pusher.look_at(robot.base.position + Vector3(0., 0.0, 0.), Vector3.UP)
	pav["push_active"] = pushing
	pav["push_dir"] = [approach.x, approach.z]


static func _gate_gap(left_p: RigidBody3D, right_p: RigidBody3D) -> float:
	var tip_l := left_p.to_global(Vector3(PANEL_W, 0., 0.)).x
	var tip_r := right_p.to_global(Vector3(-PANEL_W, 0., 0.)).x
	return maxf(0., tip_r - tip_l)


static func cradle_geometry(pav: Dictionary, robot_pos: Vector3) -> Dictionary:
	var panels: Array = pav["panels"]
	return {
		"origin": [CRADLE_START.x, CRADLE_START.y, CRADLE_START.z],
		"gate1_gap": _gate_gap(panels[0], panels[1]),
		"gate2_gap": _gate_gap(panels[2], panels[3]),
		"gate1_deg": [rad_to_deg(panels[0].rotation.y), rad_to_deg(panels[1].rotation.y)],
		"gate2_deg": [rad_to_deg(panels[2].rotation.y), rad_to_deg(panels[3].rotation.y)],
		"progress_z": robot_pos.z - CRADLE_START.z,
	}


static func tilt_geometry(index: int, book: RigidBody3D) -> Dictionary:
	return {
		"book": index,
		"origin": [TILT_START.x, TILT_START.y, TILT_START.z],
		"angle_rad": book.rotation.z,
		"angle_deg": rad_to_deg(book.rotation.z),
	}
