extends Node3D
## The operator's state. Nothing here is passed into the sensory response.
const Town = preload("res://town.gd")
const Tables = preload("res://tables.gd")
const Cradle = preload("res://cradle.gd")
const Campus = preload("res://campus.gd")
const Vehicle = preload("res://car.gd")
const BLOCK_TICKS := 6
const BLOCK_SAMPLES := 2205 # 100 ms at 22050 Hz
var town := Town.new()
var campus := Campus.new()
var car := Vehicle.new()
var bench := preload("res://bench.gd").new()
var computer := preload("res://computer.gd").new()
var robot
var radio
var acoustics := preload("res://acoustics.gd").new()
var mentor := preload("res://mentor.gd").new()
var lesson := preload("res://lesson.gd").new()
var bodies: Array[RigidBody3D] = []
var ticks := 0
var audio_block := PackedByteArray()
var air
var region := ""
var cam_at := Vector3.ZERO
var cam_aim := Vector3.ZERO
var map_at := Vector3.ZERO
var zone := "home"
var route := 0.0
var impacts := 0
var was_hit := false
var spawn := "home"

func build(f,body,receiver):
	robot = body
	radio = receiver
	add_child(town)
	town.build(f)
	add_child(campus)
	campus.build(town,f)
	add_child(bench)
	bench.build(f,town)
	add_child(computer)
	computer.build(f,town)
	pavilion = Cradle.build_pavilion(town)
	town.bake()
	add_child(car)
	car.build(f)
	for child in f.get_children():
		if child is RigidBody3D:
			bodies.append(child)
	bodies.append_array(bench.parts)
	acoustics.build(bodies,[town.door,campus.drawer])
	add_child(mentor)
	mentor.build(f,robot,bodies,car)
	mentor.footfall.connect(acoustics.footfall)
	mentor.tap.connect(acoustics.tap)
	add_child(lesson)
	lesson.build(mentor,robot,bodies)
	update_cameras()
	town.animate(robot.base.position,0,0)

func place_robot(p: Vector3,angle: float,tilt: float):
	robot.base.transform = Transform3D(Basis(Vector3.UP,angle),p)
	robot.head.rotation = Vector3(tilt,0,0)
	for arm in robot.arms:
		arm.target = arm.bounded(arm.target)
		arm.hand.position = robot.base.to_global(arm.target)
		arm.update_visual()

var table_ball: RigidBody3D
var pavilion := {}

func prepare_tables():
	# Isolate the chamber's movable body and contact sounds from the city.
	# Nothing is added to the prop list or old saves for any other spawn.
	if not table_ball:
		table_ball = Tables.build(town)
		bodies.assign([table_ball])
		acoustics.build(bodies)

func start(at: String):
	spawn = at
	var level := ["objects","show","lesson","reading","walk"].find(at)+1
	match at:
		"tables":
			prepare_tables()
			for arm in robot.arms:
				arm.target = arm.bounded(arm.shoulder + Vector3.DOWN * arm.LIMIT)
			place_robot(Tables.ORIGIN,0,Tables.TILT)
		"cradle":
			for arm in robot.arms:
				arm.target = arm.bounded(Vector3(0.24 * arm.side, 0.88, -0.44))
			place_robot(Cradle.CRADLE_START,Cradle.CRADLE_YAW,Cradle.CRADLE_TILT)
		"tilt":
			for arm in robot.arms:
				arm.target = arm.bounded(Vector3(0.25 * arm.side, 0.94, -0.52))
			place_robot(Cradle.TILT_START,Cradle.TILT_YAW,Cradle.TILT_HEAD)
		"push":
			for arm in robot.arms:
				arm.target = arm.bounded(Vector3(0.24 * arm.side, 0.86, -0.46))
			place_robot(Cradle.PUSH_START,Cradle.PUSH_YAW,Cradle.PUSH_HEAD)
		"objects","show","reading": place_robot(Vector3(0,0,1.64),0,-0.17)
		"lesson","walk": place_robot(Vector3(-1.16,0,2.54),-.085,-.11)
		"outing","outing_quiet": place_robot(Vector3(-1.8,0,6.0),-1.92,-.09)
		"street": place_robot(Vector3(-4,0,6.21),-PI/2,-0.072)
		"library": place_robot(Vector3(-23,0,1.44),0,-0.11)
		"terminal":
			robot.right.target = Vector3(0.05,0.76,-0.75)
			place_robot(Vector3(-20.25,0,0.50),0,0.048)
		"lab": place_robot(Vector3(-23,0,-24.02),0,-0.28)
		"screen": place_robot(Vector3(0.12,0,-0.99),0,-0.04)
		"school": place_robot(Vector3(-23,0,22.87),0,-0.34)
		"park": place_robot(Vector3(25,0,16.15),PI,-0.12)
		"workshop": place_robot(Vector3(2,0,25.76),0,-0.45)
		"bench":
			robot.right.target = Vector3(0.02,1.425,-0.448)
			place_robot(Vector3(2,0,24.86),0,-0.215)
		"garage": place_robot(Vector3(8.88,0,1.04),PI/2,-0.36)
		"car","track":
			car.position = Vector3(-2,0,8.51) if at=="car" else Vector3(29,0,-6.67)
			car.rotation.y = -PI/2 if at=="car" else -1.24
			car.seat(robot,true)
		"night":
			ticks = 36000
			place_robot(Vector3(-4.9,0,5.93),-PI/2,-0.05)
		"home": pass
		_: push_error("Unknown site")
	if is_outing():
		mentor.start_outing(at=="outing")
	else:
		mentor.beckon = at!="walk"
		mentor.start(level>0,1 if at=="reading" else mini(level,3))
	lesson.start(at=="reading",is_outing())
	update_cameras()

