extends SceneTree
## Godot --headless --fixed-fps 60 --script res://tests/arms.gd
## Deterministic fixtures above the town. Only the motors move the arms
## during a trial. Geometry is measured from scene nodes, not the IK solver.
const ORIGIN := Vector3(0,40,0)
const WALL := ORIGIN + Vector3(8,0,0)
const PIN := ORIGIN + Vector3(0,0,6)
const TABLE := ORIGIN + Vector3(-8,0,0)
const DT := 1./60.
const EPS := .00008
const SAMPLES := 360

var world
var robot
var life
var wall
var blocks := []
var rng := RandomNumberGenerator.new()
var tick := 0
var errors := 0
var stage := ""
var failures := {}
var min_spacing := 1.
var wall_min := Vector3.ZERO
var max_lateral := 0.
var load_ticks := [0,0]
var max_reach := [0.,0.]
var max_error := 0.
var rotations := 0
var snapshots := 0

func _initialize():
	run.call_deferred()

func build():
	world = preload("res://furnish.gd").new()
	root.add_child(world)
	world.build()
	world.solid(ORIGIN-Vector3.UP*.15,Vector3(32,.3,18),"efe6ce")
	world.solid(WALL+Vector3(0,.95,-.85),Vector3(8,1.9,.1),"9da9b5")
	wall = world.get_child(-1)
	world.solid(PIN+Vector3(.25,.95,-.85),Vector3(.18,1.9,.1),"9da9b5")
	world.solid(TABLE+Vector3(0,.73,-.79),Vector3(1.26,.06,.19),"986331")
	blocks.clear()
	for x in [.25,-.25]:
		blocks.append(world.toy(TABLE+Vector3(x,.83,-.79),.14,"c84936","cube"))
	robot = preload("res://body.gd").new()
	world.add_child(robot)
	robot.build(world)
	var radio := preload("res://station.gd").new()
	world.add_child(radio)
	radio.build(world)
	life = preload("res://life.gd").new()
	world.add_child(life)
	life.build(world,robot,radio)
	life.start("home")

func check(ok: bool, message: String):
	if not ok:
		errors += 1
		var category := stage+" "+message.get_slice(" ",0)
		if not failures.has(category):
			printerr("Arms ",stage," tick ",tick," ",message)
		failures[category] = failures.get(category,0)+1

func fixture(where: Vector3):
	for arm in robot.arms:
		arm.closure = 0.
		arm.target = Vector3(arm.side*.25,.85,-.5)
	life.place_robot(where,0,-.1)

func link(node, a: Vector3, b: Vector3, length: float):
	var half: Vector3 = node.basis.y*node.mesh.height*.5
	var err := maxf(absf(a.distance_to(b)-length),maxf(
		(node.position-half).distance_to(a),(node.position+half).distance_to(b)))
	max_error = maxf(max_error,err)
	check(err<EPS,"link displaced by "+str(err))

func measure():
	var senses: Array = robot.senses(true)
	check(senses.size()==15,"sensor count")
	for i in 2:
		var arm = robot.arms[i]
		var p: Vector3 = robot.base.to_local(arm.hand.global_position)
		var side := 1. if i==0 else -1.
		var shoulder := Vector3(side*.22,.93,-.08)
		var reach := p.distance_to(shoulder)
		max_reach[i] = maxf(max_reach[i],reach)
		check(p.is_finite() and reach<=.74+EPS,"shoulder extension "+str(reach))
		check(absf(p.x-side*.22)<=.5+EPS and absf(p.y-.835)<=.645+EPS and absf(p.z+.57)<=.25+EPS,"stop "+str(p))
		check(arm.target.distance_to(p)<EPS,"unrealized reach retained")
		link(arm.upper,shoulder,arm.elbow.position,.38)
		link(arm.lower,arm.elbow.position,p,.36)
		var sensor := 4 if i==0 else 10
		var measured := Vector3(senses[sensor]*.72,senses[sensor+1]*1.48,-senses[sensor+2]*1.19)
		check(p.distance_to(measured)<EPS and senses[sensor+3]==arm.closure and senses[sensor+4]==arm.tick_contact,"wrong hand feedback")
		if stage=="wall":
			var hand: Vector3 = arm.hand.position - WALL
			if hand.z<wall_min.z:
				wall_min = hand
			max_lateral = maxf(max_lateral,absf(hand.x))
			check(hand.z>=-.712,"hand passed wall "+str(hand))
			if arm.touched==wall:
				load_ticks[i] += 1
				check(arm.tick_contact>0.,"silent contact")
	var spacing: float = robot.right.hand.position.distance_to(robot.arms[1].hand.position)
	min_spacing = minf(min_spacing,spacing)
	check(spacing>=.178-EPS,"palms overlap "+str(spacing))

