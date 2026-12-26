extends Node3D
## The operator's state. Nothing here is passed into the sensory response.
const Town = preload("res://town.gd")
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
	town.bake()
	add_child(car)
	car.build(f)
	for child in f.get_children():
		if child is RigidBody3D:
			bodies.append(child)
	bodies.append_array(bench.parts)
	acoustics.build(bodies,[town.door,campus.drawer])
	add_child(mentor)
	mentor.build(f,robot,bodies)
	mentor.footfall.connect(acoustics.footfall)
	mentor.tap.connect(acoustics.tap)
	add_child(lesson)
	lesson.build(mentor,robot,bodies)
	update_cameras()
	town.animate(robot.base.position,0,0)

func place_robot(p: Vector3,angle: float,tilt: float):
	robot.base.transform = Transform3D(Basis(Vector3.UP,angle),p)
	robot.head.rotation = Vector3(tilt,0,0)
	robot.hand.position = robot.base.to_global(robot.target)
	robot.update_arm()

func start(at: String):
	spawn = at
	var level := ["objects","show","lesson","reading","walk"].find(at)+1
	match at:
		"objects","show","reading": place_robot(Vector3(0,0,1.64),0,-0.17)
		"lesson","walk": place_robot(Vector3(-1.16,0,2.54),-.085,-.11)
		"street": place_robot(Vector3(-4,0,6.21),-PI/2,-0.072)
		"library": place_robot(Vector3(-23,0,1.44),0,-0.11)
		"terminal":
			robot.target = Vector3(0.05,0.76,-0.75)
			place_robot(Vector3(-20.25,0,0.50),0,0.048)
		"lab": place_robot(Vector3(-23,0,-24.02),0,-0.28)
		"screen": place_robot(Vector3(0.12,0,-0.99),0,-0.04)
		"school": place_robot(Vector3(-23,0,22.87),0,-0.34)
		"park": place_robot(Vector3(25,0,16.15),PI,-0.12)
		"workshop": place_robot(Vector3(2,0,25.76),0,-0.45)
		"bench":
			robot.target = Vector3(0.02,1.425,-0.448)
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
	mentor.beckon = at!="walk"
	mentor.start(level>0,1 if at=="reading" else mini(level,3))
	lesson.start(at=="reading")
	update_cameras()

func advance(m: Dictionary,dt: float):
	mix_tick()
	ticks += 1
	robot.begin_tick()
	car.step(robot,m,dt)
	var elapsed := ticks/60.0
	town.animate(robot.base.position,elapsed,dt)
	car.headlights.visible = car.driving and town.light_level<0.48
	campus.advance(robot,dt,elapsed,car.driving)
	bench.advance()
	computer.advance(robot)
	radio.advance(robot)
	mentor.advance(dt)
	lesson.advance()
	acoustics.advance(robot,car,dt)
	route += absf(robot.speed)*dt
	if robot.tick_bump>0.05 and not was_hit:
		impacts += 1
	was_hit = robot.tick_bump>0.05

func update_cameras():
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
	elif p.x>20 and p.z<0:
		zone = "track"
	if zone not in ["street","track"]:
		region = zone
	if zone=="home":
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
	if zone=="home" and mentor.enabled:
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
	var pcm := PackedByteArray()
	pcm.resize(count*2)
	pcm.fill(0)
	var listener: Vector3 = robot.head.global_position
	acoustics.mix(pcm,listener)
	radio.mix(pcm,listener)
	campus.mix(pcm,listener)
	computer.mix(pcm,listener)
	car.mix(pcm)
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
	return {"version":1,"ticks":ticks,"spawn":spawn,"region":region,"zone":zone,"hour":town.clock,
		"route":route,"hits":impacts,"pose":vec(robot.base.position),"yaw":robot.base.rotation.y,
		"head":vec(robot.head.rotation),"hand":vec(robot.hand.position),"target":vec(robot.target),
		"grip":robot.closure,"held":bodies.find(robot.grasp),"offset":vec(robot.offset),
		"props":props,"in_car":car.driving,"car":vec(car.position),"car_yaw":car.rotation.y,
		"speed":car.speed,"steer":car.wheel_angle,"distance":car.distance,"exit_time":car.exit_time,
		"phase":car.engine_phase,"was_hit":was_hit,"contact":acoustics.touch or acoustics.bump,
		"impact_sound":acoustics.snapshot(),"mentor":mentor.snapshot(),"lesson":lesson.snapshot(),
		"door":town.open,"drawer":campus.drawer_out,"drawer_target":campus.drawer_target,
		"lamp":campus.lit,"radio":radio.on,"audio":radio.cursor,"monitor":radio.ticks,
		"review":radio.playing.size(),"playhead":radio.playhead,
		"query":campus.query,"page":campus.document,"read":campus.cursor,"web":campus.network_text,
		"weight":campus.weighed,"tare":campus.tare,"zero":campus.scale_down,
		"pressed":[radio.pressed,campus.pressed,campus.latched,campus.last_key,computer.last_key]}

func restore(s: Dictionary) -> bool:
	if s.get("version")!=1 or s.props.size() not in [bodies.size(),bodies.size()-bench.parts.size()]:
		return false
	ticks = int(s.ticks)
	spawn = s.spawn
	route = s.route
	impacts = int(s.hits)
	for i in s.props.size():
		var o := bodies[i]
		var row: Array = s.props[i]
		o.position = v(row[0])
		# Pre-service-table worlds can have loose tools occupying a new solid.
		var displaced: bool = s.props.size()<bodies.size() and absf(o.position.x-2)<1.03 and absf(o.position.z-bench.Z)<0.55 and o.position.y>1.09
		if displaced and i!=int(s.held):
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
		place_robot(v(s.pose),s.yaw,0)
	car.distance = s.distance
	car.speed = s.speed
	car.engine_phase = s.phase
	was_hit = s.was_hit
	acoustics.restore(s.get("impact_sound",{}),s.get("contact",false))
	mentor.restore(s.get("mentor",{}))
	lesson.restore(s.get("lesson",{}),spawn=="reading")
	car.wheel_angle = s.steer
	car.exit_time = s.exit_time
	robot.target = v(s.target)
	robot.hand.position = v(s.hand)
	robot.closure = s.grip
	robot.head.rotation = v(s.head)
	robot.offset = v(s.offset)
	if int(s.held)>=0:
		robot.grasp = bodies[int(s.held)]
		robot.hand.add_collision_exception_with(robot.grasp)
	robot.update_arm()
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
	campus.last_key = int(s.pressed[3])
	computer.last_key = int(s.pressed[4]) if s.pressed.size()>4 else -1
	campus.tare = int(s.tare)
	campus.scale_down = s.zero
	town.open = s.door
	town.light_level = -1
	town.animate(robot.base.position,ticks/60.0,0)
	update_cameras()
	return true
