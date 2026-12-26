extends Node3D
## The demonstrator is a body in the room. It can be seen, heard, blocked and
## interrupted. Its script never writes to the learner or the objects' transforms.
signal footfall(pos: Vector3, speed: float)
signal tap(pos: Vector3, sound_material: String, pressure: float)

const DESK := Vector3(-0.44, 0, -0.98)
const PATH := [DESK, Vector3(-1.292,0,-0.98), Vector3(-1.292,0,-0.035),
	Vector3(-1.55,0,0.71), Vector3(-1.68,0,1.32)]
const SKIN := "d78d60"
const HAIR := "432f32"
const COAT := "d95938"
const COLLAR := "ffbc47"
const DENIM := "253f58"
const CREAM := "fff2d7"
const HAND := 0.067
const REACH := 0.704

const Outing = preload("res://outing.gd")
var outing: Outing
var vehicle
var enabled := false
var beckon := true
# Paired greeting probe. Keep voice, gaze and timing identical.
var wave_hand := true
var level := 3
var seconds := 0.
var action := "idle"
var ball: RigidBody3D
var head: Node3D
var torso: Node3D
var adult: CharacterBody3D
var robot
var props: Array
var furniture
var arms: Array[Dictionary] = []
var legs: Array[Dictionary] = []
var gaze := Vector2.ZERO
var stride := 0.
var gait := 0.
var stage := 0
var touch_at := Vector3.ZERO
var pushing := false
var last_cycle := -1

func build(f, body, bodies: Array, car = null):
	vehicle = car
	furniture = f
	robot = body
	props = bodies

func _oval(parent, at: Vector3, radii: Vector3, color: String) -> MeshInstance3D:
	var mesh: MeshInstance3D = furniture.orb(parent,at,1.,color)
	mesh.scale = radii
	return mesh

func _bar(mesh: Node3D, a: Vector3, b: Vector3):
	var d := b-a
	mesh.position = (a+b)*0.5
	mesh.basis = Basis(Quaternion(Vector3.UP,d.normalized())).scaled_local(Vector3(1,d.length(),1))

