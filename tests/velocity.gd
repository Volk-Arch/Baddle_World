extends SceneTree
## Godot --headless --fixed-fps 60 --script res://tests/velocity.gd
const DT := 1./60.
var errors := 0

func _initialize():
	run.call_deferred()

func check(ok: bool, message: String):
	if not ok:
		errors += 1
		push_error(message)

func run():
	var room := preload("res://room.gd").new()
	root.add_child(room)
	var body := room.robot
	var zeros := body.ports.map(func(_port): return 0.)
	check(room.start_servo({}),"legacy startup")
	var pose := body.equilibrium()
	check(not body.velocity_mode and body.intent==pose,"legacy mode must hold the initial pose")
	check(body.regulate(DT)==zeros,"stationary legacy pose")
	var keep := pow(1.-DT/body.RESPONSE_S,6)
	for sign_v in [-1.,1.]:
		# Each sign must work on both sides of the same joint's travel.
		for offset in [-.4,.4]:
			body.head.rotation.y = offset
			for arm in body.arms:
				arm.closure = .5+offset
			check(room.start_servo({"velocity":true}),"velocity startup")
			check(body.intent==zeros and body.regulate(DT)==zeros,"neutral must not centre joints")
			body.intent.fill(sign_v*.3)
			for tick in 6:
				body.regulate(DT)
			for v in body.motor_speed:
				check(is_equal_approx(v,sign_v*.3*(1.-keep)),"positive and negative drives")
			var servo := {"intent":body.intent.duplicate(),"speed":body.motor_speed.duplicate(),"velocity":true}
			var held := body.regulate(DT)
			check(room.start_servo({"resume":{"servo":servo,"arms":2}}),"restore in motion")
			check(body.regulate(DT)==held,"same next drive after restoration")
			body.intent.fill(0.)
			for tick in 6:
				body.regulate(DT)
			for i in body.ports.size():
				check(is_equal_approx(body.motor_speed[i],held[i]*keep),"viscous braking")
			check(room.start_servo({"resume":{"servo":servo,"arms":2},"velocity":false}),"change to position mode")
			check(body.intent.slice(2)==body.equilibrium().slice(2),"restored speed is not a joint target")
			check(body.motor_speed==servo.speed,"preserve inertia across mode changes")
	var legacy := {"intent":pose.slice(0,8),"speed":zeros.slice(0,8)}
	legacy.intent[0] = .4
	check(room.start_servo({"resume":{"servo":legacy}}),"widen legacy position save")
	check(body.intent.slice(8)==body.equilibrium().slice(8),"left arm starts at rest")
	check(room.start_servo({"resume":{"servo":legacy},"velocity":true}),"widen and change to velocity")
	check(body.intent[0]==.4 and body.intent.slice(2)==zeros.slice(2),"old angles must not drive joints")
	check(not room.start_servo({"velocity":"false"}),"reject malformed mode")
	print("Servo mode checks complete. Errors: ",errors)
	quit(1 if errors else 0)
