extends SceneTree
## Godot --headless --fixed-fps 60 --script res://tests/outing.gd [-- quiet blocked reload first single]
## The parked learner remains entirely untouched by demonstration controls.
var world
var robot
var station
var life
var guide
var car
var motors := {}
var quiet := OS.get_cmdline_user_args().has("quiet")
var blocked := OS.get_cmdline_user_args().has("blocked")
var first := OS.get_cmdline_user_args().has("first")
var single := OS.get_cmdline_user_args().has("single")
var reload := OS.get_cmdline_user_args().has("reload")
var obstacle: StaticBody3D
var yielded := false
var last := ""
var phases := {}
var steps := 0
var contacts := 0
var tick := 0
var errors := 0
var hold := 0
var student := 0
var start_pose: Transform3D
var start_hands := []
var checked := {}

func _initialize():
	setup.call_deferred()

func make_world():
	world = preload("res://furnish.gd").new()
	robot = preload("res://body.gd").new()
	station = preload("res://station.gd").new()
	life = preload("res://life.gd").new()
	guide = life.mentor
	car = life.car
	root.add_child(world)
	world.build()
	world.add_child(robot)
	robot.build(world,1 if single else 2)
	world.add_child(station)
	station.build(world)
	world.add_child(life)
	life.build(world,robot,station)
	for name in robot.ports:
		motors[name] = 0.
	guide.footfall.connect(func(_p,_s): steps += 1)
	guide.tap.connect(tap)

func setup():
	make_world()
	life.start("outing_quiet" if quiet else "outing")
	start_pose = robot.base.transform
	for arm in robot.arms:
		start_hands.append(arm.hand.position)

func verify(ok: bool, what: String):
	if not ok:
		errors += 1
		if errors<8:
			printerr("Outing failed on tick ",tick,": ",what)

func tap(p: Vector3, material: String, pressure: float):
	verify(material=="metal" and pressure>0.,"handle contact")
	verify(p.distance_to(car.handle.global_position)<.28,"tap off handle")
	contacts += 1

func place_obstacle(local: Vector3,size := Vector3(.045,.88,.75)):
	obstacle = StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	world.collider(obstacle,shape)
	obstacle.transform = car.global_transform.translated_local(local)
	world.add_child(obstacle)

func checkpoint():
	var state: Dictionary = JSON.parse_string(JSON.stringify(life.snapshot()))
	var adult: Vector3 = guide.adult.position
	var hand: Vector3 = guide.arms[1].palm.position
	var latch: Vector3 = car.handle.global_position
	var occupied: bool = car.demonstrating
	var v: float = car.speed
	var wheel: Basis = car.rolling[0].basis
	var steering: Basis = car.steering_wheel.basis
	if reload and last=="drive":
		world.free()
		make_world()
	verify(life.restore(state),"load")
	verify(car.rolling[0].basis.is_equal_approx(wheel),"lost wheel orientation")
	verify(car.steering_wheel.basis.is_equal_approx(steering),"lost steering orientation")
	verify(guide.adult.position.distance_to(adult)<.0001 and guide.arms[1].palm.position.distance_to(hand)<.0001,"lost posture")
	verify(car.handle.global_position.distance_to(latch)<.0001,"lost sliding latch")
	verify(absf(car.speed-v)<.0001 and car.demonstrating==occupied,"lost driver or speed")
	verify(guide.beckon!=quiet,"control branch changed")

# Only the test fixture changes the learner's position. From here, every
# interaction must be caused by physical contact and the normal motor ports.
func try_car():
	var p := Vector3(-2.03,0,0) if single else Vector3(-1.78,0,.25)
	life.place_robot(car.to_global(p),car.rotation.y-PI/2,-.36)
	motors.grip = 1.
	motors["reach" if single else "left_reach"] = .67
	student = 1