func is_outing() -> bool:
	return spawn in ["outing","outing_quiet"]

func advance(m: Dictionary,dt: float):
	mix_tick()
	ticks += 1
	robot.begin_tick()
	car.step(robot,m,dt)
	if spawn!="tables":
		var elapsed := ticks/60.0
		town.animate(robot.base.position,elapsed,dt)
		car.headlights.visible = (car.driving or car.demonstrating) and town.light_level<0.48
		campus.advance(robot,dt,elapsed,car.driving)
		bench.advance()
		computer.advance(robot)
		radio.advance(robot)
		mentor.advance(dt)
		lesson.advance()
		if spawn=="push" and not pavilion.is_empty():
			Cradle.advance_push(pavilion, robot, elapsed, dt)
		elif not pavilion.is_empty():
			pavilion["pusher"].visible = false
	acoustics.advance(robot,car,dt)
	route += absf(robot.speed)*dt
	if robot.tick_bump>0.05 and not was_hit:
		impacts += 1
	was_hit = robot.tick_bump>0.05

func update_cameras():
	if spawn=="tables":
		zone = spawn
		region = spawn
		cam_at = Tables.ORIGIN+Vector3(1.45,2.50,-2.65)
		cam_aim = Tables.ORIGIN+Vector3(0.,.82,-.51)
		map_at = Tables.ORIGIN+Vector3(0.,3.35,-.48)
		return
	var p: Vector3 = robot.base.position
	var cell := Vector2i(roundi(p.x/10),roundi(p.z/10))
	var center := Vector3(cell.x*10,0,cell.y*10)
	region = "%d,%d" % [cell.x,cell.y]
	zone = "street"
	if absf(p.x)<3.56 and absf(p.z)<3.2:
		zone = "home"
	elif absf(p.x-6.85)<2.45 and absf(p.z-0.8)<3.4:
		zone = "garage"
		center = Vector3(6.85,0,0.8)
	elif absf(p.x+20.25)<1.18 and absf(p.z-0.06)<0.96:
		zone = "terminal"
	elif absf(p.x+23)<4.5 and absf(p.z)<3.6:
		zone = "library"
		center = Vector3(-23,0,0)
	elif absf(p.x+23)<5.0 and absf(p.z+25)<4.1:
		zone = "lab"
		center = Vector3(-23,0,-25)
	elif absf(p.x+23)<4.15 and absf(p.z-22)<3.6:
		zone = "school"
		center = Vector3(-23,0,22)
	elif absf(p.x-2)<1.28 and absf(p.z-24.21)<0.89:
		zone = "bench"
	elif absf(p.x-2)<3.94 and absf(p.z-24.3)<3.1:
		zone = "workshop"
		center = Vector3(2,0,24.3)
	elif absf(p.x-25)<6.5 and absf(p.z-22)<7.4:
		zone = "park"
		center = Vector3(25,0,22)
	elif absf(p.x-Cradle.ORIGIN.x)<Cradle.PAV_W*0.52 and absf(p.z-Cradle.ORIGIN.z)<Cradle.PAV_D*0.55:
		zone = "tilt" if p.x > Cradle.LANE_X + Cradle.CORRIDOR_W * 0.5 else "cradle"
		center = Cradle.ORIGIN
	elif p.x>20 and p.z<0:
		zone = "track"
	if zone not in ["street","track"]:
		region = zone
	if is_outing() and zone=="street" and p.x>=-3.5 and p.x<11.5 and p.z>4. and p.z<11.5:
		region = "promenade"
		cam_at = Vector3(-3.93,3.14,3.89)
		cam_aim = Vector3(2.81,.86,7.37)
		map_at = Vector3(3.45,11.4,7.9)
	elif zone=="home":
		cam_at = Vector3(2.68,2.43,2.48)
		cam_aim = Vector3(0,0.88,0)
		map_at = Vector3(0,3.42,0.3)
		if mentor.enabled:
			cam_at = Vector3(2.79,2.67,2.83)
			cam_aim = Vector3(-.52,.91,.61)
			map_at = Vector3(-.48,4.54,.57)
	elif zone=="terminal":
		cam_at = Vector3(-21.57,2.12,1.36)
		cam_aim = Vector3(-20.25,1.1,-0.58)
		map_at = Vector3(-20.25,1.16,-0.23)
	elif zone=="bench":
		cam_at = Vector3(2.96,2.29,24.87)
		cam_aim = Vector3(2,1.22,bench.Z)
		map_at = Vector3(2,3.16,bench.Z)
	elif spawn=="push":
		zone = "push"
		region = "push"
		cam_at = robot.base.position + Vector3(2.35, 2.45, 2.35)
		cam_aim = robot.base.position + Vector3(0., 0.82, 0.)
		map_at = robot.base.position + Vector3(0., 6.5, 0.1)
	elif zone=="cradle":
		cam_at = Cradle.ORIGIN + Vector3(-1.85, 4.45, 5.45)
		cam_aim = Vector3(Cradle.LANE_X + 0.35, 0.85, 0.95)
		map_at = Cradle.ORIGIN + Vector3(0., 7.8, 0.2)
	elif zone=="tilt":
		cam_at = Cradle.TILT_START + Vector3(1.15, 1.95, 1.55)
		cam_aim = Cradle.BOOK_POS
		map_at = Cradle.TILT_START + Vector3(0., 3.1, -0.3)
	elif zone in ["school","garage","library","workshop","lab"]:
		cam_at = center + Vector3(2.18,3.56,3.04)
		cam_aim = center + Vector3(0,0.94,0)
		map_at = center + Vector3(0,9.55,0.15)
	else:
		cam_at = center + Vector3(6.99,11.78,8.49)
		cam_aim = center + Vector3(0,0.54,0)
		map_at = center + Vector3(0,19.4 if zone=="park" else 15.6,0.06)

