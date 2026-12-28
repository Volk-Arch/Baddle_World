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
# Parallel jaws. Half the clear opening, in metres, at the actuator stops.
const OPEN := .120
const CLOSED := .025
const FINGER := .029
const PINCH := .175
const PAD := .016
const MAX_FORCE := 23.
const STIFFNESS := 900.
const DAMPING := 8.6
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
var previous_opening := OPEN
var pressed: RigidBody3D
var stops := Vector2.ZERO
var contact := 0.
var tick_contact := 0.
var touched: Object
var pad_force := Vector3.ZERO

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
	if articulated:
		f.box(hand,Vector3(0,0,.025),Vector3(2.*OPEN+FINGER,.058,.035),"255672")
	for i in [-1,1]:
		if articulated:
			fingers.append(f.box(hand,Vector3(0,0,-.091),Vector3(FINGER,.066,.232),"fff1da"))
		else:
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

func elbow_at(p: Vector3) -> Vector3:
	var delta := p - shoulder
	var axis := delta.normalized()
	var pole := Vector3(side,-.76,0).slide(axis).normalized()
	var along := (UPPER*UPPER-LOWER*LOWER+delta.length_squared())/(2.*delta.length())
	return shoulder+axis*along+pole*sqrt(maxf(0.,UPPER*UPPER-along*along))

func update_visual():
	var p := base.to_local(hand.position)
	if articulated:
		elbow.position = elbow_at(p)
		align_link(upper,shoulder,elbow.position)
		align_link(lower,elbow.position,p)
	else:
		align_link(lower,shoulder,p)
		lower.scale.y = p.distance_to(shoulder)
	hand.basis = base.basis
	for i in 2:
		var x := maxf(opening(),stops[i])+FINGER*.5 if articulated else .091-closure*.051
		fingers[i].position.x = (2*i-1)*x

func opening() -> float:
	return lerpf(OPEN,CLOSED,closure)

func coordinates(local: Vector3, closed: float) -> Array:
	var p := (local-centre)/span
	return [p.x,p.y,-p.z,2.*closed-1.]

func equilibrium() -> Array:
	return coordinates(base.to_local(hand.position),closure)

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
	pressed = null
	stops = Vector2.ZERO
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
	previous_opening = opening()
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
			if not articulated and closure>.35:
				take(touched,hand.to_local(touched.position))
			else:
				touched.apply_central_impulse(-collision.get_normal()*pressure*.037)

# Probe the actual collision surfaces along the two opposing finger pads.
# Resolve after chassis constraints, even if the palm itself did not move.
func pinch() -> float:
	var gap := opening()
	var previous := pressed
	pressed = null
	stops = Vector2.ZERO
	if not grasp and not previous and gap>=previous_opening:
		return 0.
	var space := hand.get_world_3d().direct_space_state
	var mid := hand.to_global(Vector3.FORWARD*PINCH)
	var ray := PhysicsRayQueryParameters3D.create(hand.global_position,mid)
	ray.exclude = [hand.get_rid()]
	var front := space.intersect_ray(ray)
	if front.is_empty() or not front.collider is RigidBody3D:
		return 0.
	var item: RigidBody3D = front.collider
	if grasp and grasp!=item:
		return 0.
	ray.hit_from_inside = true
	var edges := Vector2.ZERO
	for i in 2:
		var outward := hand.global_basis.x*(2*i-1)
		ray.from = mid+outward*OPEN
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or hit.collider!=item or outward.dot(hit.normal)<.7:
			return 0.
		edges[i] = outward.dot(hit.position-mid)
	var near_edge := minf(edges.x,edges.y)
	var far_edge := maxf(edges.x,edges.y)
	if far_edge<=gap:
		return 0.
	# New contact requires crossing the first surface from outside.
	# Sliding an already compressed hand onto a body cannot start a pinch.
	if not grasp and previous!=item and (gap>=previous_opening or previous_opening<far_edge):
		return 0.
	stops = edges
	if not touched:
		touched = item
	if near_edge<=gap:
		# A single pad can push the body but cannot lift it.
		if not grasp:
			pressed = item
			var inward := hand.global_basis.x*signf(edges.x-edges.y)
			var force := clampf((far_edge-gap)*STIFFNESS-item.linear_velocity.dot(inward)*DAMPING,0.,MAX_FORCE)
			pad_force = -inward*force
			item.apply_central_force(-pad_force)
			press(force/MAX_FORCE)
		return 0.
	if not grasp:
		if far_edge-near_edge>2.*PAD:
			return 0.
		take(item,hand.to_local(item.position))
	# Finger travel beyond a stop loads the compliant transmission.
	return minf(MAX_FORCE,(near_edge-gap)*STIFFNESS)

func finish() -> float:
	pad_force = Vector3.ZERO
	target = bounded(base.to_local(hand.position))
	var force := MAX_FORCE
	if articulated:
		hand.basis = base.basis
		force = pinch()
	elif closure<.22:
		force = 0.
	if grasp:
		var gap := hand.to_global(offset)-grasp.position
		if force<=0. or gap.length()>(.09 if articulated else .20):
			release()
		else:
			press(force/MAX_FORCE if articulated else closure)
			pad_force = -(gap*165.-grasp.linear_velocity*DAMPING).limit_length(force)
			grasp.apply_central_force(-pad_force)
	update_visual()
	# Mean normal load on the two driven pads. A single pad does half
	# the work at a given closure speed. Tangential payload acts on the wrist.
	if pressed:
		return pad_force.length()/2.
	return force if grasp else 0.
