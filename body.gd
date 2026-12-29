extends Node3D
## Mobile base, tilting binocular head and independently actuated arms.
const Arm = preload("res://arm.gd")
const Mechanics = preload("res://mechanics.gd")
const Muscle = preload("res://muscle.gd")
const PORTS := ["drive","turn","pan","tilt","slide","lift","reach","grip"]
const LEFT := ["left_slide","left_lift","left_reach","left_grip"]
const EAR_X := 0.214 # centres of the two side discs, in head coordinates
var ports := PORTS.duplicate()
var base := CharacterBody3D.new()
var head := Node3D.new()
var right := Arm.new()
var arms: Array[Arm] = [right]
var bump := 0.
var tick_bump := 0.
var speed := 0.
var spin := 0.
# At the lower stop the optical axis grazes the rim of the neck.
# The supported head rests at about -15 degrees.
const MIN_TILT := -atan2(1.36 - 1.20, 0.125)
const MAX_TILT := 0.25
const REST_TILT := -0.26
const TILT_RATE := 1.1
const RESPONSE_S := .2
var rates := [0.,0.,1.6/1.4,2.*TILT_RATE/(MAX_TILT-MIN_TILT)]
var intent: Array = []
var motor_speed: Array = []
var before: Array = []
var delivered: Array = []
var receptors: Array = []
var velocity_mode := false
var effort_mode := false
var muscles: Muscle
var rest: Array = []

func build(f,count := 2):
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
		f.tube(head,Vector3(side*EAR_X,0,0),0.088,0.04,"f3a92b").rotation.z = PI/2
	if count>0:
		configure(f,count)

# Choose the body before spawning, once the controller has agreed on channels.
func configure(f,count: int):
	if count==2:
		ports.append_array(LEFT)
		arms.append(Arm.new())
	for arm in arms:
		arm.build(f,self,1. if arm==right else -1.,count==2)
		rates.append_array([Arm.RATE/arm.span.x,Arm.RATE/arm.span.y,Arm.RATE/arm.span.z,6.])

	# Zero strain of the supported head (natural slight downward rest) and ready waist-level arms.
	rest = [0.,0.,0.,pitch_coordinate(REST_TILT)]
	for arm in arms:
		var palm := arm.bounded(Vector3(arm.shoulder.x, 0.68, -0.42))
		rest.append_array(arm.coordinates(palm,0.))

	if count==2:
		# Jolt sees each kinematic body at the preceding physics tick. Resolve
		# this pair together so both can move during the same interval.
		right.hand.add_collision_exception_with(arms[1].hand)
		arms[1].hand.add_collision_exception_with(right.hand)

func holding(item) -> bool:
	for arm in arms:
		if arm.grasp==item and item:
			return true
	return false

func begin():
	for arm in arms:
		arm.contact = 0.
	bump = 0.

func begin_tick():
	receptors.clear()
	for arm in arms:
		arm.tick_contact = 0.
		arm.touched = null
	tick_bump = 0.

func impact(amount: float):
	tick_bump = maxf(tick_bump,amount)
	bump = maxf(bump,amount)

func pitch_coordinate(angle: float) -> float:
	return 2.*inverse_lerp(MIN_TILT,MAX_TILT,angle)-1.

func equilibrium() -> Array:
	var q := [0.,0.,-head.rotation.y/1.4,pitch_coordinate(head.rotation.x)]
	for arm in arms:
		q.append_array(arm.equilibrium())
	return q

func regulate(dt: float, transmission: Array = []) -> Array:
	# With an active current, only the transmitted excitation does work.
	# The spring, dissipation and inertia remain even with a disconnected lead.
	var q := [] if velocity_mode else equilibrium()
	var omega := 1. / RESPONSE_S
	before = motor_speed.duplicate()
	delivered = muscles.step(intent, before, transmission, dt) if muscles else intent.duplicate()
	for i in ports.size():
		var rate: float = rates[i]
		if not muscles and i==3:
			rate = .75/(MAX_TILT-MIN_TILT)  # Legacy damping and position servo.
		var v: float = motor_speed[i]
		var u: float = delivered[i]
		if effort_mode and not muscles and not transmission.is_empty():
			u *= transmission[i]
			delivered[i] = u
		var acceleration := omega * (u-v)
		if rate > 0. and effort_mode:
			# q' = rate*v. Full excitation balances the spring at the
			# furthest stop. Critical damping in physical seconds.
			# Legacy direct servos used a separate upward tilt gain.
			# Active drives use the same torque law and the loaded rest pose.
			var eff_u := u * 0.35 if not muscles and i == 3 and u > 0. else u
			var travel := 1. + absf(rest[i])
			var frequency := sqrt(omega * rate / travel)
			acceleration = omega * (eff_u-(q[i]-rest[i])/travel) - 2.*frequency*v
		elif rate > 0. and not velocity_mode:
			acceleration = omega * (omega * (u-q[i]) / rate - 2. * v)
		motor_speed[i] = clampf(v + clampf(acceleration,-omega,omega)*dt,-1.,1.)
	return motor_speed.duplicate()