func camera(cam: Camera3D,top: bool):
	cam.cull_mask = 1
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.position = map_at if top else cam_at
	if zone=="tables":
		if top:
			cam.set_orthogonal(2.3,.03,100.)
			cam.rotation = Vector3(-PI/2,0,0)
		else:
			cam.fov = 42.
			cam.look_at(cam_aim)
	elif zone in ["cradle","tilt"]:
		if top:
			cam.set_orthogonal(6.8 if zone=="cradle" else 2.6,.03,100.)
			cam.rotation = Vector3(-PI/2,0,0)
		else:
			cam.fov = 52. if zone=="cradle" else 44.
			cam.look_at(cam_aim)
	elif region=="promenade":
		cam.fov = 51. if top else 49.
		cam.look_at(Vector3(3.45,.45,7.84) if top else cam_aim)
	elif zone=="home" and mentor.enabled:
		cam.fov = 73. if top else 59.
		cam.look_at(Vector3(-.48,.68,.52) if top else cam_aim)
	elif zone=="terminal" and top:
		computer.front(cam)
	elif zone=="bench" and top:
		cam.set_orthogonal(1.2,0.03,100)
		cam.rotation = Vector3(-PI/2,0,0)
	elif top:
		cam.fov = 50.0
		cam.look_at(Vector3(0,0.77,0.22) if zone=="home" else map_at-Vector3(0,map_at.y,0.05))
	else:
		cam.fov = 53.0 if zone=="home" else (40.0 if zone=="bench" else 65.0)
		cam.look_at(cam_aim)

