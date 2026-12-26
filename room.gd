extends Node3D
## One command = six physics steps = one synchronous set of observations.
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
var remaining := 0
var capturing := false
var motors := {}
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
	robot.build(world)
	world.add_child(station)
	station.build(world)
	world.add_child(life)
	life.build(world,robot,station)
	add_child(main_cam)
	main_cam.fov = 53.0
	main_cam.current = true
	camera_at(overview,aim)
	for port in Robot.PORTS:
		motors[port] = 0.0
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
		life.start(args[0] if args.size() else "home")
		if DisplayServer.get_name() != "headless":
			manual = preload("res://manual.gd").new()
			add_child(manual)
			manual.start(self)
		DisplayServer.window_set_title("Baddle World    •    WASD   /   ← ↑ ↓ →   /   IJKL UO   /   G F   /   1 2 3")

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
	peer.poll()
	if peer.get_status() == StreamPeerTCP.STATUS_CONNECTING:
		return
	if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or Time.get_ticks_msec()-last_command > 90000:
		get_tree().quit()
		return
	if not connected:
		peer.set_no_delay(true)
		peer.put_data((ticket + "\n").to_utf8_buffer())
		connected = true
	if remaining > 0 or capturing:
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
	if sequence == 0:
		life.campus.network = packet.get("network",false)
		if packet.has("resume"):
			if not life.restore(packet.resume):
				get_tree().quit(3)
				return
		else:
			life.start(packet.get("spawn","home"))
	if packet.has("answer"):
		life.campus.web_result(packet.answer)
	if packet.has("display"):
		life.computer.receive(packet.display)
	var cmd = packet.get("motors")
	if not cmd is Array or cmd.size() != Robot.PORTS.size():
		get_tree().quit(2)
		return
	for i in Robot.PORTS.size():
		motors[Robot.PORTS[i]] = clampf(cmd[i], -1, 1)
	last_command = Time.get_ticks_msec()
	robot.begin()
	remaining = STEPS
	get_tree().paused = false

func _physics_process(dt):
	if not controlled:
		for i in KEYS.size():
			motors[Robot.PORTS[i]] = float(Input.is_key_pressed(KEYS[i][1])) - float(Input.is_key_pressed(KEYS[i][0]))
		if life.ticks%6==0:
			robot.begin()
		life.advance(motors,dt)
		if manual:
			manual.listen()
	elif remaining > 0:
		life.advance(motors,dt)
		remaining -= 1
		if remaining == 0:
			capturing = true
			# Pause after the last physics integration, before another step can run.
			call_deferred("capture")

func capture():
	get_tree().paused = true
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
	await RenderingServer.frame_post_draw
	var chunks: Array[PackedByteArray] = []
	for i in cameras.size():
		var image := cameras[i].get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		if i==0:
			station.remember(image)
		chunks.append(image.get_data() if i < 2 else image.save_jpg_to_buffer(0.86))
	chunks.append(life.sound())
	var query: String = life.campus.request
	if query.is_empty():
		query = life.computer.consume()
	var header := [sequence,robot.senses(),chunks[2].size(),chunks[3].size(),chunks[4].size(),life.snapshot(),query]
	life.campus.request = ""
	if peer.put_data((JSON.stringify(header)+"\n").to_utf8_buffer()) != OK:
		get_tree().quit()
		return
	for bytes in chunks:
		if peer.put_data(bytes) != OK:
			get_tree().quit()
			return
	capturing = false
