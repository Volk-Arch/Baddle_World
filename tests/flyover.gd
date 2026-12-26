extends SceneTree
## Optional B-roll. The autonomous subject never connects to this instance.
const LENGTH := 120
var i := -6
var room
var out: String
var viewport: SubViewport
var lens: Camera3D
var finishing := false

func _initialize():
	out = OS.get_environment("BADDLE_REEL_FRAMES")
	if not out.is_absolute_path() or not DirAccess.dir_exists_absolute(out):
		printerr("Choose a new output directory in BADDLE_REEL_FRAMES")
		quit(1)
		return
	room = load("res://room.tscn").instantiate()
	root.add_child(room)
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280,720)
	viewport.msaa_3d = Viewport.MSAA_4X
	lens = Camera3D.new()
	lens.near = 0.035
	viewport.add_child(lens)
	room.add_child(viewport)
	lens.current = true

func view(subject: Vector3, radius: float, yaw: float, rise: float, fov: float, roofs: bool):
	lens.position = subject + Vector3(sin(yaw)*cos(rise),sin(rise),cos(yaw)*cos(rise))*radius
	lens.look_at(subject)
	lens.cull_mask = 3 if roofs else 1
	lens.fov = fov

func _process(_dt):
	if finishing or not room:
		return false
	i+=1
	if i==-4:
		room.manual.visible = false
		room.set_process(false)
		room.set_physics_process(false)
	if i<0:
		return false
	var t := (i%LENGTH)/float(LENGTH)
	var shot := floori(float(i)/LENGTH)
	match shot:
		0:
			view(Vector3(0,0.85,0.9),37.5-7*t,0.54+0.47*t,0.42-0.13*t,49,true)
		1:
			view(Vector3(0,0.93,0.49),1.93-0.16*t,-1.56-0.70*t,0.32-0.15*t,43,false)
		2:
			if i==LENGTH*2:
				room.life.start("bench")
			view(Vector3(2,1.24,24.16),1.51+0.63*t,2.41-0.96*t,0.48+0.35*t,48,false)
		3:
			room.life.town.animate(Vector3.ZERO,605,0)
			view(Vector3(0,1.54,1.9),33+3*t,-0.87+0.47*t,0.38,47,true)
		_:
			finishing = true
			finish()
			return false
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	capture(i)
	return false

func capture(k: int):
	await RenderingServer.frame_post_draw
	var result := viewport.get_texture().get_image().save_jpg(out.path_join("%04d.jpg"%k),0.94)
	if result!=OK:
		quit(2)

func finish():
	room.queue_free()
	await create_timer(0.15).timeout
	quit()
