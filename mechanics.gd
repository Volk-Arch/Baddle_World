extends RefCounted
## One constrained velocity step for the two-arm, current-controlled body.
## Coordinates are speed forward, angular speed to the right and the two
## wrist velocities relative to the chassis (xyz, z points backwards).
## Reflected actuator masses in kg. Gravity is balanced at the hanging rest.
const Arm = preload("res://arm.gd")
const MASS := 12.
const TRACK := .226
const INERTIA := MASS*TRACK*TRACK
const PALM := .25
const ROTOR := 1.75
const LINK := ROTOR+PALM
const RATIO := PALM/LINK
const RATE := Arm.RATE
const TURN := 1.6
const FORCE := LINK*RATE/.2

var robot
var dt: float
var basis: Basis
var p: Array[Vector3] = []
var yaw: Array[Vector3] = []
var v := Vector2.ZERO
var w: Array[Vector3] = []
var old_w: Array[Vector3] = []
var old_hand: Array[Vector3] = []
var impulse: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var wheel := Vector2.ZERO
var xx := MASS
var xy := 0.
var yy := INERTIA
var constraints: Array = []

func axis(i: int, n: Vector3) -> Vector2:
	return Vector2(-n.z,yaw[i].dot(n))

func transport(i: int, velocity: Vector2) -> Vector3:
	return Vector3.FORWARD*velocity.x + yaw[i]*velocity.y

# Kinetic energy = chassis + sum (ROTOR |w|² + PALM |w+Bv|²)/2.
# Eliminate the two wrists analytically. Only a 2x2 system remains.
func inverse(b: Vector2, r: Vector3, l: Vector3) -> Array:
	var rhs := b - RATIO*(axis(0,r)+axis(1,l))
	var u := Vector2(yy*rhs.x-xy*rhs.y,xx*rhs.y-xy*rhs.x)/(xx*yy-xy*xy)
	return [u, r/LINK-RATIO*transport(0,u), l/LINK-RATIO*transport(1,u)]

func kick(d: Array, scale: float):
	v += d[0]*scale
	w[0] += d[1]*scale
	w[1] += d[2]*scale

func wrist(row: Array, i: int) -> Vector3:
	var j := 4+4*i
	return RATE*Vector3(row[j],row[j+1],-row[j+2])

func start():
	var initial: Array = robot.before
	var free: Array = robot.motor_speed
	v = Vector2(initial[0],TURN*initial[1])
	wheel = Vector2(MASS*(free[0]-initial[0]),INERTIA*TURN*(free[1]-initial[1]))
	var thrust: Array[Vector3] = []
	for i in 2:
		var arm = robot.arms[i]
		var at: Vector3 = robot.base.to_local(arm.hand.position)
		p.append(at)
		yaw.append(Vector3(-at.z,0.,at.x))
		var mu := ROTOR*RATIO
		xx += mu
		xy -= mu*at.x
		yy += mu*yaw[i].length_squared()
		w.append(wrist(initial,i))
		old_w.append(w[i])
		old_hand.append(w[i]+transport(i,v))
		thrust.append(LINK*(wrist(free,i)-w[i]))
	kick(inverse(wheel,thrust[0],thrust[1]),1.)

# Unilateral constraints a.v + r.w0 + l.w1 >= limit. The accumulated
# normal impulse can decrease during a sweep but can never pull a surface.
func constrain(a: Vector2, r: Vector3, l: Vector3, limit: float, arm := -1, hit = null):
	var d := inverse(a,r,l)
	var compliance := a.dot(d[0])+r.dot(d[1])+l.dot(d[2])
	var other := Vector3.ZERO
	var point := Vector3.ZERO
	if hit and hit.get_collider() is RigidBody3D and not hit.get_collider().freeze:
		var obj: RigidBody3D = hit.get_collider()
		point = hit.get_position()-obj.global_position
		other = hit.get_normal()
		var torque := point.cross(other)
		compliance += 1./obj.mass + torque.dot(obj.get_inverse_inertia_tensor()*torque)
		limit += other.dot(obj.linear_velocity+obj.angular_velocity.cross(point))
	if compliance>1.e-10:
		constraints.append({"a":a,"r":r,"l":l,"d":d,"limit":limit,"mass":1./compliance,
			"extra":compliance-a.dot(d[0])-r.dot(d[1])-l.dot(d[2]),
			"value":0.,"i":arm,"hit":hit,"other":other,"point":point})

func project():
	for iteration in 24:
		var error := 0.
		for c in constraints:
			var inward: float = c.limit-c.a.dot(v)-c.r.dot(w[0])-c.l.dot(w[1])-c.extra*c.value
			var change := maxf(-c.value,inward*c.mass)
			c.value += change
			kick(c.d,change)
			error = maxf(error,absf(change))
		if error < 1.e-7:
			break

func wrist_stop(i: int, n: Vector3, limit: float):
	constrain(Vector2.ZERO,n if i==0 else Vector3.ZERO,n if i==1 else Vector3.ZERO,limit)

