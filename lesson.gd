extends Node3D
## An external speaker in the room. Only a pressure waveform reaches the listener.
## Words and the geometry of the toys stay here, like the script of a human demonstrator.
const BANK := "res://media/mentor/"
const PAGES := ["ball","box","cylinder","roll"]
const PRINT := ["МЯЧ","КУБИК","ЦИЛИНДР","МЯЧ\nКАТИТСЯ"]
var mentor
var robot
var toys := []
var clips := {}
var clock := 0
var key := ""
var pos := 0
var pause := 0
var count := 0
var previous := ""
var held := [-1,-1]
var touched := [false,false]
var approached := false
var motion := {}
var spoken := {}
var last_word := ""
var next_name := 0
var book: StaticBody3D
var title: Label3D
var pictures := []
var page := -1
var reading := false
var outdoors := false
var changed_at := 0
const OUTDOOR_LINES := {"wave":"street_hello","walk":"street_walk","invite":"street_call",
	"handle":"street_handle","board":"street_board","drive":"street_drive","brake":"street_brake",
	"parked":"street_stop","exit":"street_exit","offer":"street_offer"}
var rng := RandomNumberGenerator.new()

func build(person, body, props):
	mentor = person
	robot = body
	for prop in props:
		if prop.has_meta("toy_kind"):
			toys.append(prop)

func start(with_book: bool, on_street := false):
	outdoors = on_street
	changed_at = 0
	clock = 0
	key = ""
	pos = 0
	count = 0
	pause = 0
	last_word = ""
	next_name = 0
	previous = ""
	touched = [false,false]
	approached = false
	held = [-1,-1]
	page = -1
	motion.clear()
	spoken.clear()
	reading = with_book
	if not mentor.enabled:
		return
	rng.seed = 81731
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://media/mentor.ru.json"))
	for name in lines:
		var path: String = BANK + name + ".wav"
		if FileAccess.file_exists(path):
			var wav := AudioStreamWAV.load_from_file(path)
			if wav and wav.mix_rate==22050 and not wav.stereo and wav.format==AudioStreamWAV.FORMAT_16_BITS:
				clips[name] = wav.data
	if clips.size()!=lines.size():
		push_warning("Missing mentor voice clips. Run Lesson.cmd or prepare the local voice bank in Baddle.")
	if reading:
		_book()
		_page(0)

func _book():
	# Printed cards occupy a real space in the scene. Both eyes and REWIND see them.
	var f = mentor.furniture
	book = StaticBody3D.new()
	add_child(book)
	book.position = Vector3(.59,1.126,-.48)
	book.rotation.y = -.29
	var shape := BoxShape3D.new()
	shape.size = Vector3(.79,.732,.088)
	f.collider(book,shape)
	f.box(book,Vector3.ZERO,shape.size,"295653")
	f.box(book,Vector3(0,0,.046),Vector3(.75,.69,.012),"fff1cc")
	f.box(book,Vector3(0,.278,.058),Vector3(.61,.012,.006),"c4733d")
	for j in 6:
		f.tube(book,Vector3((j-2.5)*.107,.344,.058),.012,.079,"d58832")
	title = Label3D.new()
	title.modulate = Color("163435")
	title.outline_size = 0
	title.font_size = 96
	title.pixel_size = .00162
	title.position = Vector3(0,-.114,.058)
	book.add_child(title)
	for i in PAGES.size():
		var card := Node3D.new()
		book.add_child(card)
		card.position = Vector3(0,.127,.065)
		pictures.append(card)
		if i==0 or i==3:
			var ball := f.orb(card,Vector3.ZERO,.125,"df613a") as MeshInstance3D
			ball.scale.z = .12
			var stripe := f.box(card,Vector3(0,0,.015),Vector3(.23,.017,.002),"ffe5a4") as MeshInstance3D
			stripe.rotation.z = .41
		elif i==1:
			f.box(card,Vector3.ZERO,Vector3(.212,.212,.014),"38969a")
			f.orb(card,Vector3(0,0,.005),.043,"f7df94").scale.z = .2
		else:
			f.tube(card,Vector3.ZERO,.092,.21,"3371a4").scale.z = .2
			f.tube(card,Vector3(0,.105,0),.092,.001,"76abcc").scale.z = .2

func _page(index: int):
	page = index
	if page<0:
		return
	title.text = PRINT[index]
	title.font_size = 74 if index>=2 else 96
	for i in pictures.size():
		pictures[i].visible = i==page

func _seen(body) -> bool:
	# Mutual visibility is estimated by the adult, with no access to the child's
	# internal eye position, attention, predictions or learned representations.
	var p: Vector3 = body.global_position
	if body.has_meta("toy_kind"):
		# An object can be partially visible over the edge of another toy.
		p.y += .065
	var local: Vector3 = robot.head.to_local(p)
	var depth := -local.z-.22
	if depth<.02 or absf(local.x)>depth or absf(local.y)>depth*.5625:
		return false
	var space := get_world_3d().direct_space_state
	for origin in [robot.head.to_global(Vector3(0,0,-.22)),mentor.head.global_position]:
		var ray := PhysicsRayQueryParameters3D.create(origin,p)
		ray.exclude = [robot.base.get_rid(),mentor.adult.get_rid()]
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and hit.collider!=body:
			return false
	return true

func say(line: String, gap := 36):
	if pause>0 or not key.is_empty() or not clips.has(line):
		return
	key = line
	last_word = line
	count += 1
	pos = 0
	pause = gap + rng.randi_range(0,13)

func _name(body):
	var kind: String = body.get_meta("toy_kind")
	say(kind if last_word==kind+"2" or (last_word!=kind and rng.randf()<.63) else kind+"2")