func mix_tick():
	# Only the state at the beginning of this tick is known. Share exact
	# sample boundaries across all sources (368, 367, ... at 60 Hz).
	var step := ticks % BLOCK_TICKS
	if step == 0:
		audio_block = PackedByteArray()
	var width := float(BLOCK_SAMPLES) / BLOCK_TICKS
	var count := ceili((step+1)*width) - ceili(step*width)
	if air:
		air.begin(robot.head.global_transform, count)
		acoustics.mix_air(air)
		if spawn!="tables":
			air.play(radio,radio.button.position,"radio")
			air.play(campus,campus.DESK,"desk")
			air.play(computer,computer.DISPLAY,"display")
			air.play(car,car.global_position+Vector3.UP*.5,"motor")
			if mentor.head:
				air.play(lesson,mentor.head.global_position,"voice")
		audio_block.append_array(air.finish())
		return
	var pcm := PackedByteArray()
	pcm.resize(count*2)
	pcm.fill(0)
	var listener: Vector3 = robot.head.global_position
	acoustics.mix(pcm,listener)
	if spawn!="tables":
		radio.mix(pcm,listener)
		campus.mix(pcm,listener)
		computer.mix(pcm,listener)
		car.mix(pcm,listener)
		lesson.mix(pcm,listener)
	audio_block.append_array(pcm)

func sound() -> PackedByteArray:
	return audio_block

func vec(p: Vector3) -> Array:
	return [p.x,p.y,p.z]

