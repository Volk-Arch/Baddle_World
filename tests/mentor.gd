extends SceneTree
## Godot --headless --fixed-fps 60 --script tests/mentor.gd
## Optional rendered inspection with BADDLE_MENTOR_FRAMES pointing to an existing directory.
var f := preload("res://furnish.gd").new()
var body := preload("res://body.gd").new()
var life := preload("res://life.gd").new()
var teacher = life.mentor
var motors := {}
var camera := Camera3D.new()
var frame := 0
var initial := Vector3.ZERO
var errors := 0
var steps := 0
var contacts := 0
var folder := OS.get_environment("BADDLE_MENTOR_FRAMES")

func _initialize():
	_setup.call_deferred()

func _setup():
	root.add_child(f)
	f.build()
	f.add_child(body)
	body.build(f)
	body.base.position.z = 1.64
	body.head.rotation.x = -.17
	body.hand.position = body.base.to_global(body.target)
	body.update_arm()
	var station := preload("res://station.gd").new()
	f.add_child(station)
	station.build(f)
	f.add_child(life)
	life.build(f,body,station)
	for port in body.PORTS:
		motors[port] = 0.
	teacher.footfall.connect(_step)
	teacher.tap.connect(_contact)
	teacher.start(false)
	check(teacher.snapshot().is_empty() and not teacher.visible,"disabled at birth")
	life.start("objects")
	f.add_child(camera)
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = 90
	camera.current = true
	camera.global_transform = body.head.global_transform.translated_local(Vector3(0,0,-.22))

func _contact(_pos: Vector3, _mat: String, pressure: float):
	check(pressure>0.,"zero pressure")
	contacts += 1

func _step(_pos: Vector3, speed: float):
	check(speed>0.,"a footfall needs motion")
	steps += 1

func check(ok: bool, message: String):
	if not ok:
		printerr(frame," ",message)
		errors += 1

func _physics_process(dt):
	if not life.is_inside_tree():
		return false
	frame += 1
	if frame == 28:
		initial = teacher.ball.position
	if frame == 420:
		check(teacher.ball.position.distance_to(initial)<.01,"gesture level displaced the ball")
		check(steps==0 and contacts==0,"gesture level touched or walked")
		life.start("lesson")
		camera.global_transform = body.head.global_transform.translated_local(Vector3(-0.034,0,-.22))
	life.advance(motors,dt)
	var k := frame-419
	if k == 209:
		check(teacher.action=="point","missing pointing gesture")
	if k == 318:
		check(teacher.action=="push","missing demonstration")
		check(teacher.ball.position.distance_to(initial)<.01,"the ball moved before touch")
		var state: Dictionary = teacher.snapshot()
		var p: Vector3 = teacher.arms[1].palm.position
		teacher.restore(JSON.parse_string(JSON.stringify(state)))
		check(p.distance_to(teacher.arms[1].palm.position)<.0001 and teacher.pushing,"interrupted push lost on restore")
	if k == 425:
		print("Ball ",initial," -> ",teacher.ball.position," contacts ",contacts)
		check(contacts>0,"silent palm")
		check(teacher.ball.position.x-initial.x>.17,"no real contact transfer")
	if k in [840,1410]:
		print("Invitation ",teacher.adult.position," step count ",steps)
		check(teacher.action=="invite" and steps>2,"did not beckon")
		check(teacher.adult.position.x<-1.24 and teacher.adult.position.z>-.12,"stuck behind desk")
	if k == 1410:
		check(teacher.adult.position.z>1.12,"did not step onto open floor")
	if k == 2110:
		print("Return ",teacher.adult.position)
		check(teacher.adult.position.distance_to(teacher.DESK)<.05,"walk did not return")
		check(body.base.position.is_equal_approx(Vector3(-1.16,0,2.54)),"teacher moved the learner")
		teacher.restore({})
		check(not teacher.visible and teacher.adult.collision_layer==0,"legacy save left a ghost")
		print("Mentor physics errors: ",errors)
		quit(1 if errors else 0)
	if folder.is_absolute_path() and k in [85,224,342,842,1410]:
		if k>840:
			camera.position = Vector3(1.36,2.46,2.72)
			camera.look_at(teacher.adult.position+Vector3.UP)
			camera.fov = 72
		capture(k)
	return false

func capture(k: int):
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join("mentor-%04d.png"%k))==OK,"render failed")