func look(m: Dictionary,dt: float):
	head.rotation.y = clampf(head.rotation.y - m.pan * dt * 1.6, -1.4, 1.4)
	head.rotation.x = clampf(head.rotation.x + m.tilt * dt * TILT_RATE, MIN_TILT, MAX_TILT)

func palm_contact(steps: Array[Vector3],dt: float) -> float:
	# Sweep two spheres in their relative frame. Respect a wall stopping
	# either palm before contact. Tangential motion remains unconstrained.
	var offset := right.hand.position-arms[1].hand.position
	var diameter := 2.*Arm.RADIUS
	if offset.length()>diameter+steps[0].length()+steps[1].length():
		return 0.
	var a := right.available(steps[0])
	var b := arms[1].available(steps[1])
	var delta := a-b
	var toward := -offset.dot(delta)
	var gap := maxf(0.,offset.length_squared()-diameter*diameter)
	var discriminant := toward*toward-delta.length_squared()*gap
	if toward<=0. or discriminant<=0.:
		return 0.
	var time := gap/(toward+sqrt(discriminant))
	if time>=1.:
		return 0.
	var normal := (offset+time*delta).normalized()
	# Each actuator resists a stop. Remove only inward motion, without
	# transferring an attempted displacement into an idle or pinned wrist.
	var u := maxf(0.,-a.dot(normal))
	var v := maxf(0.,b.dot(normal))
	var lost := -(1.-time)*delta.dot(normal)
	if u>0.:
		steps[0] = a+normal*(lost*u/(u+v))
	if v>0.:
		steps[1] = b-normal*(lost*v/(u+v))
	return clampf(lost/(2.*dt),0.,1.)

func brace(steps: Array[Vector3],old_base: Transform3D,dt: float) -> bool:
	# An unobstructed wrist follows its shoulder. First find whether the
	# requested chassis pose would put either stopped wrist out of reach.
	var pinned := {}
	for i in arms.size():
		var arm := arms[i]
		if arm.strain().length()>Arm.MARGIN:
			var point := arm.hand.position+arm.available(steps[i])
			if arm.strain_at(point).length()>Arm.MARGIN:
				pinned[i] = point
	if pinned.is_empty():
		return false
	for i in pinned:
		var load := arms[i].strain_at(pinned[i])
		var shift := base.basis*Vector3(load.x,0,load.z)
		base.move_and_collide(shift.limit_length(2.4*dt))
	var rejected := false
	for i in pinned:
		if arms[i].strain_at(pinned[i]).length()>Arm.MARGIN:
			base.transform = old_base
			spin = 0.
			rejected = true
			break
	# Only the supported palms keep their pressure against the obstacle.
	# Re-evaluate the other targets from the actual pose, once per motor tick.
	for i in arms.size():
		if rejected or not pinned.has(i):
			steps[i] = arms[i].step_from_base(dt)
	return true

func move(m: Dictionary,dt: float):
	if effort_mode and arms.size()==2:
		Mechanics.new().step(self,m,dt)
		return
	var old_base := base.transform
	var old_hands := []
	for arm in arms:
		old_hands.append(arm.hand.position)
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
	var steps: Array[Vector3] = []
	for arm in arms:
		steps.append(arm.motion(m,dt))
	var loaded := arms.size()==2 and brace(steps,old_base,dt)
	var pressure := palm_contact(steps,dt) if arms.size()==2 else 0.
	for i in arms.size():
		arms[i].move(steps[i],dt)
		if pressure>0.:
			arms[i].press(pressure)
			if not arms[i].touched:
				arms[i].touched = arms[1-i].hand
	# The base is shared. Resolve each blocked palm against the hull, then
	# check both constraints together. Never stretch a link through a wall.
	var tolerance := Arm.MARGIN if arms.size()==2 else base.safe_margin
	for arm in arms:
		var load := arm.strain()
		if load.length() > tolerance:
			loaded = true
			var reaction := base.basis * Vector3(load.x,0,load.z)
			base.move_and_collide(reaction.limit_length(2.4*dt))
	if loaded:
		for arm in arms:
			if arm.strain().length() > tolerance:
				base.transform = old_base
				for i in arms.size():
					arms[i].hand.position = old_hands[i]
				spin = 0.
				break
		speed = (base.position-old_base.origin).dot(-base.basis.z)/dt
		impact(absf(m.drive-speed))
	for arm in arms:
		arm.finish()

func loads() -> Array:
	if receptors.is_empty():
		# No contact with the floor through these wheels when seated.
		receptors.resize(30)
		receptors.fill(0.)
	return receptors

func senses(instant := false) -> Array:
	var row := [speed,spin/1.6,-head.rotation.y/1.4,head.rotation.x/1.32]
	row.append_array(right.senses(instant))
	row.append(tick_bump if instant else bump)
	if arms.size()==2:
		row.append_array(arms[1].senses(instant))
	return row