func drive(frames: int, commands: Dictionary = {}):
	var m := {}
	for channel in robot.ports:
		m[channel] = commands.get(channel,0.)
	for frame in frames:
		await physics_frame
		tick += 1
		var pose: Transform3D = robot.base.transform
		robot.begin()
		life.advance(m,DT)
		var v: float = (robot.base.position-pose.origin).dot(-robot.base.basis.z)/DT
		var spin := angle_difference(robot.base.rotation.y,pose.basis.get_euler().y)/DT
		check(absf(robot.speed-v)<.002 and absf(robot.spin-spin)<.002,"base encoder")
		if frame==0 and absf(spin)>.001:
			rotations += 1
		measure()

func random_motion(against_wall: bool):
	rotations = 0
	for i in SAMPLES:
		var m := {}
		for channel in robot.ports:
			m[channel] = rng.randf_range(-1.,1.)
		if against_wall:
			m.turn = clampf(robot.base.rotation.y*6.+m.turn,-1.,1.)
			m.drive = -.68 if i%4==3 else .45
			m.reach = 1.
			m.left_reach = 1.
		else:
			m.drive *= .38
		await drive(8,m)
	print(stage," motor batches ",SAMPLES," turns ",rotations," reach ",max_reach," contacts ",load_ticks)
	check(rotations>100,"did not exercise enough turns")

func grasped(i: int, expected: bool):
	var arm = robot.arms[i]
	var item = blocks[i]
	check(arm.grasp==(item if expected else null) and robot.holding(item)==expected,"wrong item "+str(i))
	check(arm.hand.get_collision_exceptions().has(item)==expected,"stale exclusion "+str(i))
	if expected:
		check(arm.hand.to_global(arm.offset).distance_to(item.position)<.09,"lost grip "+str(i))

func restore(save: Dictionary):
	check(life.restore(save),"snapshot rejected")
	for i in 2:
		var arm = robot.arms[i]
		var key: String = arm.prefix
		check(arm.hand.position.distance_to(life.v(save[key+"hand"]))<EPS,"hand pose")
		check(arm.offset.distance_to(life.v(save[key+"offset"]))<EPS,"offset")
		check(absf(arm.closure-save[key+"grip"])<EPS,"closure")
		grasped(i,true)
	measure()
	snapshots += 1

func reject_contact(number: int,delta: Vector3,close: int,commands: Dictionary):
	var where := ORIGIN+Vector3(number*2,0,-5)
	var point := where+Vector3(.25,.83,-.50)+delta
	world.solid(point-Vector3.UP*.1,Vector3(.4,.06,.15),"986331")
	var block = world.toy(point,.14,"c84936","cube")
	fixture(where)
	await drive(close,{"grip":1.})
	var contact := false
	for i in 12:
		await drive(1,commands)
		if robot.right.touched==block:
			contact = true
			check(robot.right.tick_contact>0.,"missing pressure")
		check(not robot.right.grasp,"unexpected attachment")
	check(contact,"missed fixture")
	await drive(8)
	check(not robot.right.grasp,"delayed attachment")

func pad_contacts():
	stage = "pads"
	var where := ORIGIN+Vector3(-8,0,-5)
	world.solid(where+Vector3(0,.727,-.69),Vector3(1.,.06,.3),"986331")
	var ball = world.toy(where+Vector3(.25,.85,-.69),.186,"c84936","ball")
	var fixed = world.toy(where+Vector3(-.208,.827,-.69),.14,"c84936","cube")
	fixed.freeze = true
	fixture(where)
	var unilateral := false
	for i in 22:
		await drive(1,{"grip":1.,"left_grip":1.})
		var left = robot.arms[1]
		unilateral = unilateral or (left.touched==fixed and left.tick_contact>0.)
		check(not left.grasp,"single pad attached")
	check(unilateral,"no single pad pressure")
	check(robot.right.grasp==ball,"round shape missed")
	await drive(38,{"lift":.46})
	check(robot.right.grasp==ball and ball.position.y>where.y+1.,"round shape fell")
	ball.apply_central_impulse(Vector3.RIGHT*.54)
	await drive(3)
	check(not robot.right.grasp and robot.right.closure>.99,"lost contact retained")
	check(not robot.right.hand.get_collision_exceptions().has(ball),"stale exclusion on slip")