func drive_student():
	student += 1
	if not single and student==44:
		# Left hand touches, right hand closes. Neither alone can board.
		var left = robot.arms[1]
		verify(left.touched==car.handle and robot.right.closure>.9 and not car.driving,"crossed contact and grip")
		# A negative unit probe. The driver cannot take a held object through the door.
		robot.right.take(life.bodies[0],Vector3.ZERO)
		left.closure = .45
		verify(not car.latch_closed(robot),"boarding while loaded")
		left.closure = 0.
		robot.right.release()
		motors.left_grip = 1.
	if student==82:
		verify(car.driving and not car.demonstrating,"vehicle was not released")
		for name in robot.ports:
			motors[name] = 0.
		motors.drive = .65
		motors.turn = .47
	if student==117:
		verify(car.distance>.25 and robot.speed>0.,"student cannot drive")
		checkpoint()
		verify(car.driving and not car.demonstrating,"wrong driver after reload")
		for arm in robot.arms:
			verify(arm.hand.collision_layer==0 and arm.hand.collision_mask==0,"palm outside cabin")
			if not single:
				var at: Vector3 = car.steering_wheel.to_local(arm.hand.position)
				verify(absf(at.x-.18*arm.side)<.001 and arm.strain().length()<.001,"lost wheel")
		motors.drive = -.53
		motors.turn = 0.
	if student>117 and car.speed<.1:
		motors.drive = 0.
		motors.grip = -1.
		if not single:
			motors.left_grip = 1. if student<215 else -1.
	if student==211 and not single:
		verify(car.driving and robot.right.closure==0. and car.can_exit(),"single hand triggered exit")
	if student>=286:
		verify(not car.driving and robot.visible and not car.demonstrating,"student exit")
		for arm in robot.arms:
			verify(arm.hand.collision_layer==1 and arm.hand.collision_mask==1 and arm.strain().length()<.001,"lost palm after exit")
		if first:
			verify(not phases.has("board") and guide.outing.state=="done","adult took over")
		print("Outing errors: ",errors," steps: ",steps," latch contacts: ",contacts)
		quit(1 if errors else 0)

func _physics_process(dt):
	if not life or not life.is_inside_tree():
		return false
	tick += 1
	if tick>2350:
		printerr("Outing timed out at ",guide.action," pose ",guide.adult.position," car ",car.position)
		quit(1)
		return false
	robot.begin()
	life.advance(motors,dt)
	if student:
		drive_student()
		return false
	verify(start_pose.is_equal_approx(robot.base.transform),"learner moved")
	for i in start_hands.size():
		verify(start_hands[i].is_equal_approx(robot.arms[i].hand.position),"learner palm moved")
	verify(not car.driving and robot.visible and robot.speed==0. and robot.spin==0. and car.distance==0.,"leaked odometry")
	if first and guide.outing.state=="approach" and guide.adult.position.distance_to(car.to_global(guide.outing.DOOR))<1.2:
		try_car()
		return false
	if last!=guide.action:
		last = guide.action
		phases[last] = tick
		print(tick," ",last," mentor ",guide.adult.position," car ",car.position)
		if blocked and last=="handle":
			place_obstacle(Vector3(-1.12,.86,.01))
		if blocked and last=="parked":
			place_obstacle(Vector3(-1.45,.86,.01))
		if last=="board":
			verify(contacts==1,"boarded before touching latch")
		if last=="parked":
			verify(car.speed==0. and car.position.x>7.5 and car.position.x<8.8,"car did not stop on road")
	if obstacle and is_instance_valid(obstacle):
		hold += 1
		if phases.has("drive") and not phases.has("parked"):
			verify(car.demonstrating and car.position.x<5.26,"car hit pedestrian")
			if hold>=102:
				verify(car.speed==0. and guide.outing.state=="yielding","car did not yield")
				yielded = true
		elif not phases.has("parked"):
			verify(not car.demonstrating and contacts==0,"hand went through obstruction")
		else:
			verify(car.demonstrating and last=="parked","driver exited into occupied space")
		if hold>=130:
			obstacle.queue_free()
			obstacle = null
			hold = 0
	if last in ["board","drive","exit"] and not checked.has(last) and tick-phases[last]>=61:
		checked[last] = true
		checkpoint()
		if last=="drive":
			verify(car.speed>.5 and guide.adult.position.distance_to(car.position)<.5,"driver left the seat")
			for leg in guide.legs:
				verify(absf(leg.shoe.position.distance_to(leg.knee.position)-.406)<.001,"collapsed leg")
			for arm in guide.arms:
				var palm: Vector3 = car.steering_wheel.to_local(arm.palm.position)
				verify(absf(palm.x+.171*arm.s)<.001,"teacher left the wheel")
			var pcm := PackedByteArray()
			pcm.resize(736)
			var before: float = car.engine_phase
			car.mix(pcm,robot.head.global_position)
			verify(absf(car.engine_phase-before)>.001 and pcm.count(0)<pcm.size(),"pedestrian cannot hear vehicle")
			if blocked:
				place_obstacle(Vector3(0,.86,-3.27),Vector3(.97,1.1,.41))
	if guide.outing.state=="done" and last in ["waiting","offer"] and tick-phases[last]>60:
		for action in ["wave","walk","handle","board","drive","brake","parked","exit"]:
			verify(phases.has(action),"missing "+action)
		verify(phases.has("invite")!=quiet and phases.has("offer")!=quiet,"quiet control")
		verify(steps>5 and checked.size()==3 and contacts==1,"incomplete demonstration")
		verify(not car.demonstrating and car.can_exit(),"access blocked")
		verify(yielded==blocked,"missing stop test")
		try_car()
	return false
