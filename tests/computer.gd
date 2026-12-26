extends SceneTree
## In-engine test of the visitor view without using the desktop keyboard or pointer.
var room
var checks := 0
var bad := false

func _initialize():
	room = load("res://room.tscn").instantiate()
	root.add_child(room)
	call_deferred("probe")

func verify(value: bool, what: String):
	checks+=1
	if not value:
		bad = true
		printerr("Computer test failed: ",what)

func probe():
	var machine=room.life.computer
	var cam=room.main_cam
	room.set_process(false)
	room.set_physics_process(false)
	room.life.start("terminal")
	# Actions on the human keyboard must be ignored during an autonomous session.
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_ENTER
	machine._input(key)
	verify(machine.consume()=="","visitor disabled")
	machine.open(cam)
	verify(machine.at(machine.DESK+Vector3(1.112,0.18,0))==74,"feed")
	machine._input(key)
	verify(machine.consume()=="@9","enter")
	for k in 66:
		var location: Vector3=machine.keys[k].position
		var mouse:=InputEventMouseButton.new()
		mouse.pressed=true
		mouse.button_index=MOUSE_BUTTON_LEFT
		mouse.position=cam.unproject_position(location)
		machine._input(mouse)
		verify(machine.consume()=="@"+str(k),"mouse "+str(k))
	for j in 4:
		verify(machine.at(machine.DESK+machine.pad_at(j))==70+j,"pad "+str(j))
		var height: float=machine.DISPLAY.y+0.5625-(156+64*j)/384.0
		verify(machine.at(Vector3(machine.DISPLAY.x,height,machine.DISPLAY.z))==66+j,"touch row "+str(j))
	var samples:=PackedByteArray()
	samples.resize(4410)
	samples.encode_s16(500,18000)
	machine.receive({"audio":Marshalls.raw_to_base64(samples)})
	var mix:=PackedByteArray()
	mix.resize(4410)
	machine.mix(mix,machine.DISPLAY+Vector3.BACK)
	verify(mix.decode_s16(500)>3000,"audio")
	mix.fill(0)
	machine.mix(mix,machine.DISPLAY)
	verify(mix.decode_s16(500)==0,"consume once")
	print("Computer: ",checks," checks. Success=",not bad)
	await create_timer(0.1).timeout
	machine.speaker.stop()
	machine.stream = null
	await process_frame
	room.queue_free()
	await create_timer(0.15).timeout
	quit(1 if bad else 0)
