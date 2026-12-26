extends Node3D
## A physical push button, lamp, local receiver and silent screen.
## No control bits or source labels are sent to the observer inside the room.
const IMPULSE_SAMPLES := 900
var button: StaticBody3D
var lamp := OmniLight3D.new()
var display := StandardMaterial3D.new()
var indicator: MeshInstance3D
var movies: Array[ImageTexture] = []
var program := PackedByteArray()
var cursor := 0
var on := false
var pressed := false
var ticks := 0
var noise := RandomNumberGenerator.new()
var previous_contact := false
var previous_bump := false
var ringing := []
var replay_button := StaticBody3D.new()
var replay_lamp: MeshInstance3D
var replay_down := false
var recent: Array[ImageTexture] = []
var playing: Array[ImageTexture] = []
var playhead := 0

func remember(image: Image):
	# Only the left retina. No observer camera, location, action or text annotation.
	if recent.size() >= 80:
		recent.pop_front()
	recent.append(ImageTexture.create_from_image(image))

func build(f):
	f.solid(Vector3(-0.776,0.899,0.134),Vector3(0.32,0.274,0.21),"a14f36")
	f.box(self,Vector3(-0.771,0.911,0.245),Vector3(0.30,0.20,0.015),"ffcd79")
	for i in 6:
		f.box(self,Vector3(-0.88+i*0.02,0.92,0.256),Vector3(0.011,0.118,0.01),"663937")
	button = StaticBody3D.new()
	button.position = Vector3(-0.695,0.9,0.283)
	add_child(button)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.098,0.098,0.08)
	f.collider(button,shape)
	f.tube(button,Vector3.ZERO,0.054,0.08,"205c69").rotation.x = PI/2
	indicator = f.orb(self,Vector3(-0.695,0.985,0.255),0.015,"543e38")
	lamp.position = Vector3(-0.72,1.45,0.10)
	lamp.light_color = Color("ffc161")
	lamp.light_energy = 1.65
	lamp.omni_range = 2.4
	add_child(lamp)
	f.solid(Vector3(0.12,0.36,-2.21),Vector3(1.65,0.72,0.47),"ad674a")
	f.solid(Vector3(0.12,0.744,-2.21),Vector3(1.73,0.048,0.51),"e1a064")
	f.solid(Vector3(0.12,0.87,-2.21),Vector3(0.19,0.21,0.12),"293e4f")
	f.solid(Vector3(0.12,1.38,-2.21),Vector3(1.50,0.88,0.09),"203141")
	var quad := QuadMesh.new()
	quad.size = Vector2(1.42,0.799)
	var panel = f.mesh(self,quad,Vector3(0.12,1.38,-2.158),"233442")
	display.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	display.albedo_color = Color("233442")
	panel.material_override = display
	replay_button.position = Vector3(0.27,0.867,-2.044)
	add_child(replay_button)
	var pad := BoxShape3D.new()
	pad.size = Vector3(0.156,0.128,0.1)
	f.collider(replay_button,pad)
	f.box(replay_button,Vector3.ZERO,pad.size,"cf5839")
	replay_lamp = f.orb(self,Vector3(0.27,0.869,-1.99),0.029,"ffcc71")
	var folder := "res://.local/film" if FileAccess.file_exists("res://.local/film/000.jpg") else "res://media"
	for i in 300:
		var file := folder+"/%03d.jpg" % i
		if not FileAccess.file_exists(file):
			break
		var image := Image.load_from_file(file)
		if image==null or image.is_empty():
			break
		if image.get_width()>384:
			image.resize(384,216)
		movies.append(ImageTexture.create_from_image(image))
	var path := "res://.local/radio.wav" if FileAccess.file_exists("res://.local/radio.wav") else "res://media/radio.wav"
	var audio := AudioStreamWAV.load_from_file(path)
	if audio and audio.format == AudioStreamWAV.FORMAT_16_BITS and not audio.stereo and audio.mix_rate == 22050:
		program = audio.data
	noise.seed = 842
	power(false)

func power(active: bool):
	on = active
	lamp.visible = on
	indicator.material_override = get_parent().material("9aff88" if on else "543e38")
	cursor = 0

func advance(robot):
	var touch: bool = robot.tick_contact > 0.0
	var bump: bool = robot.tick_bump > 0.0
	if (touch and not previous_contact) or (bump and not previous_bump):
		ringing.append(0)
	previous_contact = touch
	previous_bump = bump
	# Debounce by release. Sliding along the side of the cabinet does not operate the switch.
	var gap: Vector3 = robot.hand.position - button.position
	var down: bool = gap.z > 0 and gap.z < 0.148 and absf(gap.x) < 0.09 and absf(gap.y) < 0.09 and (pressed or robot.touched == button)
	if down and not pressed:
		power(not on)
	pressed = down
	if robot.touched == replay_button and not replay_down and not recent.is_empty():
		playing = recent.duplicate()
		playhead = 0
		replay_lamp.material_override = get_parent().material("8ef2ca")
		replay_down = true
	if robot.hand.position.distance_to(replay_button.position)>0.24:
		replay_down = false
	if ticks % 6 == 0:
		if playhead<playing.size():
			display.albedo_texture = playing[playhead]
			playhead += 1
		elif not movies.is_empty():
			if not playing.is_empty():
				playing.clear()
				playhead = 0
				replay_lamp.material_override = get_parent().material("ffcc71")
			display.albedo_texture = movies[int(ticks / 6.0) % movies.size()]
		display.albedo_color = Color.WHITE
	ticks += 1

func impact_state() -> Dictionary:
	# Only the unfinished pulses survive the block. JSON numbers lose RNG bits.
	return {"ages":ringing.duplicate(),"noise":str(noise.state),"touch":previous_contact,"bump":previous_bump}

func restore_impact(saved: Dictionary, legacy_contact: bool):
	previous_contact = saved.get("touch",legacy_contact)
	previous_bump = saved.get("bump",legacy_contact)
	ringing = saved.get("ages",[]).duplicate()
	if saved.has("noise"):
		noise.state = int(saved.noise)

func mix(pcm: PackedByteArray,listener: Vector3):
	var audible := on and not program.is_empty()
	if not audible and ringing.is_empty():
		return
	var gain := 1.0 / (1.0 + listener.distance_squared_to(button.position))
	for i in range(0,pcm.size(),2):
		var value := float(pcm.decode_s16(i))
		if audible:
			value += gain * program.decode_s16(cursor)
			cursor = (cursor + 2) % program.size()
		for j in range(ringing.size()-1,-1,-1):
			var age := int(ringing[j])
			value += noise.randf_range(-7000.0,7000.0) * exp(-float(age)/170.0)
			if age + 1 >= IMPULSE_SAMPLES:
				ringing.remove_at(j)
			else:
				ringing[j] = age + 1
		pcm.encode_s16(i,clampi(roundi(value), -32768, 32767))

