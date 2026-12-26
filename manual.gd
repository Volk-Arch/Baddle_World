extends CanvasLayer
## Optional operator controls. Never instantiated when a substrate is connected.
var output := AudioStreamPlayer.new()
var stream: AudioStreamGeneratorPlayback
var status := Label.new()
var help := Label.new()
var retina := SubViewport.new()
var eye := Camera3D.new()
var orbit := 0.81
var rise := 0.33
var radius := 32.0
var pointer := false
var rig
var step := 0
const PLACES := {"home":"Дом","library":"Библиотека","lab":"Лаборатория","street":"Проспект","bench":"Сервисный стол",
	"garage":"Гараж","school":"Школа","park":"Парк","workshop":"Мастерская","track":"Автодром","terminal":"Компьютер"}

func badge(node: Label):
	add_child(node)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("10202be9")
	panel.set_corner_radius_all(9)
	panel.set_content_margin_all(10)
	node.add_theme_stylebox_override("normal",panel)
	node.add_theme_font_size_override("font_size",14)
	node.add_theme_color_override("font_color",Color("ffedc8"))

func start(room):
	rig = room
	retina.size = Vector2i(384,216)
	retina.render_target_update_mode = SubViewport.UPDATE_DISABLED
	eye.keep_aspect = Camera3D.KEEP_WIDTH
	eye.fov = 90
	eye.near = 0.03
	retina.add_child(eye)
	rig.add_child(retina)
	eye.current = true
	badge(status)
	status.position = Vector2(14,14)
	badge(help)
	help.position = Vector2(14,468)
	help.text = "WASD   движение      Стрелки   взгляд      IJKL   кисть   U / O   вылет   F / G   захват   Shift   левая\n1   район     2   сверху     3   глаза     4   панорама города   ·   мышь и колесо     H   скрыть"
	if rig.life.spawn in ["street","night"]:
		rig.manual_view = 3
	elif rig.life.car.driving:
		rig.manual_view = 2
	var generator := AudioStreamGenerator.new()
	generator.mix_rate = 22050
	generator.buffer_length = 0.28
	output.stream = generator
	output.volume_db = -9
	add_child(output)
	output.play()
	stream = output.get_stream_playback()

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_H:
			visible = not visible
		if event.keycode == KEY_4:
			rig.manual_view = 3
	if rig.manual_view != 3:
		return
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			pointer = event.pressed
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_UP:
			radius = maxf(4.5,radius*0.89)
		elif event.pressed and event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			radius = minf(96,radius*1.12)
	elif event is InputEventMouseMotion and pointer:
		orbit -= event.relative.x*0.008
		rise = clampf(rise+event.relative.y*0.006,0.13,1.52)

func update(cam: Camera3D):
	var life = rig.life
	if rig.manual_view==3:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.cull_mask = 3
		cam.fov = 49
		var p: Vector3 = rig.robot.base.position + Vector3.UP*0.8
		var offset := Vector3(sin(orbit)*cos(rise),sin(rise),cos(orbit)*cos(rise))
		cam.position = p + offset*radius
		cam.look_at(p)
	var mins := floori(life.town.clock*60.0)
	status.text = "BADDLE WORLD     /     %s     ·     %02d∶%02d     ·     %.1f м/с" % [
		PLACES[life.zone],int(mins/60.0),mins%60,rig.robot.speed]
	if life.car.driving:
		status.text += "     /     Выход   F на остановке"

func listen():
	step += 1
	if step%6 != 0:
		return
	eye.global_transform = rig.robot.head.global_transform.translated_local(Vector3(-0.034,0,-0.22))
	retina.render_target_update_mode = SubViewport.UPDATE_ONCE
	record_eye()
	if stream==null:
		return
	var pcm: PackedByteArray = rig.life.sound()
	var frames := PackedVector2Array()
	frames.resize(2205)
	for i in 2205:
		var level := pcm.decode_s16(i*2)/32768.0
		frames[i] = Vector2(level,level)
	if stream.can_push_buffer(frames.size()):
		stream.push_buffer(frames)

func record_eye():
	await RenderingServer.frame_post_draw
	if is_inside_tree():
		rig.station.remember(retina.get_texture().get_image())

func _exit_tree():
	output.stop()
	output.stream = null
	stream = null
