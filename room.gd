extends Node3D
## Persistent 60 Hz servos. Lockstep pauses at a 10 Hz exposure, live physics never waits for a packet.
const Furniture = preload("res://furnish.gd")
const Robot = preload("res://body.gd")
const STEPS := 6
const KEYS := [[KEY_S,KEY_W],[KEY_A,KEY_D],[KEY_LEFT,KEY_RIGHT],[KEY_DOWN,KEY_UP],
	[KEY_J,KEY_L],[KEY_K,KEY_I],[KEY_U,KEY_O],[KEY_F,KEY_G]]
var world := Furniture.new()
var robot := Robot.new()
var station := preload("res://station.gd").new()
var life := preload("res://life.gd").new()
var manual_view := 0
var manual
var cameras: Array[SubViewport] = []
var peer := StreamPeerTCP.new()
var connected := false
var controlled := false
var visitor := false
var ticket := ""
var incoming := ""
var capturing := false
var motors := {}
var stroke: Array = []
var continuous := false
# Stream commands are acknowledged by the first exposure that includes
# their ticks. These counters belong to this connection, never to a resume.
var streaming := false
var command_id := -1
var awaiting_frame := false
var pulse := 0
var executed: Array = []
var accumulated := {}
var audio := PackedByteArray()
var record_history := false
var record_loads := false
var history := PackedFloat32Array()
var transmission: Array = []
var sequence := 0
var last_command := 0
var main_cam := Camera3D.new()
var overview := Vector3(2.68,2.43,2.48)
var aim := Vector3(0,0.88,0)

func camera_at(p: Vector3, point: Vector3):
	main_cam.position = p
	main_cam.look_at(point)

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world.build()
	world.add_child(robot)
	robot.build(world,0)
	world.add_child(station)
	station.build(world)
	world.add_child(life)
	life.build(world,robot,station)
	add_child(main_cam)
	main_cam.fov = 53.0
	main_cam.current = true
	camera_at(overview,aim)
	var args := OS.get_cmdline_user_args()
	visitor = args.size()==3 and args[2]=="visitor"
	if args.size() == 2 or visitor:
		controlled = true
		if visitor:
			robot.visible = false
			life.computer.open(main_cam)
		Engine.max_physics_steps_per_frame = 1
		get_tree().paused = true
		ticket = args[1]
		last_command = Time.get_ticks_msec()
		for i in 4:
			var eye := i < 2
			var vp := SubViewport.new()
			vp.size = Vector2i(384,216) if eye else Vector2i(800,450)
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			vp.msaa_3d = Viewport.MSAA_2X
			var lens := Camera3D.new()
			lens.near = 0.03
			vp.add_child(lens)
			add_child(vp)
			lens.current = true
			if eye:
				lens.keep_aspect = Camera3D.KEEP_WIDTH
				lens.fov = 90.0
			elif i == 2:
				lens.fov = main_cam.fov
				lens.transform = main_cam.transform
			else:
				lens.fov = 50.0
				lens.position = Vector3(0,3.42,0.30)
				lens.look_at(Vector3(0,0.77,0.22))
			cameras.append(vp)
		if peer.connect_to_host("127.0.0.1", int(args[0])) != OK:
			get_tree().quit(1)
	else:
		configure(2)
		life.start(args[0] if args.size() else "home")
		if DisplayServer.get_name() != "headless":
			manual = preload("res://manual.gd").new()
			add_child(manual)
			manual.start(self)
		DisplayServer.window_set_title("Baddle World    •    WASD   /   ← ↑ ↓ →   /   IJKL UO   /   G F   /   1 2 3")

func configure(count: int):
	robot.configure(world,count)
	for port in robot.ports:
		motors[port] = 0.