func pickups():
	stage = "preclosed"
	await reject_contact(0,Vector3(0,0,-.28),22,{"reach":1.,"grip":1.})
	stage = "closing too late"
	await reject_contact(-1,Vector3(0,0,-.28),14,{"reach":1.,"grip":.15})
	stage = "idle grip"
	await reject_contact(1,Vector3(0,0,-.16),9,{"reach":.25})
	stage = "side"
	await reject_contact(2,Vector3(.16,0,0),8,{"slide":.25,"grip":1.})
	stage = "back"
	await reject_contact(-2,Vector3(0,0,.16),8,{"reach":-.25,"grip":1.})
	await pad_contacts()
	stage = "pickup"
	fixture(TABLE)
	await drive(15,{"reach":.56,"left_reach":.56})
	for i in 2:
		grasped(i,false)
	# Close around both blocks without a palm collision or a moving wrist.
	await drive(22,{"grip":1.,"left_grip":1.})
	for i in 2:
		grasped(i,true)
		var arm = robot.arms[i]
		check(arm.tick_contact>0. and arm.touched==blocks[i],"silent pinch")
		var width: float = arm.fingers[1].position.x-arm.fingers[0].position.x-arm.fingers[0].mesh.size.x
		check(absf(width-.14)<.001,"finger penetration")
	await drive(47,{"lift":.48,"left_lift":.37,"slide":.18,"left_slide":-.12})
	await drive(12,{"left_grip":-.35})
	for i in 2:
		grasped(i,true)
		check(blocks[i].position.y>TABLE.y+.99,"did not lift "+str(i))
	var save: Dictionary = JSON.parse_string(JSON.stringify(life.snapshot()))
	for drop in 2:
		stage = "release "+str(drop)
		await drive(39,{"grip" if drop==0 else "left_grip":-1.})
		grasped(drop,false)
		grasped(1-drop,true)
		check(blocks[drop].position.y<TABLE.y+.91 and blocks[1-drop].position.y>TABLE.y+.99,"independent gravity")
		if drop==1:
			world.free()
			build()
		restore(save)
		# Jolt publishes restored transforms on the next physics tick.
		await drive(1)
		for arm in robot.arms:
			var width: float = arm.fingers[1].position.x-arm.fingers[0].position.x-arm.fingers[0].mesh.size.x
			check(absf(width-.14)<.002,"restored finger penetration")
		await drive(11)
		for i in 2:
			grasped(i,true)
	await drive(45,{"grip":-1.,"left_grip":-1.})
	for i in 2:
		grasped(i,false)

func run():
	var args := OS.get_cmdline_user_args()
	rng.seed = 94237 if args.is_empty() else int(args[0])
	build()
	check(Engine.physics_ticks_per_second==60 and robot.ports.size()==12,"test configuration")
	stage = "plateau"
	fixture(ORIGIN)
	await drive(64,{"slide":-1.,"left_slide":1.})
	check(absf(robot.right.hand.position.x-.089)<EPS,"palm crossing")
	for arm in robot.arms:
		check(arm.tick_contact>.8,"missing reciprocal pressure")
	var still: Vector3 = robot.right.hand.position
	await drive(49,{"left_slide":1.})
	check(still.distance_to(robot.right.hand.position)<EPS,"passive palm jerk")
	for arm in robot.arms:
		check(arm.tick_contact>.39,"unilateral pressure")
	await drive(70,{"reach":1.,"left_reach":1.,"slide":1.,"left_slide":-1.})
	await random_motion(false)
	for i in 2:
		check(max_reach[i]>.739,"never reached full extension")
	stage = "pin"
	fixture(PIN)
	var free = robot.arms[1]
	await drive(72,{"drive":1.})
	check(robot.right.tick_contact>0. and free.tick_contact==0.,"expected one blocked hand")
	var idle: Vector3 = robot.base.to_local(free.hand.position)
	print("Pinned wrist free hand ",idle)
	check(idle.distance_to(Vector3(-.25,.85,-.5))<.001,"undriven free palm moved")
	await drive(30,{"drive":1.,"left_lift":.35,"left_slide":-.16})
	var moved: Vector3 = robot.base.to_local(free.hand.position)-idle
	check(moved.distance_to(Vector3(-.16,.35,0)*.82*.5)<.001,"pin interrupted free arm "+str(moved))
	stage = "wall"
	fixture(WALL)
	await drive(72,{"drive":1.})
	var stopped: Vector3 = robot.base.position
	await drive(120,{"drive":1.})
	check(stopped.distance_to(robot.base.position)<.001,"sliding under sustained load")
	check(absf(stopped.z+.39)<.005 and absf(robot.speed)<.001 and robot.tick_bump>.97,"palm stop")
	check(load_ticks[0]>145 and load_ticks[1]>145,"bilateral load")
	print("Stalled base ",stopped-WALL," clearance ",.8+stopped.z-.254)
	await random_motion(true)
	check(load_ticks[0]>350 and load_ticks[1]>350,"not enough wall contact")
	var blocked: Vector3 = robot.base.position
	await drive(28,{"drive":-1.,"reach":-1.,"left_reach":-1.})
	check(robot.base.position.distance_to(blocked)>.35,"base stuck")
	await pickups()
	print("Min separation ",min_spacing," wall ",wall_min," max lateral ",max_lateral," failures ",failures)
	print("Arms errors: ",errors," ticks ",tick," largest link error ",max_error," snapshots ",snapshots)
	quit(1 if errors else 0)