func _comment():
	var close: bool = robot.base.position.distance_to(mentor.adult.position)<.96
	var event := ""
	for i in robot.arms.size():
		var arm = robot.arms[i]
		var idx := toys.find(arm.grasp) if arm.grasp else -1
		var pressed: bool = arm.tick_contact>0.
		if idx!=held[i]:
			if idx>=0 and _seen(toys[idx]):
				event = "take"
			elif held[i]>=0 and _seen(toys[held[i]]):
				event = "release"
		elif event=="" and pressed and not touched[i] and arm.touched in toys and _seen(arm.touched):
			event = "touch"
		held[i] = idx
		touched[i] = pressed
	if event=="" and close and not approached and mentor.action=="invite":
		event = "near"
	approached = close
	# Describe the measured result even if the planned demonstration failed.
	for i in toys.size():
		var item: RigidBody3D = toys[i]
		var velocity := item.linear_velocity
		var state := ""
		if i in held:
			state = "up" if velocity.y>.14 else "hold"
		elif velocity.y<-.48:
			state = "fall"
		elif Vector2(velocity.x,velocity.z).length()>.13:
			state = "roll" if item.get_meta("toy_kind")=="ball" and item.angular_velocity.length()>1. else "slip"
		var id := str(i)
		var old: String = motion.get(id,"")
		motion[id] = state
		if state!=old:
			spoken.erase(id)
		var ongoing := state in ["roll","up","hold","fall","slip"] and not spoken.has(id)
		if (ongoing or old!=state) and clock>45 and event=="" and pause==0 and key=="" and _seen(item):
			spoken[id] = true
			if state=="roll":
				event = "roll" if rng.randf()<.6 else "roll2"
			elif state=="" and old=="roll" and velocity.length()<.05:
				event = "stop"
			elif state!="":
				event = state
	if event!="" and (event.begins_with("roll") or rng.randf()<.86):
		say(event,43)

func advance():
	if not mentor.enabled:
		return
	clock += 1
	if key.is_empty() and pause>0:
		pause -= 1
	var action: String = mentor.action
	var changed := previous!=action
	previous = action
	if outdoors:
		# The adult comments on their own action at its onset. If the previous
		# phrase is still playing, don't queue a description of a past event.
		if changed:
			changed_at = clock
		if clock-changed_at<25 and OUTDOOR_LINES.has(action) and key.is_empty() and pause==0:
			if mentor.beckon or action not in ["invite","offer"]:
				say(OUTDOOR_LINES[action],5)
			changed_at = -30
		return
	if robot.base.position.distance_to(mentor.adult.position)>4.8:
		return
	_comment()
	if reading:
		var i := floori(clock/330.)%PAGES.size()
		if i!=page:
			_page(i)
		if page==3:
			pictures[page].position.x = .175*sin((clock%330)*TAU/165.)
		if clock%330==50 and _seen(book):
			say("read_"+PAGES[i])
		return
	if changed:
		match action:
			"wave": say("hello" if count==0 else "look",25)
			"point":
				if mentor.ball and _seen(mentor.ball) and fmod(mentor.seconds,36.)<4.8:
					_name(mentor.ball)
			"walk":
				if fmod(mentor.seconds,36.)<11.:
					say("step")
			"invite": say("come" if fmod(mentor.seconds,36.)<18.5 else "here",60)
	# During long pauses name a visible toy. Avoid filling every silence.
	if action=="idle" and pause==0 and key.is_empty() and clock>=next_name and clock>445:
		next_name = clock+rng.randi_range(158,293)
		var visible_toys := toys.filter(_seen)
		if not visible_toys.is_empty():
			var candidate = visible_toys[rng.randi_range(0,visible_toys.size()-1)]
			if clock%5==0 and candidate==mentor.ball:
				say("ask")
			else:
				_name(candidate)

func mix(pcm: PackedByteArray, listener: Vector3):
	if key.is_empty():
		return
	var samples: PackedByteArray = clips[key]
	var gain := .91/sqrt(1.+listener.distance_squared_to(mentor.head.global_position))
	for i in range(0,mini(pcm.size(),samples.size()-pos),2):
		var value := pcm.decode_s16(i) + gain*samples.decode_s16(pos)
		pcm.encode_s16(i,clampi(roundi(value),-32768,32767))
		pos += 2
	if pos==samples.size():
		pos = 0
		key = ""

func snapshot() -> Dictionary:
	if not mentor.enabled:
		return {}
	return {"clock":clock,"changed_at":changed_at,"key":key,"pos":pos,"pause":pause,"count":count,"previous":previous,
		"held":held[0],"touched":touched[0],"left_held":held[1],"left_touched":touched[1],"approached":approached,"motion":motion.duplicate(),"spoken":spoken.duplicate(),
		"last":last_word,"next":next_name,"page":page,"rng":str(rng.state)}

func restore(s: Dictionary, with_book: bool, on_street := false):
	start(with_book,on_street)
	if not mentor.enabled or s.is_empty():
		return
	clock = int(s.clock)
	changed_at = int(s.get("changed_at",clock))
	key = s.key
	pos = int(s.pos)
	if not clips.has(key) or pos<0 or pos%2 or pos>=clips[key].size():
		key = ""
		pos = 0
	pause = int(s.pause)
	count = int(s.count)
	previous = s.previous
	held = [int(s.held),int(s.get("left_held",-1))]
	touched = [s.touched,s.get("left_touched",false)]
	approached = s.approached
	motion = s.motion.duplicate()
	spoken = s.get("spoken",{}).duplicate()
	last_word = s.last
	next_name = int(s.next)
	rng.state = int(s.rng)
	if reading:
		_page(int(s.page))