func _process(_dt):
	if not controlled:
		if Input.is_key_pressed(KEY_1):
			manual_view = 0
		if Input.is_key_pressed(KEY_2):
			manual_view = 1
		if Input.is_key_pressed(KEY_3):
			manual_view = 2
		life.update_cameras()
		if manual_view == 2:
			main_cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			main_cam.cull_mask = 3
			main_cam.fov = 58.72
			main_cam.transform = robot.head.global_transform.translated_local(Vector3(0,0,-0.22))
		elif manual_view < 2:
			life.camera(main_cam,manual_view==1)
		if manual:
			manual.update(main_cam)
		return
	if capturing and (streaming or awaiting_frame):
		# Capture at the render boundary, after the final physics step.
		# Pausing inside that step would cancel its rigid-body integration.
		awaiting_frame = false
		if not continuous:
			get_tree().paused = true
		capture()
	poll_controller()
	if continuous:
		# Limit catch-up to the remaining ticks when an exposure is due.
		Engine.max_physics_steps_per_frame = STEPS - pulse if (streaming or awaiting_frame) else 8

static func audio_channels(packet: Dictionary) -> int:
	# JSON numbers are floats. Array.has() would reject 2.0 against an int.
	var channels = packet.get("audio_channels", 1)
	if typeof(channels) not in [TYPE_FLOAT, TYPE_INT] or (channels != 1 and channels != 2):
		return 0
	return int(channels)

func poll_controller():
	peer.poll()
	if peer.get_status() == StreamPeerTCP.STATUS_CONNECTING:
		return
	# A stream can be read indefinitely while the last intention is held.
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or (not streaming and Time.get_ticks_msec()-last_command > 90000):
		get_tree().quit()
		return
	if not connected:
		peer.set_no_delay(true)
		peer.put_data((ticket + "\n").to_utf8_buffer())
		connected = true
	# At most one command boundary per exposure. In stream mode this
	# guard gates commands only; exposures also happen without them.
	if awaiting_frame or capturing:
		return
	var n := peer.get_available_bytes()
	if n <= 0:
		return
	incoming += peer.get_utf8_string(n)
	if incoming.length() > 262144:
		get_tree().quit(2)
		return
	if not incoming.ends_with("\n"):
		return
	var packet = JSON.parse_string(incoming)
	incoming = ""
	if not packet is Dictionary:
		get_tree().quit(2)
		return
	if packet.has("stream"):
		if (sequence != 0 or typeof(packet.stream) not in [TYPE_INT,TYPE_FLOAT] or packet.stream != 1
				or not packet.get("continuous") is bool or not packet.continuous
				or not packet.get("history") is bool or not packet.history):
			get_tree().quit(2)
			return
		streaming = true
	if streaming:
		var next_id = packet.get("command_id")
		if (not packet.has("intent") or typeof(next_id) not in [TYPE_INT,TYPE_FLOAT]
				or next_id != command_id + 1):
			get_tree().quit(2)
			return
	if sequence == 0:
		var channels := audio_channels(packet)
		if not channels:
			get_tree().quit(2)
			return
		if channels == 2:
			life.air = preload("res://air.gd").new()
		var count = packet.get("arms",1)
		if (count!=1 and count!=2) or count < packet.get("resume",{}).get("arms",1):
			get_tree().quit(2)
			return
		# Both retinas have the same calibrated horizontal field. Legacy clients use 90 degrees.
		var field = packet.get("fov_deg", packet.get("resume", {}).get("fov_deg", 90.0))
		if typeof(field) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(field) or field < 1 or field > 179:
			get_tree().quit(2)
			return
		for i in 2:
			cameras[i].get_camera_3d().fov = field
		configure(int(count))
		life.campus.network = packet.get("network",false)
		continuous = packet.get("continuous",false)
		if packet.has("resume"):
			if not life.restore(packet.resume):
				get_tree().quit(3)
				return
		else:
			life.start(packet.get("spawn","home"))
		if packet.has("intent"):
			record_history = packet.get("history",false)
			if not start_servo(packet):
				get_tree().quit(2)
				return
			begin_interval()
	if packet.has("answer"):
		life.campus.web_result(packet.answer)
	if packet.has("display"):
		life.computer.receive(packet.display)
	if packet.has("intent") and not robot.intent.is_empty():
		# Wall-clock pacing only. Physics, PCM, clocks and joint rates keep
		# the same 1/60 simulated second even on a slower host.
		if continuous and packet.has("wall_hz"):
			var hz = packet.wall_hz
			if not (hz is float or hz is int) or hz < 1 or hz > 60 or int(hz) != hz:
				get_tree().quit(2)
				return
			Engine.physics_ticks_per_second = int(hz)
			Engine.time_scale = hz / 60.
		var goal = packet.intent
		if goal != null:
			if not valid_row(goal):
				get_tree().quit(2)
				return
			robot.intent = goal
		if streaming:
			command_id = int(packet.command_id)
		if record_history and (streaming or goal != null):
			accumulated.previous_ticks = accumulated.ticks
		# Optional test rig downstream of the motor copy. No rig state in observations.
		if record_history and packet.has("transmission"):
			var gain = packet.transmission
			if not valid_row(gain) or gain.min() < 0:
				get_tree().quit(2)
				return
			transmission = gain
		stroke = []
	else:
		var cmd = packet.get("motors")
		if continuous or not cmd is Array or cmd.is_empty():
			get_tree().quit(2)
			return
		stroke = cmd if cmd[0] is Array else [cmd]
		if stroke.size() not in [1,STEPS]:
			get_tree().quit(2)
			return
	for row in stroke:
		if not valid_row(row):
			get_tree().quit(2)
			return
	last_command = Time.get_ticks_msec()
	awaiting_frame = true
	if not continuous:
		robot.begin()
	get_tree().paused = false

