extends Node3D
## Mobile base, tilting binocular head and one telescopic arm, in metres.
const PORTS := ["drive","turn","pan","tilt","slide","lift","reach","grip"]
var base := CharacterBody3D.new()
var head := Node3D.new()
var hand := CharacterBody3D.new()
var fingers: Array[Node3D] = []
var forearm: Node3D
var grasp: RigidBody3D
var offset := Vector3.ZERO
var closure := 0.0
var contact := 0.0
var touched: Object
var bump := 0.0
var tick_contact := 0.0
var tick_bump := 0.0
var speed := 0.0
var spin := 0.0
var target := Vector3(0.15,0.89,-0.68)
const SHOULDER := Vector3(0.22,0.93,-0.08)
const MIN_HAND := Vector3(-0.62,0.097,-1.19)
const MAX_HAND := Vector3(0.72,1.48,-0.36)
# At the lower stop the optical axis grazes the rim of the neck.
const MIN_TILT := -atan2(1.36 - 1.20, 0.125)
const RESPONSE_S := 0.2
const RATES := [0.,0.,1.6/1.4,2.2/(0.65-MIN_TILT),0.82/0.67,0.82/0.6915,0.82/0.415,6.]
var intent: Array = []
var motor_speed: Array = []

func build(f):
	base.position = Vector3(0,0,0.99)
	add_child(base)
	base.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var hull := CylinderShape3D.new()
	hull.radius = 0.254
	hull.height = 1.48
	f.collider(base, hull, Vector3.UP * 0.75)
	f.tube(base, Vector3.UP * 0.25, 0.237, 0.37, "294054")
	f.tube(base, Vector3.UP * 0.58, 0.208, 0.38, "268b94", 0.77)
	f.tube(base, Vector3.UP * 0.89, 0.207, 0.37, "f5edd6", 0.96)
	f.tube(base, Vector3.UP * 1.11, 0.125, 0.18, "2b4556")
	for sign_x in [-1,1]:
		var p := Vector3(sign_x*0.226,0.149,0)
		f.tube(base,p,0.148,0.087,"203347").rotation.z = PI / 2
		f.tube(base,p*Vector3(1.2,1,1),0.089,0.01,"ffad32").rotation.z = PI / 2
	base.add_child(head)
	head.position = Vector3(0,1.36,0)
	head.rotation.x = -0.59
	f.box(head, Vector3.ZERO, Vector3(0.42,0.276,0.30), "fff2cf")
	f.box(head, Vector3(0,0,-0.158),Vector3(0.339,0.18,0.035),"192f42")
	for side in [-1,1]:
		f.orb(head,Vector3(side*0.034,0,-0.181),0.022,"5aeee0")
		f.tube(head,Vector3(side*0.214,0,0),0.088,0.04,"f3a92b").rotation.z = PI/2
	f.orb(base,SHOULDER,0.115,"146779")
	forearm = f.tube(base,Vector3.ZERO,0.037,1.0,"ec9c27")
	hand.position = base.to_global(target)
	add_child(hand)
	hand.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	hand.add_collision_exception_with(base)
	base.add_collision_exception_with(hand)
	var skin := SphereShape3D.new()
	skin.radius = 0.089
	f.collider(hand,skin)
	f.orb(hand,Vector3(0,0,0.029),0.073,"255672")
	for side in [-1,1]:
		fingers.append(f.box(hand,Vector3(side*0.086,0,-0.026),Vector3(0.029,0.066,0.117),"fff1da"))
	update_arm()

func update_arm():
	var local := base.to_local(hand.position)
	var axis := local - SHOULDER
	forearm.position = (SHOULDER + local) / 2
	forearm.basis = Basis(Quaternion(Vector3.UP, axis.normalized())).scaled_local(Vector3(1,axis.length(),1))
	hand.basis = base.basis
	for i in 2:
		fingers[i].position.x = (2*i-1) * (0.091 - closure*0.051)

func begin():
	contact = 0.0
	bump = 0.0

func begin_tick():
	tick_contact = 0.0
	tick_bump = 0.0

func press(amount: float):
	tick_contact = maxf(tick_contact,amount)
	contact = maxf(contact,amount)

func impact(amount: float):
	tick_bump = maxf(tick_bump,amount)
	bump = maxf(bump,amount)

