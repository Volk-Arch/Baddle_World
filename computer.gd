extends Node3D
## The library computer knows key contacts. It cannot see the learner or run page scripts.
const RU := "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ"
const EN := "ABCDEFGHIJKLMNOPQRSTUVWXYZ-._/:?="
const MARKS := "0123456789.-/_:?=+ "
const COMMANDS := ["ЯЗ","КН","WEB","▶","URL","↩","↑","↓","↗","OK","♪"]
const DESK := Vector3(-20.25,0.558,-0.72)
const DISPLAY := Vector3(-20.25,1.54,-1.211)
const W := 0.129
const H := 0.114
var plate := StaticBody3D.new()
var tablet := StaticBody3D.new()
var pads: Array[Label3D] = []
var glass := StandardMaterial3D.new()
var screen := MeshInstance3D.new()
var hints: Label3D
var keys: Array[Label3D] = []
var input := PackedStringArray()
var english := false
var last_key := [-1,-1]
var pcm := PackedByteArray()
var visitor_cam: Camera3D
var stream: AudioStreamGeneratorPlayback
var speaker := AudioStreamPlayer.new()
var highlight := -1
var release := 0

func legend(k: int):
	if k<11:
		return COMMANDS[k]
	if k<62:
		return ((EN if english else RU)+MARKS)[k-11]
	return ["⎵","⌫","С","WIKI"][k-62]

func build(f,t):
	add_child(speaker)
	t.solid(-20.25,0.47,-1.06,1.84,0.92,0.426,"255060")
	tablet.position = DISPLAY - Vector3(0,0,0.069)
	add_child(tablet)
	var display_shape := BoxShape3D.new()
	display_shape.size = Vector3(2.13,1.24,0.12)
	f.collider(tablet,display_shape)
	f.box(tablet,Vector3.ZERO,display_shape.size,"142a3c")
	t.b(-20.25,0.95,-1.212,1.997,0.011,0.013,"f3b158")
	t.b(-20.25,2.26,-1.28,2.13,0.20,0.12,"205366")
	t.label_at(DISPLAY+Vector3(0,0.712,0),"B    /    M E D I A      0 3",0.105,0,"fff3d1")
	hints = t.label_at(DISPLAY+Vector3(0,0,0.01),"B    /    M E D I A",0.142,0,"a6ffdb")
	t.label_at(DESK+Vector3(0,-0.409,0.016),"Книги      Поиск      Видео      Адрес       Назад       Листать       Ссылки       Читать",0.042)
	t.label_at(DESK+Vector3(1.112,0.18,0.044),"ЭФИР",0.05)
	var feed_button := BoxShape3D.new()
	feed_button.size = Vector3(0.211,0.331,0.082)
	f.collider(plate,feed_button,Vector3(1.112,0.18,0))
	f.box(plate,Vector3(1.112,0.18,0),feed_button.size,"316a72")
	var quad := QuadMesh.new()
	quad.size = Vector2(2,1.125)
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	glass.albedo_color = Color("0e2834")
	quad.material = glass
	screen.mesh = quad
	screen.position = DISPLAY
	add_child(screen)
	add_child(plate)
	plate.position = DESK
	var shape := BoxShape3D.new()
	shape.size = Vector3(W*11+0.04,H*6+0.026,0.082)
	f.collider(plate,shape)
	f.box(plate,Vector3.ZERO,shape.size,"102a39")
	for j in 4:
		var pos := pad_at(j)
		var switch := BoxShape3D.new()
		switch.size = Vector3(0.232,0.331,0.082)
		f.collider(plate,switch,pos)
		f.box(plate,pos,switch.size,["2b8689","2d636e","aa6236","89502b"][j])
		pads.append(t.label_at(DESK+pos+Vector3(0,0,0.045),["МИР","ВИДЕО","СЛУХ","КНИГИ"][j],0.052))
	for k in 66:
		var pt := Vector3((k%11-5)*W,(2.5-floori(k/11.0))*H,0.045)
		var color := "36687b"
		if k<11 or k>=63:
			color = "20877b" if k in [9,10,65] else "ab572e"
		elif k>=44:
			color = "295266"
		f.box(plate,pt,Vector3(W-0.009,H-0.010,0.02),color)
		var height := 0.071 if legend(k).length()==1 else 0.041
		keys.append(t.label_at(DESK+pt+Vector3(0,0,0.012),legend(k),height))

func front(cam: Camera3D):
	cam.set_orthogonal(2.285,0.03,100)
	cam.position = Vector3(-20.25,1.18,-0.19)
	cam.rotation = Vector3.ZERO

func open(cam: Camera3D):
	visitor_cam = cam
	front(cam)
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_title("Baddle World    /    Медиатека    ·    мышь или клавиатура    ·    Enter открыть    ·    Esc выход")
	var audio := AudioStreamGenerator.new()
	audio.mix_rate = 22050
	audio.buffer_length = 0.45
	speaker.stream = audio
	speaker.play()
	stream = speaker.get_stream_playback()