func start_servo(packet: Dictionary) -> bool:
	var saved: Dictionary = packet.get("resume",{})
	var servo: Dictionary = saved.get("servo",{})
	var previous = servo.get("velocity",false)
	var requested = packet.get("velocity",previous)
	var old_effort = servo.get("effort",false)
	var effort = packet.get("effort",old_effort)
	var active = packet.get("muscles",false)
	if not active is bool or (active and (not effort or not packet.has("loads"))):
		return false
	if not previous is bool or not requested is bool:
		return false
	if not old_effort is bool or not effort is bool or (old_effort and previous) or (effort and requested):
		return false
	var neutral := robot.ports.map(func(_port): return 0.) if requested or effort else robot.equilibrium().map(func(x): return clampf(x,-1.,1.))
	var initial = servo.get("intent",neutral)
	var speed = servo.get("speed",motors.values())
	if robot.arms.size()==2 and saved.get("arms",1)==1 and servo:
		# Only saved v1 servos are widened. Live commands always require a complete row.
		initial = initial + neutral.slice(Robot.PORTS.size())
		speed = speed + [0.,0.,0.,0.]
	if not valid_row(initial) or not valid_row(speed):
		return false
	# Preserve inertia and the two base speeds on a change of units.
	# Never turn a saved joint angle into a sustained velocity.
	if previous != requested or old_effort != effort:
		initial = initial.slice(0,2) + neutral.slice(2)
	if packet.has("loads"):
		var version = packet.loads
		if not record_history or robot.arms.size()!=2 or not effort:
			return false
		if typeof(version) not in [TYPE_FLOAT,TYPE_INT] or version!=1:
			return false
		record_loads = true
	robot.velocity_mode = requested
	robot.effort_mode = effort
	robot.muscles = Robot.Muscle.new(robot.ports.size()) if active else null
	if active and servo.has("muscles") and not robot.muscles.restore(servo.muscles):
		return false
	robot.intent = initial
	robot.motor_speed = speed.duplicate()
	return true

func valid_row(row) -> bool:
	if not row is Array or row.size() != robot.ports.size():
		return false
	for value in row:
		if typeof(value) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(value) or absf(value) > 1:
			return false
	return true

func begin_interval():
	var pull := []
	pull.resize(robot.ports.size())
	pull.fill(0.0)
	accumulated = {"ticks":0,"pull":pull,"spin":0.,"speed":0.}
	if record_loads:
		accumulated.loads = 1
	if robot.muscles:
		accumulated.muscles = 1
	audio = PackedByteArray()
	history = PackedFloat32Array()
	robot.begin()