func _make(saved: Dictionary = {}):
	var f = furniture
	head = Node3D.new()
	torso = Node3D.new()
	adult = CharacterBody3D.new()
	# Jolt sweeps moving kinematic bodies from their insertion pose. Binding
	# them first at the origin would catapult toys on the very first frame.
	adult.position = DESK if saved.is_empty() else _v(saved.pose)
	add_child(adult)
	adult.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var hull := CapsuleShape3D.new()
	hull.radius = .205
	hull.height = 1.73
	f.collider(adult,hull,Vector3.UP*.89)
	adult.add_child(torso)
	torso.add_child(head)
	head.position = Vector3(0,.755,.033)
	# Rolled collar, cotton jacket, pockets and a brass zip.
	_oval(torso,Vector3.ZERO,Vector3(.203,.143,.139),DENIM)
	f.tube(torso,Vector3(0,.25,0),.178,.47,COAT,1.18).scale.z = .76
	_oval(torso,Vector3(0,.46,0),Vector3(.253,.114,.159),COAT)
	f.tube(torso,Vector3(0,.04,0),.188,.064,"b5412e").scale.z = .8
	f.box(torso,Vector3(0,.283,.148),Vector3(.012,.421,.018),COLLAR).rotation.x = .066
	f.box(torso,Vector3(0,.443,.165),Vector3(.026,.045,.02),CREAM)
	f.tube(torso,Vector3(0,.565,.012),.073,.15,SKIN)
	_oval(torso,Vector3(0,.529,0),Vector3(.168,.053,.153),COLLAR)
	# Face points along +Z. A swept fringe, brows, ears, nose and smile remain
	# readable in a stereo frame even when the teacher is several metres away.
	_oval(head,Vector3.ZERO,Vector3(.183,.201,.177),SKIN)
	_oval(head,Vector3(0,.057,-.032),Vector3(.193,.19,.177),HAIR)
	_oval(head,Vector3(-.068,.141,.109),Vector3(.142,.068,.086),HAIR).rotation.z = .31
	_oval(head,Vector3(.119,.128,.09),Vector3(.089,.054,.071),HAIR).rotation.z = -.56
	_oval(head,Vector3(0,-.044,.173),Vector3(.028,.027,.03),"bf694a")
	for j in 5:
		var x := (j-2)*.015
		_oval(head,Vector3(x,-.108+11*x*x,.146),Vector3(.012,.008,.009),HAIR)
	for s in [-1.,1.]:
		_oval(head,Vector3(.18*s,-.019,.0),Vector3(.037,.05,.029),SKIN)
		_oval(head,Vector3(.064*s,-.008,.161),Vector3(.037,.041,.018),CREAM)
		_oval(head,Vector3(.061*s,-.008,.176),Vector3(.021,.028,.01),"24202a")
		_oval(head,Vector3(.061*s-.006,.003,.186),Vector3.ONE*.006,CREAM)
		_oval(head,Vector3(.066*s,.055,.159),Vector3(.044,.012,.012),HAIR).rotation.z = -.12*s
		f.box(torso,Vector3(s*.119,.18,.116),Vector3(.013,.137,.015),"992f23").rotation.z = .49*s
		var shoe := Node3D.new()
		adult.add_child(shoe)
		_oval(shoe,Vector3(0,0,.038),Vector3(.089,.077,.158),"1b3643")
		_oval(shoe,Vector3(0,-.041,.04),Vector3(.092,.034,.16),CREAM)
		f.box(shoe,Vector3(0,.063,.058),Vector3(.102,.018,.024),COLLAR)
		legs.append({"s":s,"shoe":shoe,"thigh":f.tube(adult,Vector3.ZERO,.086,1.,DENIM,1.21),
			"shin":f.tube(adult,Vector3.ZERO,.063,1.,DENIM,1.34),"knee":f.orb(adult,Vector3.ZERO,.086,DENIM)})
		var palm := CharacterBody3D.new()
		palm.position = DESK+Vector3(s*.31,.795,.126) if saved.is_empty() else _v(saved.hands[arms.size()])
		add_child(palm)
		palm.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		palm.add_collision_exception_with(adult)
		adult.add_collision_exception_with(palm)
		var shape := SphereShape3D.new()
		shape.radius = HAND
		f.collider(palm,shape)
		_oval(palm,Vector3.ZERO,Vector3(.055,.039,.073),SKIN)
		_oval(palm,Vector3(-s*.048,.011,.028),Vector3(.023,.024,.047),SKIN).rotation.y = -.63*s
		var finger := _oval(palm,Vector3(-s*.021,.001,.048),Vector3(.02,.021,.036),SKIN)
		arms.append({"s":s,"palm":palm,"finger":finger,"sleeve":f.tube(self,Vector3.ZERO,.073,1.,COAT,1.22),
			"elbow":f.orb(self,Vector3.ZERO,.074,COAT),"wrist":f.tube(self,Vector3.ZERO,.053,1.,SKIN,1.18),
			"cuff":f.tube(self,Vector3.ZERO,.071,1.,COLLAR),"fore":f.tube(self,Vector3.ZERO,.067,1.,COAT,1.08)})

func start_outing(with_invitation: bool):
	beckon = with_invitation
	if not adult:
		var start_position := Outing.START
		var hands := []
		var yaw := Basis(Vector3.UP,-PI/2)
		for side in [-1.,1.]:
			hands.append(_array(start_position+yaw*Vector3(side*.31,.795,.126)))
		_make({"pose":_array(start_position),"hands":hands})
	start(true,1)
	outing = Outing.new(self,vehicle)
	outing.start()
	adult.transform = Transform3D(Basis(Vector3.UP,-PI/2),Outing.START)
	ball = null
	_pose(0.,true)

