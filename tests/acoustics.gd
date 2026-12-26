extends SceneTree
## Run with Godot --headless --script tests/acoustics.gd. Real Jolt contacts
## plus a microphone at a fixed position. No Baddle, network or training data.
const Sound = preload("res://acoustics.gd")
const MIC := Vector3(0,1,0)
var failed := false
var tick := 0
var sound := Sound.new()
var ball := RigidBody3D.new()
var block := RigidBody3D.new()
var base := Node3D.new()
var car := {"driving":false}
var robot := {"base":base, "arms":[{"hand":base,"tick_contact":0.,"touched":null}], "tick_bump":0., "speed":0., "spin":0.}
var first_contact := -1
var rolled := false
var scraped := false
var worst_us := 0

func verify(ok: bool, why: String):
	if not ok:
		failed = true
		printerr("FAIL ", why)

func attach(parent: Node3D, shape: Shape3D):
	var collision := CollisionShape3D.new()
	collision.shape = shape
	parent.add_child(collision)
	root.add_child(parent)

func read(source, count: int, listener := MIC) -> PackedByteArray:
	var pcm := PackedByteArray()
	pcm.resize(2*count)
	source.mix(pcm,listener)
	return pcm

func power(pcm: PackedByteArray) -> float:
	var sum_sq := 0.
	for j in range(0,pcm.size(),2):
		var x := pcm.decode_s16(j)
		sum_sq += float(x*x)
	return sum_sq

func resume(source) -> Sound:
	var copy := Sound.new()
	copy.build([])
	copy.restore(JSON.parse_string(JSON.stringify(source.snapshot(), "", false, true)), false)
	return copy

func _initialize():
	root.add_child(base)
	var floor_body := StaticBody3D.new()
	floor_body.position = Vector3(0,-.5,0)
	floor_body.set_meta("sound_material","stone")
	var slab := BoxShape3D.new()
	slab.size = Vector3(40,1,40)
	attach(floor_body, slab)
	var sphere := SphereShape3D.new()
	sphere.radius = .15
	ball.position = Vector3(2,.77,2)
	ball.mass = .18
	ball.set_meta("sound_material","rubber")
	ball.linear_velocity = Vector3(1.5,0,0)
	attach(ball,sphere)
	var cube := BoxShape3D.new()
	cube.size = Vector3.ONE * .27
	block.position = Vector3(-2,.135,-2)
	block.mass = .18
	block.lock_rotation = true
	block.physics_material_override = PhysicsMaterial.new()
	block.physics_material_override.friction = .35
	attach(block,cube)
	sound.build([ball,block])

func checks():
	var taps := Sound.new()
	taps.build([])
	taps.advance(robot,car,1./60.)
	verify(power(read(taps,368)) == 0., "idle")
	robot.arms[0].tick_contact = .5
	taps.advance(robot,car,1./60.)
	var near := resume(taps)
	var far_clip := read(resume(taps),900,Vector3(0,8,0))
	var full := read(near,900)
	verify(power(full) > 10. * power(far_clip) and power(far_clip) > 0., "distance")
	var prefix := read(taps,368)
	verify(prefix == full.slice(0,736), "sample alignment")
	var tail := read(resume(taps),532)
	verify(tail == full.slice(736) and power(tail) > 0., "mid-pulse reload")
	read(taps,532)
	taps.advance(robot,car,1./60.)
	verify(power(read(taps,368)) == 0., "held pressure does not retrigger")
	robot.arms[0].tick_contact = 0.
	taps.advance(robot,car,1./60.)
	robot.arms.append({"hand":base,"tick_contact":.5,"touched":null})
	taps.advance(robot,car,1./60.)
	verify(power(read(taps,900))>0.,"left palm contact")
	taps = resume(taps)
	taps.advance(robot,car,1./60.)
	verify(power(read(taps,900))==0.,"left palm held through restore")
	robot.arms.pop_back()
	robot.arms[0].tick_contact = .9
	taps.advance(robot,car,1./60.)
	verify(power(read(taps,900)) > power(full), "pressure")
	robot.arms[0].tick_contact = 0.
	taps.advance(robot,car,1./60.)
	taps.strike(base.position,"metal",4000.)
	verify(read(taps,900) != full and power(read(taps,368)) > 0., "metal resonance")
	taps.restore({},false)
	taps.footfall(base.position,1.)
	verify(power(read(taps,900)) > 0. and taps.floor_material(base.position) == "stone", "shoe on ground")
	robot.speed = .5
	taps.advance(robot,car,1./60.)
	verify(power(read(taps,368)) > 0., "rolling base")
	robot.speed = 0.
	taps.advance(robot,car,1./60.)
	verify(power(read(taps,367)) == 0., "blocked wheels")
	taps.restore({},true)
	robot.arms[0].tick_contact = .6
	taps.advance(robot,car,1./60.)
	verify(power(read(taps,367)) == 0., "old save holding a contact")
	robot.arms[0].tick_contact = 0.
	taps.tap(Vector3.ZERO, "rubber", .04)
	verify(power(read(taps,900)) > 0., "palm impulse")
	var slider := AnimatableBody3D.new()
	slider.sync_to_physics = false
	slider.position = Vector3(1,.5,-.4)
	root.add_child(slider)
	var guided := Sound.new()
	guided.build([], [slider])
	guided.advance(robot,car,1./60.)
	verify(power(read(guided,368)) == 0., "stationary rail")
	slider.position.x += .01
	guided.advance(robot,car,1./60.)
	verify(power(read(guided,367)) > 0., "sliding rail")
	var copy := Sound.new()
	copy.build([], [slider])
	copy.restore(JSON.parse_string(JSON.stringify(guided.snapshot())),false)
	slider.position.x += .01
	copy.advance(robot,car,1./60.)
	guided.advance(robot,car,1./60.)
	verify(read(guided,368)==read(copy,368), "resume while sliding")
	copy.advance(robot,car,1./60.)
	verify(power(read(copy,367))==0., "stopped slider")
	copy.restore({},false)
	slider.position.x -= 1.
	copy.advance(robot,car,1./60.)
	verify(power(read(copy,368))==0., "old slider pose cannot make sound at load")

func _physics_process(dt):
	tick += 1
	if tick == 1:
		checks()
	var start := Time.get_ticks_usec()
	sound.advance(robot,car,dt)
	var pcm := read(sound,368 if tick%2 else 367)
	worst_us = maxi(worst_us, Time.get_ticks_usec()-start)
	var state := PhysicsServer3D.body_get_direct_state(ball.get_rid())
	if first_contact < 0:
		if state.get_contact_count():
			first_contact = tick
			verify(power(pcm)>0. and not sound.pulses.is_empty(), "first impact")
			verify(sound.pulses[0].material == "rubber", "material on physical contact")
		else:
			verify(power(pcm)==0., "no sound in free fall")
	if tick == 34:
		rolled = sound.tracks.has("0") and power(pcm)>0.
		verify(rolled, "rolling under load")
		var copy := resume(sound)
		verify(read(copy,367) == read(sound,367), "rolling phase after resume")
		block.linear_velocity = Vector3(2.7,0,0)
	if tick == 39:
		scraped = sound.tracks.has("1") and sound.tracks["1"].rate > sound.tracks["0"].rate
		verify(scraped, "sliding and rolling excite different spectra")
	if tick == 50:
		verify(first_contact>5, "drop time")
		print("Acoustics: contact tick=",first_contact," rolled=",rolled," scraped=",scraped," worst_us=",worst_us)
		quit(1 if failed else 0)
	return false
