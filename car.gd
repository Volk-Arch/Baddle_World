extends CharacterBody3D
## Compact electric car. Bicycle steering, signed throttle, rolling and aerodynamic drag.
var driving := false
var speed := 0.0
var wheel_angle := 0.0
var exit_time := 0.0
var distance := 0.0
var rolling: Array[Node3D] = []
var steering: Array[Node3D] = []
var handle := AnimatableBody3D.new()
var steering_wheel: Node3D
var engine_phase := 0.0
var headlights := SpotLight3D.new()

func _init():
	position = Vector3(6.85,0,1.03)
	rotation.y = PI

func build(f):
	motion_mode = MOTION_MODE_FLOATING
	add_child(headlights)
	headlights.position = Vector3(0,0.69,-1.89)
	headlights.rotation.x = -0.13
	headlights.spot_angle = 33
	headlights.spot_range = 16
	headlights.light_color = Color("fff1d8")
	headlights.light_energy = 3.2
	headlights.visible = false
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.72,1.41,3.68)
	f.collider(self,shape,Vector3(0,0.83,0))
	f.box(self,Vector3(0,0.49,0),Vector3(1.74,0.42,3.64),"dc5039")
	f.box(self,Vector3(0,0.77,0.03),Vector3(1.68,0.19,3.52),"ec6a3c")
	f.box(self,Vector3(0,0.99,0.87),Vector3(1.59,0.33,0.36),"294459")
	f.box(self,Vector3(0,1.64,0.16),Vector3(1.76,0.104,2.25),"fff3d5")
	f.box(self,Vector3(0,0.92,-0.91),Vector3(1.59,0.18,0.26),"24374b")
	steering_wheel = Node3D.new()
	steering_wheel.position = Vector3(-0.33,1.04,-0.62)
	add_child(steering_wheel)
	var ring := TorusMesh.new()
	ring.outer_radius = 0.207
	ring.inner_radius = 0.171
	f.mesh(steering_wheel,ring,Vector3.ZERO,"192e40").rotation.x = PI/2
	f.box(steering_wheel,Vector3.ZERO,Vector3(0.35,0.05,0.05),"293f51")
	for side in [-1,1]:
		f.box(self,Vector3(side*0.81,1.23,1.22),Vector3(0.11,0.78,0.12),"fff3d5")
		f.box(self,Vector3(side*0.81,1.23,-0.97),Vector3(0.092,0.82,0.092),"fff3d5").rotation.x = 0.12
		f.box(self,Vector3(side*0.36,1.00,0.37),Vector3(0.59,0.82,0.18),"31495d")
		f.box(self,Vector3(side*0.36,1.43,0.37),Vector3(0.42,0.27,0.20),"31495d")
		f.box(self,Vector3(side*0.93,1.06,-0.88),Vector3(0.22,0.13,0.13),"192e40")
		f.box(self,Vector3(side*0.55,0.65,-1.828),Vector3(0.44,0.19,0.043),"fff6bf")
		f.box(self,Vector3(side*0.55,0.65,1.828),Vector3(0.48,0.16,0.04),"7d202b")
		for z in [-1.23,1.23]:
			var pivot := Node3D.new()
			pivot.position = Vector3(side*0.846,0.331,z)
			add_child(pivot)
			if z<0:
				steering.append(pivot)
			var wheel := Node3D.new()
			pivot.add_child(wheel)
			rolling.append(wheel)
			f.tube(wheel,Vector3.ZERO,0.34,0.196,"203041").rotation.z = PI/2
			f.tube(wheel,Vector3(side*0.10,0,0),0.21,0.012,"bbbcb7").rotation.z = PI/2
			f.box(wheel,Vector3(side*0.111,0,0),Vector3(0.02,0.31,0.052),"364356")
		f.box(self,Vector3(0,0.32,side*1.82),Vector3(1.58,0.14,0.09),"1f3b49")
	handle.position = Vector3(-0.917,0.828,0.01)
	handle.sync_to_physics = false
	add_child(handle)
	var pad := BoxShape3D.new()
	pad.size = Vector3(0.13,0.21,0.39)
	f.collider(handle,pad)
	f.box(handle,Vector3.ZERO,pad.size,"f8b535")
	add_collision_exception_with(handle)

func seat(robot,inside: bool):
	driving = inside
	robot.visible = not inside
	for part in [robot.base,robot.hand]:
		part.collision_layer = 0 if inside else 1
		part.collision_mask = 0 if inside else 1
	robot.closure = 0.5 if inside else 0.0
	robot.head.rotation = Vector3(-0.12 if inside else -0.38,0,0)
	exit_time = 0
	speed = 0.0
	wheel_angle = 0.0
	if inside:
		attach(robot)
	else:
		robot.base.global_transform = global_transform.translated_local(Vector3(-1.57,0,0))
		robot.base.rotate_y(-PI/2)
		robot.target = Vector3(0.0,1.08,-0.45)
		robot.hand.position = robot.base.to_global(robot.target)
		robot.update_arm()

func attach(robot):
	robot.base.global_transform = global_transform.translated_local(Vector3(-0.33,-0.025,0.013))
	robot.hand.position = robot.base.to_global(Vector3(0,1.04,-0.58))

func can_exit():
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = 1.48
	query.shape = capsule
	query.transform = global_transform.translated_local(Vector3(-1.57,0.77,0))
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func step(robot,m: Dictionary,dt: float):
	if not driving:
		robot.move(m,dt)
		if robot.touched == handle and robot.closure>0.38 and robot.grasp==null:
			seat(robot,true)
		return
	# The release latch senses the actual aperture. The finger motor slows
	# to zero at an open equilibrium, even while the lever remains released.
	robot.closure = clampf(robot.closure + m.grip * dt * 3,0,1)
	exit_time = exit_time+dt if 2.*robot.closure-1. < -0.75 and absf(speed)<0.25 else 0.0
	if exit_time>=0.6 and can_exit():
		seat(robot,false)
		return
	robot.look(m,dt)
	var power: float = m.drive
	var acc := power * (7.8 if speed*power<0 else 4.8)
	speed = clampf(move_toward(speed+acc*dt,0,(0.29+0.045*speed*speed)*dt),-4.2,10.2)
	wheel_angle = move_toward(wheel_angle,m.turn*0.56,2.28*dt)
	var rate := speed*tan(wheel_angle)/2.46
	var old_pose := transform
	rotate_y(-rate*dt)
	var impact := move_and_collide(-basis.z*speed*dt)
	if impact:
		if impact.get_collider() is RigidBody3D:
			impact.get_collider().apply_central_impulse(-impact.get_normal()*absf(speed)*0.24)
		transform = old_pose
		robot.bump = maxf(robot.bump,minf(1,absf(speed)*0.42))
		speed = 0.0
		rate = 0
	distance += absf(speed)*dt
	robot.speed = speed
	robot.spin = rate
	for pivot in steering:
		pivot.rotation.y = -wheel_angle
	for wheel in rolling:
		wheel.rotation.x -= speed*dt/0.34
	steering_wheel.rotation.z = -wheel_angle*1.4
	attach(robot)

func mix(pcm: PackedByteArray):
	if driving and absf(speed)>0.02:
		for i in 2205:
			engine_phase = fmod(engine_phase+TAU*(68+absf(speed)*18)/22050,TAU)
			var engine := int(minf(absf(speed),5.0)*260*(sin(engine_phase)+0.37*sin(engine_phase*2)))
			pcm.encode_s16(i*2,clampi(engine+pcm.decode_s16(i*2),-32768,32767))