func start(active: bool, tier: int = 3):
	if outing:
		vehicle.end_demonstration()
		outing = null
	enabled = active
	level = clampi(tier,1,3)
	visible = active
	if enabled and not adult:
		_make()
	if adult:
		for part in [adult,arms[0].palm,arms[1].palm]:
			part.collision_layer = int(enabled)
			part.collision_mask = int(enabled)
	if not enabled:
		return
	seconds = 0.
	stage = 0
	action = "idle"
	stride = 0.
	gait = 0.
	gaze = Vector2.ZERO
	last_cycle = -1
	pushing = false
	touch_at = Vector3.ZERO
	adult.transform = Transform3D(Basis.IDENTITY,DESK)
	_select_ball()
	_pose(0.,true)

func _select_ball():
	ball = null
	var best := INF
	for body in props:
		var p: Vector3 = body.position
		if p.y < .8 or p.y > 1.1 or absf(p.x) > 1.05 or absf(p.z) > .62:
			continue
		for part in body.get_children():
			if part is CollisionShape3D and part.shape is SphereShape3D:
				var d := p.distance_to(adult.position+Vector3(0,.9,0))
				if d < best:
					ball = body
					best = d

func walk_to(destination: Vector3, dt: float, face := Vector3.ZERO):
	var before := adult.position
	var delta := destination-before
	var needed := delta.length()
	if needed > .002:
		adult.move_and_collide(delta.limit_length(dt*.72))
	var speed := before.distance_to(adult.position)/dt
	var previous := floori(stride/PI)
	stride += PI*speed*dt/.425
	gait = move_toward(gait,clampf(speed/.55,0.,1.),dt*6.)
	if floori(stride/PI)!=previous:
		var side := 1. if previous%2 else -1.
		footfall.emit(adult.to_global(Vector3(side*.101,0,.17)),speed)
	var direction: Vector3 = robot.base.position-adult.position
	if face!=Vector3.ZERO:
		direction = face
	elif needed > .08 and speed>.02:
		direction = delta
	elif adult.position.distance_to(DESK)<.06 and action in ["point","push"]:
		direction = Vector3.BACK
	var angle := atan2(direction.x,direction.z)
	adult.rotation.y = rotate_toward(adult.rotation.y,angle,dt*2.9)

func advance(dt: float):
	if not enabled or dt<=0.:
		return
	seconds += dt
	if outing:
		outing.advance(dt)
		_pose(dt)
		return
	var t := fmod(seconds,36.)
	var nearby := adult.position.distance_to(robot.base.position) < 4.8
	if t < 4.8 and action != "push" and not pushing:
		_select_ball()
	if t >= 4.8 and last_cycle != floori(seconds/36.):
		last_cycle = floori(seconds/36.)
		pushing = false
		if level>=2 and nearby and ball and not robot.holding(ball) and adult.position.distance_to(DESK)<.04:
			touch_at = ball.position
			var d := touch_at-adult.position
			pushing = d.x>.14 and d.x<.61 and d.z>.44 and d.z<.74 and absf(d.y-.86)<.06
	if t<4.8 or t>7.06 or not nearby:
		pushing = false
	var goal := 0
	if level==3 and nearby:
		if t>=9.4 and t<27.:
			goal = 2 if t<18.5 else 4
	var target := stage
	if goal!=stage:
		target += signi(goal-stage)
		if adult.position.distance_to(PATH[target]) < .006:
			stage = target
	action = "idle"
	if nearby:
		if goal!=stage or adult.position.distance_to(PATH[stage])>.02:
			action = "walk" if adult.position.distance_to(robot.base.position)>.59 else "invite"
		elif goal>0:
			action = "invite"
		elif t>=.75 and t<2.85:
			action = "wave"
		elif pushing:
			action = "push"
		elif ball and ((t>=2.85 and t<7.6) or (level<3 and t>=19. and t<22.)):
			action = "point"
		elif level<3 and t>=15. and t<17.:
			action = "wave"
	if action=="invite" and not beckon:
		action = "waiting"
	walk_to(PATH[target],dt)
	_pose(dt)