func joints():
	# Box stops and reach sphere, including simultaneous contact at a corner.
	for i in 2:
		var arm = robot.arms[i]
		var low: Vector3 = arm.centre-arm.span
		var high: Vector3 = arm.centre+arm.span
		for j in 3:
			var dir := Vector3.ZERO
			dir[j] = 1.
			wrist_stop(i,dir,minf(0.,(low[j]-p[i][j])/dt))
			wrist_stop(i,-dir,minf(0.,(p[i][j]-high[j])/dt))
		var delta: Vector3 = p[i]-arm.shoulder
		var n := (delta+w[i]*dt).normalized()
		wrist_stop(i,-n,minf(0.,(delta.dot(n)-Arm.LIMIT)/dt))
	var offset := p[0]-p[1]
	var normal := offset.normalized()
	constrain(Vector2.ZERO,normal,-normal,minf(0.,(2.*Arm.RADIUS-offset.length())/dt),-2)

func surface(i: int):
	var node: CharacterBody3D = robot.base if i<0 else robot.arms[i].hand
	var velocity := Vector3.FORWARD*v.x if i<0 else w[i]+transport(i,v)
	var hit := node.move_and_collide(basis*velocity*dt,true,Arm.MARGIN)
	if not hit:
		return
	var n := basis.inverse()*hit.get_normal()
	var speed := n.dot(velocity)
	if speed>=0.:
		return
	var a := Vector2(-n.z,0.) if i<0 else axis(i,n)
	var limit := clampf(hit.get_travel().dot(hit.get_normal())/dt,speed,0.)
	constrain(a,n if i==0 else Vector3.ZERO,n if i==1 else Vector3.ZERO,limit,i,hit)

func reactions():
	for c in constraints:
		if c.value<=0.:
			continue
		if c.i==-2:
			for i in 2:
				var arm = robot.arms[i]
				arm.press(minf(1.,c.value/(dt*FORCE)))
				arm.touched = robot.arms[1-i].hand
				impulse[i] += (c.r if i==0 else c.l)*c.value
		if not c.hit:
			continue
		if c.i>=0:
			var arm = robot.arms[c.i]
			arm.touched = c.hit.get_collider()
			arm.press(minf(1.,c.value/(dt*FORCE)))
			impulse[c.i] += basis.inverse()*c.hit.get_normal()*c.value
		else:
			robot.impact(minf(1.,c.value/MASS))
		if c.other!=Vector3.ZERO:
			c.hit.get_collider().apply_impulse(-c.other*c.value,c.point)

# Resolve any remaining travel after the first swept contact. Use only
# the component tangent to the collision surface, never a normal push.
func slide(arm, step: Vector3):
	var remaining := step
	for k in 3:
		if remaining.length_squared()<1.e-16:
			break
		var hit: KinematicCollision3D = arm.hand.move_and_collide(remaining,false,Arm.MARGIN)
		if not hit:
			break
		arm.touched = hit.get_collider()
		var n := hit.get_normal()
		var rest := hit.get_remainder()
		if rest.dot(n)<0.:
			rest = rest.slide(n)
		if remaining.is_equal_approx(rest):
			break
		remaining = rest

func integrate(m: Dictionary):
	var origin: Transform3D = robot.base.transform
	var prior := [robot.arms[0].hand.position,robot.arms[1].hand.position]
	robot.look(m,dt)
	robot.spin = clampf(v.y,-TURN,TURN)
	robot.base.rotate_y(-robot.spin*dt)
	var travel: Vector3 = -robot.base.basis.z*clampf(v.x,-1.,1.)*dt
	var hit: KinematicCollision3D = robot.base.move_and_collide(travel,false,Arm.MARGIN)
	robot.speed = clampf(v.x,-1.,1.) if not hit else hit.get_travel().dot(-robot.base.basis.z)/dt
	var steps: Array[Vector3] = []
	for i in 2:
		var arm = robot.arms[i]
		var j := 4+i*4
		arm.previous_opening = arm.opening()
		arm.closure = clampf(arm.closure+robot.motor_speed[j+3]*3.*dt,0.,1.)
		arm.target = arm.bounded(p[i]+w[i].clamp(Vector3.ONE*(-RATE),Vector3.ONE*RATE)*dt)
		steps.append(arm.step_from_base(dt))
	# An additional obstacle can shorten a step after the projection.
	var mutual: float = robot.palm_contact(steps,dt)
	for i in 2:
		var arm = robot.arms[i]
		slide(arm,steps[i])
		if mutual>0.:
			arm.press(mutual)
	# Secondary contacts and finite rotation must not stretch a link or
	# cross another wrist. Reject an infeasible configuration as a whole.
	# A world-space transform and its inverse each round at float32
	# precision. At the far edge of town one ULP can exceed the margin.
	var tolerance := maxf(Arm.MARGIN,4. * 1.1920929e-7 * origin.origin.length())
	var invalid: bool = robot.right.hand.position.distance_to(robot.arms[1].hand.position)<2.*Arm.RADIUS-tolerance
	for arm in robot.arms:
		invalid = invalid or arm.strain().length()>tolerance
	if invalid:
		robot.base.transform = origin
		robot.speed = 0.
		robot.spin = 0.
		for i in 2:
			robot.arms[i].hand.position = prior[i]
	for i in 2:
		var arm = robot.arms[i]
		var load: float = arm.finish()
		if robot.muscles and load>0.:
			# Correct both the predicted free velocity and its stroke.
			# Otherwise a static load would leave a fictitious reverse speed.
			var grip := 7+4*i
			robot.motor_speed[grip] = clampf(robot.motor_speed[grip]-dt/robot.RESPONSE_S*load/Arm.MAX_FORCE,-1.,1.)
			var start := inverse_lerp(Arm.OPEN,Arm.CLOSED,arm.previous_opening)
			arm.closure = clampf(start+robot.motor_speed[grip]*3.*dt,0.,1.)
			arm.update_visual()
		# Integrate velocities at the actual stops. Never leave a shaft
		# integrating into the wall while its encoder reports rest.
		var actual: Vector3 = arm.target-p[i]
		if invalid or actual.distance_to(w[i]*dt)>tolerance:
			w[i] = actual/dt
	v = Vector2(robot.speed,robot.spin)
	# Equal and opposite reaction to the force applied to an object by
	# the compliant finger pads. This impulse acts on the next velocity.
	for i in 2:
		var load: Vector3 = robot.base.basis.inverse()*robot.arms[i].pad_force*dt
		if load!=Vector3.ZERO:
			impulse[i] += load
			kick(inverse(axis(i,load),load if i==0 else Vector3.ZERO,load if i==1 else Vector3.ZERO),1.)

