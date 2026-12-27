extends SceneTree
## Godot --headless --fixed-fps 60 --script res://tests/mechanics.gd
## Contact constraints must dissipate energy without blocking free travel.
const System = preload("res://mechanics.gd")
var failures := 0

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

func energy(s) -> float:
	var e: float = System.MASS*s.v.x*s.v.x + System.INERTIA*s.v.y*s.v.y
	for i in 2:
		e += System.ROTOR*s.w[i].length_squared()
		e += System.PALM*(s.w[i]+s.transport(i,s.v)).length_squared()
	return e/2.

func _initialize():
	run.call_deferred()

func run():
	var room := preload("res://room.gd").new()
	root.add_child(room)
	var robot := room.robot
	check(room.start_servo({"effort":true}),"start effort")
	robot.before = robot.motor_speed.duplicate()
	for arm in robot.arms:
		arm.hand.position = robot.base.to_global(Vector3(.22*arm.side,.93,-.52))
	var rng := RandomNumberGenerator.new()
	rng.seed = 321
	for trial in 128:
		var s := System.new()
		s.robot = robot
		s.dt = 1./60.
		s.start()
		var i := trial%2
		var n := Vector3(rng.randfn(),rng.randfn(),rng.randfn()).normalized()
		var a := s.axis(i,n)
		var r := n if i==0 else Vector3.ZERO
		var l := n if i==1 else Vector3.ZERO
		s.v = Vector2(rng.randfn(),rng.randfn())
		s.w[i] = -s.transport(i,s.v)-n
		var before := energy(s)
		s.constrain(a,r,l,0.)
		s.project()
		check(absf(n.dot(s.w[i]+s.transport(i,s.v)))<1.e-5,"residual normal velocity")
		check(energy(s)<=before+1.e-5,"passive wall supplied energy")
		var after := energy(s)
		s.constraints.clear()
		s.w[i] += n
		var departing := energy(s)
		s.constrain(a,r,l,0.)
		s.project()
		check(absf(energy(s)-departing)<1.e-6 and s.constraints[0].value==0.,"adhesive wall")
		check(after>=0.,"invalid kinetic energy")
	var contact := System.new()
	contact.robot = robot
	contact.dt = 1./60.
	contact.start()
	contact.w[0] = Vector3(-.25,.4,-.12)
	contact.joints()
	contact.project()
	check(contact.w[0].is_equal_approx(Vector3(-.25,.4,-.12)),"remote hand blocks air")
	print("128 passive contact directions and open gap. Failures ", failures)
	quit(1 if failures else 0)