func _pose(dt: float, initial := false, restored := false):
	var t := fmod(seconds,36.)
	var breathe := .009*sin(seconds*2.44)
	var lean := .0
	if pushing:
		lean = smoothstep(4.8,5.4,t)*(1.-smoothstep(6.38,7.06,t))
	elif action=="point":
		lean = .16
	elif action=="handle":
		lean = .24
	var seated := outing.seated if outing else 0.
	var height := .864+breathe-.022*gait*absf(sin(stride))-.04*lean
	torso.position = Vector3(.02*sin(stride)*gait,lerpf(height,.544+breathe,seated),0)
	torso.rotation.x = .54*lean+.22*sin(PI*seated)
	for leg in legs:
		var s: float = leg.s
		var foot := Vector3(.102*s,.081+.095*maxf(.0,-s*sin(stride))*gait,.208*s*cos(stride)*gait)
		foot = foot.lerp(Vector3(s*.117,.427,.54),seated)
		var hip := torso.position+Vector3(.1*s,0,0)
		# Project the knee direction perpendicular to the hip-to-ankle axis.
		# A horizontal seated leg needs the same link lengths as a standing leg.
		var bend := Vector3.BACK.slide((foot-hip).normalized()).normalized()
		var knee := (hip+foot)*.5+bend*sqrt(maxf(.0,.406*.406-hip.distance_squared_to(foot)*.25))
		leg.shoe.position = foot
		leg.knee.position = knee
		_bar(leg.thigh,knee,hip)
		_bar(leg.shin,foot,knee)
	var look_at_point: Vector3 = robot.head.global_position
	if ball and action in ["point","push"]:
		look_at_point = ball.global_position
	elif outing:
		if action in ["handle","offer"]:
			look_at_point = vehicle.handle.global_position
		elif seated>0.:
			look_at_point = vehicle.to_global(Vector3(-.33,1.25,-7.))
		elif action=="walk" and gait>.1:
			look_at_point = adult.to_global(Vector3(0,1.2,3.))
	var look := torso.to_local(look_at_point)-head.position
	if not restored:
		gaze.x = rotate_toward(gaze.x,clampf(atan2(-look.y,Vector2(look.x,look.z).length()),-.61,.65),dt*3.7)
		gaze.y = rotate_toward(gaze.y,clampf(atan2(look.x,look.z),-1.05,1.05),dt*3.7)
	head.rotation = Vector3(gaze.x,gaze.y,.033*sin(seconds*1.62))
	for a in arms:
		var s: float = a.s
		var shoulder := torso.to_global(Vector3(.218*s,.455,0))
		var local := Vector3(s*.31,.795,.126-.24*s*cos(stride)*gait)
		var pitch := 1.27
		var point := action in ["point","offer"] and s>0.
		if wave_hand and action=="wave" and s<0.:
			local = Vector3(-.492+.126*sin(seconds*8.),1.704+.052*cos(seconds*8.),.219)
			pitch = -1.39
		elif action=="invite":
			var curl := .5+.5*sin(seconds*4.1)
			local = Vector3(s*(.506-.138*curl),1.122+.187*curl,.493-.19*curl)
			pitch = -.16-.93*curl
		elif action in ["handle","offer"] and s>0.:
			local = adult.to_local(vehicle.handle.global_position)
			pitch = .55
		elif point:
			local = adult.to_local(ball.global_position+Vector3(-.035,.238,-.213))
			pitch = .80
		elif pushing and s>0.:
			var approach := smoothstep(4.8,5.44,t)
			var stroke := smoothstep(5.44,6.38,t)
			var release := smoothstep(6.38,7.,t)
			var path := touch_at+Vector3(-.237+.174*stroke,.016+.211*(1.-approach+release),-.008)
			local = adult.to_local(path)
			pitch = .52
		if seated>0.:
			var grip: Vector3 = vehicle.steering_wheel.to_global(Vector3(-s*.171,.036,.027))
			local = local.lerp(adult.to_local(grip),seated)
			pitch = lerpf(pitch,.03,seated)
		var palm: CharacterBody3D = a.palm
		var goal := shoulder+(adult.to_global(local)-shoulder).limit_length(REACH)
		if initial:
			palm.global_position = goal
		elif not restored and outing and vehicle.demonstrating:
			palm.global_position = palm.global_position.move_toward(goal,3.*dt)
		elif not restored:
			var motion := (goal-palm.global_position).limit_length(1.69*dt)
			var hit := palm.move_and_collide(motion)
			if hit and outing and s>0.:
				outing.contact(hit)
			if hit and hit.get_collider() is RigidBody3D:
				# A moving palm transfers momentum only across its actual contact
				# normal. A miss, blocked stroke or an occupied hand can fail.
				var other := hit.get_collider() as RigidBody3D
				if not robot.holding(other):
					var normal := -hit.get_normal()
					var closing := maxf(0.,normal.dot(motion/dt-other.linear_velocity))
					var reduced := 1./(1./other.mass+1./.12)
					if closing > 0.:
						other.apply_impulse(normal*closing*reduced,hit.get_position()-other.global_position)
						tap.emit(hit.get_position(),other.get_meta("sound_material","wood"),closing*reduced)
		palm.basis = adult.basis*Basis(Vector3.RIGHT,pitch)
		a.finger.scale.z = .071 if point else .036
		a.finger.position.z = .091 if point else .048
		var reach := palm.global_position-shoulder
		var bend := (adult.basis*Vector3(s*.55,-.39,-1.)).slide(reach.normalized()).normalized()
		var elbow := shoulder+reach*.5+bend*sqrt(maxf(.0,(REACH*REACH-reach.length_squared())*.25))
		a.elbow.global_position = elbow
		var fore := elbow.lerp(palm.global_position,.48)
		var wrist := elbow.lerp(palm.global_position,.69)
		_bar(a.sleeve,elbow,shoulder)
		_bar(a.fore,fore,elbow)
		_bar(a.cuff,fore,wrist)
		_bar(a.wrist,palm.global_position,wrist)