func _physics_process(dt):
	if capturing:
		# Fixed-FPS runs can bypass max_physics_steps_per_frame.
		get_tree().paused = true
		return
	if not controlled:
		for i in robot.ports.size():
			var k: Array = KEYS[i if i<8 else i-4]
			var active := i<4 or ((i>=8)==Input.is_key_pressed(KEY_SHIFT))
			motors[robot.ports[i]] = float(Input.is_key_pressed(k[1]))-float(Input.is_key_pressed(k[0])) if active else 0.
		if life.ticks%6==0:
			robot.begin()
		life.advance(motors,dt)
		if manual:
			manual.listen()
	elif awaiting_frame or continuous:
		var speed: Array = robot.regulate(dt,transmission) if stroke.is_empty() else stroke[pulse % stroke.size()]
		# Copy the excitation before loading the joint. A falling arm
		# cannot teach MM that the controller ordered a downward movement.
		var row: Array = robot.intent if robot.effort_mode else speed
		for i in robot.ports.size():
			motors[robot.ports[i]] = speed[i] if transmission.is_empty() or robot.effort_mode else speed[i]*transmission[i]
		executed.append(row)
		life.advance(motors,dt)
		if stroke.is_empty():
			if record_history:
				# One tick = all regulator outputs followed by all instantaneous senses.
				history.append_array(PackedFloat32Array(row))
				history.append_array(PackedFloat32Array(robot.senses(true)))
				if record_loads:
					var loads: Array = robot.loads()
					if loads.size()!=30:
						get_tree().quit(2)
						return
					history.append_array(PackedFloat32Array(loads))
				if robot.muscles:
					history.append_array(PackedFloat32Array(robot.delivered))
					history.append(robot.muscles.power)
			accumulated.ticks += 1
			for i in row.size():
				accumulated.pull[i] += row[i]
			accumulated.spin += robot.spin/1.6
			accumulated.speed += robot.speed
		pulse = (pulse+1) % STEPS
		if pulse == 0:
			audio.append_array(life.sound())
			if streaming or awaiting_frame:
				capturing = true
			else:
				executed.clear()

func capture():
	sequence += 1
	life.update_cameras()
	life.camera(cameras[2].get_camera_3d(),false)
	life.camera(cameras[3].get_camera_3d(),true)
	if not visitor:
		life.camera(main_cam,false)
	for i in 2:
		var shift := Vector3(-0.034 if i == 0 else 0.034,0,-0.22)
		cameras[i].get_camera_3d().global_transform = robot.head.global_transform.translated_local(shift)
	for vp in cameras:
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var body: Array = robot.senses()
	var pcm := audio
	var trace := history
	var state: Dictionary = life.snapshot()
	state["fov_deg"] = cameras[0].get_camera_3d().fov
	if continuous:
		state["wall_hz"] = Engine.physics_ticks_per_second
	if stroke.is_empty():
		if record_history and not accumulated.has("previous_ticks"):
			accumulated.previous_ticks = accumulated.ticks
		state["servo"] = {"velocity":robot.velocity_mode,"effort":robot.effort_mode,
			"intent":robot.intent.duplicate(),"speed":robot.motor_speed.duplicate(),
			"stroke":executed.duplicate(),"integral":accumulated}
		if robot.muscles:
			state.servo.muscles = robot.muscles.snapshot()
		if streaming:
			state.servo.stream = 1
			state.servo.command_id = command_id
	executed.clear()
	begin_interval()
	await RenderingServer.frame_post_draw
	if continuous:
		get_tree().paused = false
	var chunks: Array[PackedByteArray] = []
	for i in cameras.size():
		var image := cameras[i].get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		if i==0:
			station.remember(image)
		chunks.append(image.get_data() if i < 2 else image.save_jpg_to_buffer(0.86))
	chunks.append(pcm)
	if not trace.is_empty():
		# Float32 per tick after PCM: drive, encoders, then negotiated loads.
		chunks.append(trace.to_byte_array())
	var query: String = life.campus.request
	if query.is_empty():
		query = life.computer.consume()
	var header := [sequence,body,chunks[2].size(),chunks[3].size(),chunks[4].size(),state,query]
	life.campus.request = ""
	if peer.put_data((JSON.stringify(header)+"\n").to_utf8_buffer()) != OK:
		get_tree().quit()
		return
	for bytes in chunks:
		if peer.put_data(bytes) != OK:
			get_tree().quit()
			return
	capturing = false