func v(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func snapshot() -> Dictionary:
	var props := []
	for o in bodies:
		props.append([vec(o.position),vec(o.rotation),vec(o.linear_velocity),vec(o.angular_velocity),o.sleeping])
	var state := {"version":1,"arms":robot.arms.size(),"ticks":ticks,"spawn":spawn,"region":region,"zone":zone,"hour":town.clock,
		"route":route,"hits":impacts,"pose":vec(robot.base.position),"yaw":robot.base.rotation.y,
		"head":vec(robot.head.rotation),
		"props":props,"in_car":car.driving,"car":vec(car.position),"car_yaw":car.rotation.y,
		"speed":car.speed,"steer":car.wheel_angle,"distance":car.distance,"exit_time":car.exit_time,
		"phase":car.engine_phase,"was_hit":was_hit,"contact":acoustics.touch.has(true) or acoustics.bump,
		"impact_sound":acoustics.snapshot(),"mentor":mentor.snapshot(),"lesson":lesson.snapshot(),
		"door":town.open,"drawer":campus.drawer_out,"drawer_target":campus.drawer_target,
		"lamp":campus.lit,"radio":radio.on,"audio":radio.cursor,"monitor":radio.ticks,
		"review":radio.playing.size(),"playhead":radio.playhead,
		"query":campus.query,"page":campus.document,"read":campus.cursor,"web":campus.network_text,
		"weight":campus.weighed,"tare":campus.tare,"zero":campus.scale_down,
		"pressed":[radio.pressed,campus.pressed,campus.latched,campus.last_key[0],computer.last_key[0],campus.last_key[1],computer.last_key[1]],
		"replay_down":radio.replay_down}

	if air:
		state.audio_channels = 2
		state.air = air.snapshot()
	for arm in robot.arms:
		var key: String = arm.prefix
		state[key+"hand"] = vec(arm.hand.position)
		state[key+"target"] = vec(arm.target)
		state[key+"grip"] = arm.closure
		state[key+"held"] = bodies.find(arm.grasp)
		if arm.pressed:
			state[key+"pad_item"] = bodies.find(arm.pressed)
		state[key+"offset"] = vec(arm.offset)
	if spawn=="tables":
		state["tables"] = Tables.geometry(bodies.find(table_ball))
	elif not pavilion.is_empty():
		state["cradle"] = Cradle.cradle_geometry(pavilion, robot.base.position)
		state["tilt"] = Cradle.tilt_geometry(bodies.find(pavilion["book"]), pavilion["book"])
		state["push"] = {"active": bool(pavilion["push_active"]), "dir": pavilion["push_dir"]}
	return state

func restore(s: Dictionary) -> bool:
	if s.get("version")!=1 or not s.get("props") is Array:
		return false
	if air and not air.restore(s.get("air",{})):
		return false
	if s.get("spawn")=="tables":
		prepare_tables()
	var bench_n := 0 if table_ball else bench.parts.size()
	var pav_n: int = 0 if table_ball or pavilion.is_empty() else pavilion.panels.size()+2 # panels, ball, book
	var missing: int = bodies.size()-s.props.size()
	if missing not in [0,bench_n,pav_n,bench_n+pav_n]:
		return false
	var pre_bench := bench_n>0 and missing in [bench_n,bench_n+pav_n]
	var indices := range(s.props.size())
	acoustics.restore(s.get("impact_sound",{}),s.get("contact",false))
	# Pavilion bodies joined the furniture array before the four removable
	# parts. Older saves still refer to these parts by their previous indices.
	if pav_n>0 and missing==pav_n:
		for i in range(indices.size()-bench_n,indices.size()):
			indices[i] += pav_n
			if acoustics.tracks.has(str(i)):
				acoustics.tracks[str(indices[i])] = acoustics.tracks[str(i)]
				acoustics.tracks.erase(str(i))
	ticks = int(s.ticks)
	spawn = s.spawn
	route = s.route
	impacts = int(s.hits)
	for i in s.props.size():
		var o := bodies[indices[i]]
		var row: Array = s.props[i]
		o.position = v(row[0])
		# Pre-service-table worlds can have loose tools occupying a new solid.
		var displaced: bool = pre_bench and absf(o.position.x-2)<1.03 and absf(o.position.z-bench.Z)<0.55 and o.position.y>1.09
		if displaced and i!=int(s.held) and i!=int(s.get("left_held",-1)):
			o.position.y = 1.93
		o.rotation = v(row[1])
		o.linear_velocity = v(row[2])
		o.angular_velocity = v(row[3])
		o.sleeping = row[4] and not displaced
	car.position = v(s.car)
	car.rotation.y = s.car_yaw
	if s.in_car:
		car.seat(robot,true)
	else:
		if car.driving:
			car.seat(robot,false)
		place_robot(v(s.pose),s.yaw,0)
	car.distance = s.distance
	car.speed = s.speed
	car.engine_phase = s.phase
	was_hit = s.was_hit
	mentor.restore(s.get("mentor",{}))
	lesson.restore(s.get("lesson",{}),spawn=="reading",is_outing())
	car.wheel_angle = s.steer
	car.exit_time = s.exit_time
	robot.head.rotation = v(s.head)
	for arm in robot.arms:
		arm.release()
		var key: String = arm.prefix
		if not s.has(key+"hand"):
			if s.get("arms",1)==2:
				return false
			continue
		var local: Vector3 = robot.base.to_local(v(s[key+"hand"]))
		var limited: Vector3 = arm.bounded(local)
		var moved: bool = arm.articulated and local.distance_to(limited)>.00001
		arm.target = arm.bounded(v(s[key+"target"]))
		arm.hand.position = robot.base.to_global(limited) if moved else v(s[key+"hand"])
		arm.closure = s[key+"grip"]
		var index := int(s[key+"held"])
		if index>=0 and not moved and not s.in_car:
			if index>=indices.size():
				return false
			arm.take(bodies[indices[index]],v(s[key+"offset"]))
		elif index<0 and not moved and not s.in_car:
			# A single compressed pad can already be exerting a force.
			var pad := int(s.get(key+"pad_item",-1))
			if pad>=indices.size():
				return false
			if pad>=0:
				arm.pressed = bodies[indices[pad]]
		arm.update_visual()
	campus.drawer_out = s.drawer
	campus.drawer_target = s.drawer_target
	campus.drawer.position.z = 23.79+s.drawer
	campus.lit = s.lamp
	campus.school_light.visible = s.lamp
	radio.power(s.radio)
	radio.cursor = int(s.audio)
	radio.ticks = int(s.monitor)
	campus.query = s.query
	campus.document = clampi(int(s.page),0,maxi(0,campus.books.size()-1))
	campus.show_book()
	campus.cursor = int(s.read)
	if s.web != "":
		campus.web_result(s.web)
	radio.pressed = s.pressed[0]
	campus.pressed = s.pressed[1]
	campus.latched = s.pressed[2]
	campus.last_key[0] = int(s.pressed[3])
	computer.last_key[0] = int(s.pressed[4]) if s.pressed.size()>4 else -1
	campus.last_key[1] = int(s.pressed[5]) if s.pressed.size()>5 else -1
	computer.last_key[1] = int(s.pressed[6]) if s.pressed.size()>6 else -1
	radio.replay_down = s.get("replay_down",false)
	campus.tare = int(s.tare)
	campus.scale_down = s.zero
	town.open = s.door
	if spawn!="tables":
		town.light_level = -1
		town.animate(robot.base.position,ticks/60.0,0)
	update_cameras()
	return true