static func _array(p: Vector3) -> Array:
	return [p.x,p.y,p.z]

static func _v(a: Array) -> Vector3:
	return Vector3(a[0],a[1],a[2])

func snapshot() -> Dictionary:
	if not enabled:
		return {}
	var saved := {"level":level,"beckon":beckon,"wave_hand":wave_hand,"seconds":seconds,"stage":stage,"action":action,"pose":_array(adult.position),
		"yaw":adult.rotation.y,"gaze":[gaze.x,gaze.y],"stride":stride,"gait":gait,"pushing":pushing,
		"cycle":last_cycle,"touch_at":_array(touch_at),"ball":props.find(ball),
		"hands":[_array(arms[0].palm.position),_array(arms[1].palm.position)]}
	if outing:
		saved["outing"] = outing.snapshot()
	return saved

func restore(saved: Dictionary):
	if not saved.is_empty() and not adult:
		_make(saved)
	start(not saved.is_empty(),int(saved.get("level",3)))
	if not enabled:
		return
	beckon = saved.get("beckon",true)
	wave_hand = saved.get("wave_hand",true)
	seconds = saved.seconds
	stage = int(saved.stage)
	action = saved.action
	adult.position = _v(saved.pose)
	adult.rotation.y = saved.yaw
	gaze = Vector2(saved.gaze[0],saved.gaze[1])
	stride = saved.stride
	gait = saved.gait
	pushing = saved.pushing
	last_cycle = int(saved.cycle)
	touch_at = _v(saved.touch_at)
	var i := int(saved.ball)
	ball = props[i] if i>=0 and i<props.size() else null
	for j in arms.size():
		arms[j].palm.position = _v(saved.hands[j])
	if saved.has("outing"):
		outing = Outing.new(self,vehicle)
		outing.restore(saved.outing)
	_pose(0.,false,true)
