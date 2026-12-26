extends RefCounted
## A demonstration on the pavement. This is the adult's script, not a policy
## for the observer. Movement, handle contact and car travel can all be blocked.
const START := Vector3(.38,0,6.05)
const CORNER := Vector3(1.64,0,6.11)
const PARKING := Vector3(3.2,0,8.51)
const DOOR := Vector3(-1.46,0,.14)
const DRIVER := Vector3(-.33,0,.08)
const TRIP_LENGTH := 5.
const BOARD_TIME := 2.45

var guide
var car
var state := "hello"
var elapsed := 0.
var distance := 0.
var latched := false
var seated := 0.
var slide := 0.
var roadside := Vector3.ZERO

func _init(person, vehicle):
	guide = person
	car = vehicle
	car.sliding_door(guide.furniture)

func start():
	car.transform = Transform3D(Basis(Vector3.UP,-PI/2),PARKING)
	car.slide(0.)
	guide.action = "wave"

func enter(next: String):
	state = next
	elapsed = 0.

func contact(hit: KinematicCollision3D):
	# A blocked hand, a reach in empty space or a child already inside
	# cannot unlock the driver's door.
	if state=="reach" and not latched and not car.driving and hit.get_collider()==car.handle:
		latched = true
		guide.tap.emit(hit.get_position(),"metal",.034)

func clear_of_people(center: Vector3, size: Vector3) -> bool:
	var box := BoxShape3D.new()
	box.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = car.global_transform.translated_local(center)
	q.exclude = [car.get_rid(),car.handle.get_rid(),guide.adult.get_rid(),
		guide.arms[0].palm.get_rid(),guide.arms[1].palm.get_rid()]
	return car.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func door_free() -> bool:
	# Entire swept door panel and standing room, including the rear slider.
	return clear_of_people(Vector3(-1.28,.93,.42), Vector3(.99,1.84,2.74))

func occupant(inside: bool):
	car.demonstrating = inside
	# Inside the shell the driver follows the seat. Exterior collisions
	# belong to the car until the standing pose is fully restored.
	for part in [guide.adult,guide.arms[0].palm,guide.arms[1].palm]:
		part.collision_layer = int(not inside)
		part.collision_mask = int(not inside)

func ride(progress: float):
	# Retract the door, lower and turn into the seat, then close it.
	# In reverse this gives the exit, with the same entrance clearance.
	slide = smoothstep(.0,.25,progress)*(1.-smoothstep(.76,1.,progress))
	car.slide(slide)
	var shift := smoothstep(.32,.77,progress)
	seated = smoothstep(.19,.58,progress)
	var turn := smoothstep(.23,.72,progress)
	guide.adult.position = car.to_global(DOOR.lerp(DRIVER,shift))
	guide.adult.rotation.y = car.rotation.y + lerpf(PI*.5,PI,turn)
	guide.gait = 0.

func drive(dt: float):
	# Limited speed and a shallow steering movement within one lane.
	# Apply only pedals and steering. Never prescribe position or velocity.
	var speed: float = car.speed
	var gap := TRIP_LENGTH-distance
	var forward := 1.25 if state=="yielding" else .6+speed*speed/3.
	var clear := clear_of_people(Vector3(0,.84,-1.84-forward/2),Vector3(1.86,1.45,forward))
	if state=="drive":
		if gap<=1.2:
			enter("brake")
		elif not clear:
			enter("yielding")
	if state=="yielding" and speed==0.:
		guide.action = "waiting"
		if clear:
			enter("drive")
		return
	guide.action = "drive" if state=="drive" else "brake"
	var throttle := clampf(.076+.48*(1.32-speed),0.,.45)
	var steer := .31*sin(TAU*distance/TRIP_LENGTH)
	if state!="drive":
		var decel := speed*speed/(2.*maxf(.04,gap)) if clear and state=="brake" else 2.8
		throttle = -clampf((decel-.29-.045*speed*speed)/7.8,0.,minf(.6,speed/(7.8*dt)))
		steer = 0.
	var feedback: Vector2 = car.integrate(throttle,steer,dt)
	distance += absf(car.speed)*dt
	ride(1.)
	if feedback.y>0. or (state=="brake" and car.speed==0.):
		enter("park")

func step_aside():
	roadside = car.to_global(Vector3(-2.55,0,-1.36))
	enter("aside")

func advance(dt: float):
	elapsed += dt
	# If the learner reached the latch first, the driver never takes over.
	if car.driving and state not in ["done","aside"]:
		if guide.adult.position.distance_to(car.to_global(DOOR))<.8:
			step_aside()
		else:
			enter("done")
	match state:
		"hello":
			guide.action = "wave"
			guide.walk_to(START,dt)
			if elapsed>=2.1:
				enter("pavement")
		"pavement":
			guide.action = "walk"
			guide.walk_to(CORNER,dt)
			if guide.adult.position.distance_to(CORNER)<.005:
				enter("call")
		"call":
			guide.action = "invite" if guide.beckon else "waiting"
			guide.walk_to(CORNER,dt)
			if elapsed>=3.3:
				enter("approach")
		"approach":
			guide.action = "walk"
			var destination: Vector3 = car.to_global(DOOR)
			guide.walk_to(destination,dt)
			if guide.adult.position.distance_to(destination)<.005:
				enter("reach")
		"reach":
			guide.action = "handle"
			guide.walk_to(car.to_global(DOOR),dt,car.global_transform.basis.x)
			if latched and elapsed>=1.65 and door_free():
				occupant(true)
				enter("board")
		"board","leave":
			guide.action = "board" if state=="board" else "exit"
			if not door_free():
				elapsed -= dt
				return
			var progress := minf(elapsed/BOARD_TIME,1.)
			ride(progress if state=="board" else 1.-progress)
			if progress>=1.:
				if state=="board":
					enter("drive")
				else:
					occupant(false)
					step_aside()
		"drive","brake","yielding":
			drive(dt)
		"park":
			guide.action = "parked"
			ride(1.)
			if elapsed>=1.75 and door_free() and car.can_exit():
				enter("leave")
		"aside":
			guide.action = "walk"
			guide.walk_to(roadside,dt)
			if guide.adult.position.distance_to(roadside)<.005:
				enter("done")
		"done":
			var available: bool = not car.driving and guide.adult.position.distance_to(car.handle.global_position)<3.2
			guide.action = "offer" if available and guide.beckon and fmod(elapsed,18.)<3.8 else "waiting"
			guide.walk_to(guide.adult.position,dt)

func snapshot() -> Dictionary:
	return {"state":state,"elapsed":elapsed,"distance":distance,"latched":latched,
		"seated":seated,"slide":slide,"occupied":car.demonstrating,
		"rotation":atan2(car.rolling[0].basis.y.z,car.rolling[0].basis.y.y),"side":guide._array(roadside)}

func restore(data: Dictionary):
	state = data.state
	elapsed = data.elapsed
	distance = data.distance
	latched = data.latched
	seated = data.seated
	slide = data.slide
	roadside = guide._v(data.side)
	occupant(data.occupied and not car.driving)
	car.slide(slide)
	for wheel in car.rolling:
		wheel.basis = Basis(Vector3.RIGHT,data.rotation)