func store_speed():
	var row: Array = robot.motor_speed
	row[0] = clampf(v.x,-1.,1.)
	row[1] = clampf(v.y/TURN,-1.,1.)
	for i in 2:
		var j := 4+4*i
		row[j] = clampf(w[i].x/RATE,-1.,1.)
		row[j+1] = clampf(w[i].y/RATE,-1.,1.)
		row[j+2] = clampf(-w[i].z/RATE,-1.,1.)
	apply_stops()

func apply_stops():
	var row: Array = robot.motor_speed
	for i in 2:
		var j := 4+4*i
		var closure: float = robot.arms[i].closure
		if (closure==0. and row[j+3]<0.) or (closure==1. and row[j+3]>0.):
			row[j+3] = 0.
	var head: Vector3 = robot.head.rotation
	if head.y*row[2]<0. and absf(head.y)>=1.4-1.e-6:
		row[2] = 0.
	if (head.x>=robot.MAX_TILT-1.e-6 and row[3]>0.) or (head.x<=robot.MIN_TILT+1.e-6 and row[3]<0.):
		row[3] = 0.

func receptor(x: float, scale: float):
	robot.receptors.append(x/sqrt(scale*scale+x*x))

func vector(value: Vector3, scale: float):
	for j in 3:
		receptor(value[j],scale)

func sense():
	var vertical := 0.
	var roll := 0.
	for i in 2:
		var arm = robot.arms[i]
		var at: Vector3 = arm.target
		# Load crossing each section includes the inertia of the distal mass.
		var dv := w[i]+transport(i,v)-old_hand[i]
		var force := (impulse[i]-PALM*dv)/dt
		var moment: Vector3 = (at-arm.elbow_at(at)).cross(force)
		vector(force,FORCE)
		vector(moment,FORCE*Arm.LOWER)
		vector((at-arm.shoulder).cross(force),FORCE*Arm.LIMIT)
		vertical += force.y
		roll += at.cross(force).z
	# Rightward angular acceleration means greater thrust on the left.
	for side in [1.,-1.]:
		receptor((wheel.x-side*wheel.y/TRACK)/(2.*dt),MASS/(2.*robot.RESPONSE_S))
	# Differences from neutral support. The chassis stays upright.
	for side in [1.,-1.]:
		receptor(-.5*(vertical+side*roll/TRACK),.5*MASS*9.81)
	tension_senses()

func tension_senses():
	# Series force at the motor output, downstream of the transmission
	# and rotor acceleration. Isometric tension survives at zero speed.
	for i in 2:
		for k in 4:
			var j := 4+4*i+k
			var acceleration: float = (robot.motor_speed[j]-robot.before[j])/dt
			var tension: float = robot.delivered[j]-ROTOR/LINK*robot.RESPONSE_S*acceleration
			receptor(tension,1.)

# The wheel prescribes the actual wrist motion. The base ports now move
# pedal and steering controls, so car speed is not a shaft velocity.
func seated(body, previous: Array, interval: float):
	robot = body
	dt = interval
	var q: Array = robot.equilibrium()
	for i in 2:
		for k in 3:
			var j := 4+4*i+k
			robot.motor_speed[j] = clampf((q[j]-previous[j])/(dt*robot.rates[j]),-1.,1.)
	apply_stops()
	# No floor or external limb reaction solver in the driver's seat.
	robot.receptors.resize(22)
	robot.receptors.fill(0.)
	tension_senses()

func step(body, command: Dictionary, interval: float):
	robot = body
	dt = interval
	basis = robot.base.basis
	start()
	joints()
	project()
	for i in [-1,0,1]:
		surface(i)
	project()
	reactions()
	integrate(command)
	store_speed()
	sense()