func pad_at(index: int) -> Vector3:
	return Vector3(-0.87 if index<2 else 0.87,0.178 if index%2==0 else -0.178,0)

func at(p: Vector3):
	var local := p-DESK
	if absf(local.x-1.112)<0.112 and absf(local.y-0.18)<0.17:
		return 74
	for index in 4:
		var from_pad := local-pad_at(index)
		if absf(from_pad.x)<0.12 and absf(from_pad.y)<0.17:
			return 70+index
	var i := roundi(local.x/W+5)
	var j := roundi(2.5-local.y/H)
	if i>=0 and i<11 and j>=0 and j<6:
		return i+j*11
	var pixel := (DISPLAY.y+0.5625-p.y)*384.0
	if absf(p.x-DISPLAY.x)<=1.0 and pixel>=124 and pixel<380:
		return 66+floori((pixel-124)/64.0)
	return -1

func tint(k: int, paint: Color):
	if k>=0 and k<66:
		keys[k].modulate = paint
	elif k>=70 and k<74:
		pads[k-70].modulate = paint

func key(k: int):
	if k<0 or k>=75 or input.size()>=16:
		return
	input.append(str(k))
	tint(highlight,Color("fff1ca"))
	highlight = k
	release = 12
	tint(k,Color("ffb84c"))

func _input(event):
	if not visitor_cam:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		key(at(visitor_cam.project_position(event.position,0.6)))
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_ESCAPE: get_tree().quit()
			KEY_UP: key(6)
			KEY_DOWN: key(7)
			KEY_BACKSPACE: key(63)
			KEY_DELETE: key(64)
			KEY_ENTER,KEY_KP_ENTER: key(9)
			KEY_TAB: key(0)
			KEY_F1: key(1)
			KEY_F2: key(2)
			KEY_F3: key(3)
			KEY_F4: key(4)
			KEY_F5: key(5)
			KEY_F6: key(8)
			KEY_F7: key(10)
			KEY_F8: key(70)
			KEY_F9: key(74)
			_:
				if event.unicode<32:
					return
				var letter := String.chr(event.unicode).to_upper()
				var common := MARKS.find(letter)
				if common>=0:
					key(44+common)
					return
				var alpha := EN.find(letter)>=0
				var i := (EN if alpha else RU).find(letter)
				if i>=0:
					if alpha!=english:
						key(0)
						english = alpha
					key(11+i)

func consume() -> String:
	if input.is_empty():
		return ""
	var result := "@" + ",".join(input)
	input.clear()
	return result

func advance(robot):
	if release>0:
		release -= 1
		if release==0:
			tint(highlight,Color("fff1ca"))
	if not visitor_cam:
		for i in robot.arms.size():
			var arm = robot.arms[i]
			var p: Vector3 = arm.hand.position
			var on_key: bool = arm.touched==plate and p.z>DESK.z
			var on_glass: bool = arm.touched==tablet and p.z>DISPLAY.z
			var index: int = at(p) if on_key or on_glass else -1
			if index>=0 and index!=last_key[i]:
				key(index)
			last_key[i] = index

func receive(packet: Dictionary):
	if packet.has("image"):
		var image := Image.new()
		if image.load_jpg_from_buffer(Marshalls.base64_to_raw(packet.image))==OK:
			image.generate_mipmaps()
			glass.albedo_color = Color.WHITE
			glass.albedo_texture = ImageTexture.create_from_image(image)
			hints.visible = false
		english = packet.en
		for k in range(11,44):
			keys[k].text = legend(k)
	if packet.has("mute"):
		pcm.clear()
	if packet.has("audio"):
		var incoming := Marshalls.base64_to_raw(packet.audio)
		if incoming.size() % 2 != 0:
			return
		pcm.append_array(incoming)
		if stream:
			var frames := PackedVector2Array()
			for i in range(0,incoming.size(),2):
				var level := incoming.decode_s16(i)/32768.0
				frames.append(Vector2(level,level))
			if stream.can_push_buffer(frames.size()):
				stream.push_buffer(frames)

func mix(samples: PackedByteArray,listener: Vector3):
	if pcm.is_empty():
		return
	var gain := clampf(1.24/(1.0+listener.distance_to(DISPLAY)*0.52)-0.13,0,0.92)
	var consumed := mini(pcm.size(),samples.size())
	for i in range(0,consumed,2):
		var v := samples.decode_s16(i) + roundi(pcm.decode_s16(i)*gain)
		samples.encode_s16(i,clampi(v,-32768,32767))
	pcm = pcm.slice(consumed)

func _exit_tree():
	if speaker.stream:
		speaker.stop()
		speaker.stream = null
	stream = null
