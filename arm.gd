extends RefCounted
## One independent palm. The rigid links follow its measured position, including
## contacts and chassis motion. Coordinates are in the chassis frame (metres).
const UPPER := .38
const LOWER := .36
const LIMIT := UPPER + LOWER
const LEGACY_LOW := Vector3(-.62,.097,-1.19)
const LEGACY_HIGH := Vector3(.72,1.48,-.36)
const RATE := .82
const RADIUS := .089
const MARGIN := .00001
var base: CharacterBody3D
var hand: CharacterBody3D
var fingers: Array[Node3D] = []
var shoulder: Vector3
var upper: Node3D
var lower: Node3D
var elbow: Node3D
var articulated: bool
var side: float
var prefix: String
var centre: Vector3
var span: Vector3
var target: Vector3
var grasp: RigidBody3D
var offset := Vector3.ZERO
var closure := 0.
var contact := 0.
var tick_contact := 0.
var touched: Object

func build(f,robot,direction: float,hinge: bool):
	base = robot.base
	side = direction
	prefix = "" if side>0 else "left_"
	articulated = hinge
	shoulder = Vector3(.22*side,.93,-.08)
	centre = Vector3(.05,.7885,-.775)
	span = Vector3(.67,.6915,.415)
	target = Vector3(.15,.89,-.68)
	if articulated:
		centre = Vector3(.22*side,.835,-.57)
		span = Vector3(.50,.645,.25)
		target = Vector3(.25*side,.85,-.5)
		upper = f.tube(base,Vector3.ZERO,.053,UPPER,"237889")
		elbow = f.orb(base,Vector3.ZERO,.072,"16394c")
		f.tube(elbow,Vector3.ZERO,.044,.149,"ffc15a").rotation.z = PI/2
		lower = f.tube(base,Vector3.ZERO,.044,LOWER,"ec9c27")
	else:
		lower = f.tube(base,Vector3.ZERO,.037,1.,"ec9c27")
	f.orb(base,shoulder,.115,"146779")
	hand = CharacterBody3D.new()
	robot.add_child(hand)
	hand.position = base.to_global(target)
	hand.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	hand.add_collision_exception_with(base)
	base.add_collision_exception_with(hand)
	var skin := SphereShape3D.new()
	skin.radius = RADIUS
	f.collider(hand,skin)
	f.orb(hand,Vector3(0,0,.029),.073,"255672")
	for i in [-1,1]:
		fingers.append(f.box(hand,Vector3(i*.086,0,-.026),Vector3(.029,.066,.117),"fff1da"))
	update_visual()

func bounded(p: Vector3) -> Vector3:
	if not articulated:
		return p.clamp(LEGACY_LOW,LEGACY_HIGH)
	# Intersect the mechanical end stops with the ball about the shoulder.
	# A palm stays in front of the chest, so the elbow plane is nonsingular.
	p = p.clamp(centre-span,centre+span)
	var delta := p - shoulder
	# At full extension a straight radial projection can cross the chest stop.
	var z := minf(delta.limit_length(LIMIT).z,centre.z+span.z-shoulder.z)
	var xy := Vector2(delta.x,delta.y).limit_length(sqrt(maxf(0.,LIMIT*LIMIT-z*z)))
	return shoulder + Vector3(xy.x,xy.y,z)

func align_link(node: Node3D,a: Vector3,b: Vector3):
	node.position = (a+b)*.5
	node.basis = Basis(Quaternion(Vector3.UP,(b-a).normalized()))

func update_visual():
	var p := base.to_local(hand.position)
	if articulated:
		var delta := p - shoulder
		var axis := delta.normalized()
		var pole := Vector3(side,-.76,0).slide(axis).normalized()
		var along := (UPPER*UPPER-LOWER*LOWER+delta.length_squared())/(2.*delta.length())
		elbow.position = shoulder+axis*along+pole*sqrt(maxf(0.,UPPER*UPPER-along*along))
		align_link(upper,shoulder,elbow.position)
		align_link(lower,elbow.position,p)
	else:
		align_link(lower,shoulder,p)
		lower.scale.y = p.distance_to(shoulder)
	hand.basis = base.basis
	for i in 2:
		fingers[i].position.x = (2*i-1) * (.091 - closure*.051)

func equilibrium() -> Array:
	var p := (base.to_local(hand.position)-centre)/span
	return [p.x,p.y,-p.z,2.*closure-1.]

func senses(instant: bool) -> Array:
	var local := base.to_local(hand.position)
	return [local.x/.72,local.y/1.48,-local.z/1.19,closure,tick_contact if instant else contact]

func strain() -> Vector3:
	return strain_at(hand.position)

func strain_at(at: Vector3) -> Vector3:
	var p := base.to_local(at)
	return p - bounded(p)

func press(amount: float):
	tick_contact = maxf(tick_contact,amount)
	contact = maxf(contact,amount)

func release():
	if grasp:
		hand.remove_collision_exception_with(grasp)
		grasp = null
		offset = Vector3.ZERO

func take(item: RigidBody3D,at: Vector3):
	grasp = item
	offset = at
	hand.add_collision_exception_with(item)

func motion(m: Dictionary,dt: float) -> Vector3:
	var v := Vector3(m[prefix+"slide"],m[prefix+"lift"],-m[prefix+"reach"])
	target = bounded(target+v*RATE*dt)
	closure = clampf(closure+m[prefix+"grip"]*dt*3.,0,1)
	return step_from_base(dt)

func step_from_base(dt: float) -> Vector3:
	return (base.to_global(target)-hand.position).limit_length(2.4*dt)

func available(step: Vector3) -> Vector3:
	var hit := hand.move_and_collide(step,true,MARGIN)
	return hit.get_travel() if hit else step

func move(step: Vector3,dt: float):
	var collision := hand.move_and_collide(step,false,MARGIN if articulated else .001)
	touched = collision.get_collider() if collision else null
	if collision:
		var pressure := maxf(0.,-step.dot(collision.get_normal()) / dt)
		press(clampf(.12+pressure,0,1))
		if touched is RigidBody3D and not grasp:
			if closure>.35:
				take(touched,hand.to_local(touched.position))
			else:
				touched.apply_central_impulse(-collision.get_normal()*pressure*.037)

func finish():
	target = bounded(base.to_local(hand.position))
	if grasp:
		var gap := hand.to_global(offset) - grasp.position
		if closure < .22 or gap.length() > .20:
			release()
		else:
			press(closure)
			grasp.apply_central_force((gap*165.0 - grasp.linear_velocity*8.6).limit_length(23.0))
	update_visual()