func equilibrium() -> Array:
	var p := base.to_local(hand.position)
	return [0.,0.,-head.rotation.y/1.4,2.*inverse_lerp(MIN_TILT,0.65,head.rotation.x)-1.,
		(p.x-0.05)/0.67,(p.y-0.7885)/0.6915,(-p.z-0.775)/0.415,2.*closure-1.]

func regulate(dt: float) -> Array:
	# A free shaft holds speed. A joint holds an equilibrium angle or extension.
	# Its restoring force and viscous damping act at each physics tick, including
	# while no new intention arrives. Both have the same finite torque budget.
	var q := equilibrium()
	var omega := 1. / RESPONSE_S
	for i in PORTS.size():
		var rate: float = RATES[i]
		var v: float = motor_speed[i]
		var acceleration: float = omega * (intent[i]-v)
		if rate > 0.:
			acceleration = omega * (omega * (intent[i]-q[i]) / rate - 2. * v)
		motor_speed[i] = clampf(v + clampf(acceleration,-omega,omega)*dt,-1.,1.)
	return motor_speed.duplicate()

func look(m: Dictionary,dt: float):
	head.rotation.y = clampf(head.rotation.y - m.pan * dt * 1.6, -1.4, 1.4)
	head.rotation.x = clampf(head.rotation.x + m.tilt * dt * 1.1, MIN_TILT, 0.65)

func strain() -> Vector3:
	var local := base.to_local(hand.position)
	return local - local.clamp(MIN_HAND,MAX_HAND)

func move(m: Dictionary, dt: float):
	var old_base := base.transform
	var old_hand := hand.position
	var stretched := strain().length()
	spin = m.turn * 1.6
	base.rotate_y(-spin * dt)
	var travel: Vector3 = -base.basis.z * m.drive * dt
	var hit := base.move_and_collide(travel)
	speed = m.drive
	if hit:
		speed = hit.get_travel().dot(-base.basis.z) / dt
		var force := absf(m.drive-speed)
		impact(force)
		if hit.get_collider() is RigidBody3D:
			hit.get_collider().apply_central_impulse(-hit.get_normal() * force * 0.045)
	look(m,dt)
	target += Vector3(m.slide, m.lift, -m.reach) * 0.82 * dt
	target = target.clamp(MIN_HAND,MAX_HAND)
	closure = clampf(closure + m.grip * dt * 3.0,0,1)
	var motion := (base.to_global(target)-hand.position).limit_length(2.4*dt)
	var collision := hand.move_and_collide(motion)
	touched = collision.get_collider() if collision else null
	if collision:
		var other := touched
		var pressure := maxf(0.0, -motion.dot(collision.get_normal()) / dt)
		press(clampf(0.12 + pressure,0,1))
		if other is RigidBody3D:
			if closure > 0.35 and not grasp:
				grasp = other
				offset = hand.to_local(grasp.position)
				hand.add_collision_exception_with(grasp)
			elif not grasp:
				other.apply_central_impulse(-collision.get_normal() * pressure * 0.037)
	# A blocked end effector loads the chassis too. Project the chassis onto
	# the joint travel box along the reaction, subject to its own collisions.
	var load := strain()
	if load.length() > base.safe_margin:
		var reaction := base.basis * Vector3(load.x,0,load.z)
		base.move_and_collide(reaction.limit_length(2.4 * dt))
		# If both bodies are wedged the attempted displacement is inadmissible.
		# A legacy save already outside the stops can still release its strain.
		if strain().length() > maxf(stretched,base.safe_margin):
			base.transform = old_base
			hand.position = old_hand
			spin = 0
		speed = (base.position - old_base.origin).dot(-base.basis.z) / dt
		impact(absf(m.drive-speed))
	target = base.to_local(hand.position).clamp(MIN_HAND,MAX_HAND)
	if grasp:
		var gap := hand.to_global(offset) - grasp.position
		if closure < 0.22 or gap.length() > 0.20:
			hand.remove_collision_exception_with(grasp)
			grasp = null
		else:
			press(closure)
			grasp.apply_central_force((gap*165.0 - grasp.linear_velocity*8.6).limit_length(23.0))
	update_arm()

func senses(instant := false) -> Array:
	var local := base.to_local(hand.position)
	return [speed,spin/1.6,-head.rotation.y/1.4,head.rotation.x/1.32,
		local.x/0.72,local.y/1.48,-local.z/1.19,closure,
		tick_contact if instant else contact,tick_bump if instant else bump]

