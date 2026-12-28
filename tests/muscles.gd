extends SceneTree
## Godot --headless --fixed-fps 60 --script res://tests/muscles.gd
const Muscle = preload("res://muscle.gd")
const DT := 1./60.
var errors := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		errors += 1
		push_error(message)

func run():
	for speed in [-1.,-.5,0.,.5,1.]:
		var m := Muscle.new(1)
		for u in [.02,-.02,1.,-1.,.0]:
			for tick in 60:
				var reserve: float = m.reserve[0]
				var f: float = m.step([u],[speed],[],DT)[0]
				check(is_equal_approx(m.power, absf(u)*reserve),"supply")
				check(absf(f*f+maxf(f*speed,0.)-m.power)<1.e-12,"power balance")
				check(f*u>=0. and absf(f)<=1.,"polarity and limit")
	var pair := Muscle.new(2)
	var force: Array
	force = pair.step([.02,-.02],[0.,-.5],[],DT)
	print("2% excitation at stall / in motion: ",force)
	check(is_equal_approx(force[0],sqrt(.02)) and absf(force[1])<force[0],"weak excitation")
	var saved := pair.snapshot()
	var clone := Muscle.new(2)
	check(clone.restore(saved),"restore")
	var moving := pair.step([.02,-.02],[.5,-.5],[],DT)
	check(moving==clone.step([.02,-.02],[.5,-.5],[],DT),"same torque after restore")
	check(pair.step([0.,0.],[.5,-.5],[],DT)==[0.,0.] and pair.power==0.,"power off")
	check(saved.reserve!=pair.reserve,"independent snapshots")
	saved.reserve[1] = -1.
	check(not clone.restore(saved),"invalid reserve")
	var hot := Muscle.new(2)
	for tick in 3600:
		force = hot.step([1.,0.],[0.,0.],[],DT)
	print("Full excitation after 60 s at stall: ",force," reserve ",hot.reserve)
	check(absf(force[0]-sqrt(.5))<.005 and hot.reserve[1]==1.,"local thermal equilibrium")
	var cooled: float = hot.reserve[0]
	check(hot.step([1.,0.],[0.,0.],[0.,1.],DT)==[0.,0.] and hot.power==0.,"open circuit")
	check(hot.reserve[0]>cooled,"cooling")
	var half := Muscle.new(1)
	var whole := Muscle.new(1)
	for tick in 60:
		whole.step([.02],[0.],[],DT)
		for sub in 2:
			half.step([.02],[0.],[],DT/2.)
	check(absf(whole.reserve[0]-half.reserve[0])<1.e-5,"thermal convergence")
	check_wheel()
	await check_pads()
	print("Muscle checks complete. Errors: ",errors)
	quit(1 if errors else 0)

func check_wheel():
	var room := preload("res://room.gd").new()
	root.add_child(room)
	var body := room.robot
	room.record_history = true
	check(not room.start_servo({"effort":true,"muscles":true}),"muscles require reactions")
	check(room.start_servo({"effort":true,"loads":1,"muscles":true}),"active startup")
	var car = room.life.car
	car.seat(body,true)
	body.intent[4] = .02
	body.intent[7] = .5
	body.intent[11] = .5
	for tick in 60:
		body.begin_tick()
		var speeds := body.regulate(DT)
		for i in speeds.size():
			room.motors[body.ports[i]] = speeds[i]
		car.step(body,room.motors,DT)
	check(absf(body.motor_speed[4])<1.e-5,"resting wheel cannot spin the wrist")
	check(body.loads().size()==30 and body.loads()[22]>.1,"isometric tension at the wheel")
	room.queue_free()

func check_pads():
	var room := preload("res://room.gd").new()
	root.add_child(room)
	room.set_physics_process(false)
	room.set_process(false)
	room.record_history = true
	var body := room.robot
	for arm in body.arms:
		arm.target = Vector3(arm.shoulder.x,.68,-.42)
	room.life.place_robot(Vector3(0,40,0),0,body.REST_TILT)
	var pad := body.right.hand.to_global(Vector3.FORWARD*body.Arm.PINCH)
	var block = room.world.toy(pad,.14,"c84936","cube")
	block.freeze = true
	check(room.start_servo({"effort":true,"loads":1,"muscles":true}),"grip test startup")
	body.intent[7] = .8
	body.intent[11] = .8
	for tick in 240:
		await physics_frame
		body.begin_tick()
		var speeds := body.regulate(DT)
		for i in speeds.size():
			room.motors[body.ports[i]] = speeds[i]
		body.move(room.motors,DT)
	var held := body.right
	print("Same input, closure against block / in air: ",held.closure," / ",body.arms[1].closure)
	check(held.grasp==block and held.tick_contact>0.,"loaded jaw")
	check(held.closure<body.arms[1].closure,"pad reaction limits closure")
	check(absf(body.delivered[7]-held.closure-held.tick_contact)<.01,"motor balances spring and load")
	# A compressed single pad is neither a free hand nor an attachment.
	var left = body.arms[1]
	var side = room.world.toy(left.hand.to_global(Vector3(.035,0,-body.Arm.PINCH)),.14,"c84936","cube")
	side.freeze = true
	room.life.bodies[0] = block
	room.life.bodies[1] = side
	await physics_frame
	left.previous_opening = left.OPEN
	left.closure = .25
	check(left.finish()>0. and left.pressed==side and not left.grasp,"one pad under pressure")
	var saved = JSON.parse_string(JSON.stringify(room.life.snapshot()))
	left.release()
	check(room.life.restore(saved),"restore pad contact")
	await physics_frame
	left.previous_opening = left.opening()
	check(left.finish()>0. and left.pressed==side and not left.grasp,"pressure persists without a grasp")
	left.closure = 0.
	check(left.finish()==0. and not left.pressed,"release the pad")
