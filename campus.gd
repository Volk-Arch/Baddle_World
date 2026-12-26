extends Node3D
## Public buildings and manipulable fixtures. Text and audio belong to the scenery.
var t
var f
var drawer := AnimatableBody3D.new()
var drawer_out := 0.0
var drawer_target := 0.0
var latched := false
var dog := AnimatableBody3D.new()
var paws: Array[Node3D] = []
var water: Array[Node3D] = []
var keyboard := StaticBody3D.new()
var screen: Label3D
var selection: Label3D
var last_key := [-1,-1]
var query := ""
var document := 0
var books := []
var narration := PackedByteArray()
var cursor := -1
var request := ""
var network_text := ""
var network := false
var school_switch := StaticBody3D.new()
var school_light := OmniLight3D.new()
var lit := false
var pressed := false
const KEYS := "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ⌫→?"
var scale_text: Label3D
var dial := Node3D.new()
var weighed := 0
var scale_button := StaticBody3D.new()
var tare := 0
var scale_down := false
var tram := AnimatableBody3D.new()
const DESK := Vector3(-23,0.72,0.28)

func pavilion(x: float,z: float,w: float,d: float,nameplate: String,paint: String):
	t.b(x,-0.008,z,w,0.014,d,"e2c8a4")
	t.solid(x,1.95,z-d/2,w,3.90,0.16,"f0d7a8")
	t.b(x,2.05,z-d/2-0.1,w-0.40,3.34,0.12,paint)
	t.label_at(Vector3(x,2.61,z-d/2-0.19),nameplate,0.52,PI)
	for j in 5:
		t.b(x+(j-2)*0.83,1.36,z-d/2-0.186,0.59,0.22+0.20*j,0.074,t.GOLD if j%2 else t.IVORY)
	t.roof(Vector3(x,4,z),Vector3(w+0.58,0.27,d+0.48),paint)
	for side in [-1,1]:
		t.solid(x+side*w/2,0.43,z,0.17,0.86,d,paint)
		t.solid(x+side*w/2,3.56,z,0.17,0.82,d,paint)
		for k in 4:
			t.solid(x+side*w/2,2,z-d/2+k*d/3,0.19,4,0.18,t.IVORY)
		t.solid(x+side*(w/2-0.43),1.54,z+d/2,0.84,3.08,0.21,paint)
		t.b(x+side*(w/2-0.43),1.46,z+d/2+0.15,0.35,2.76,0.11,t.IVORY)
	t.b(x,3.45,z+d/2,w,0.92,0.27,paint)
	t.b(x,2.94,z+d/2+0.33,w+0.28,0.12,0.85,t.GOLD)
	t.label_at(Vector3(x,3.46,z+d/2+0.15),nameplate,0.59)
	t.b(x,-0.01,z+d/2+1.34,w*0.49,0.02,2.71,"d5be99")
	for j in range(-1,2):
		t.pole(x+j*1.41,3.29,z,0.024,1.1,t.INK)
		t.stamp("light",Vector3(x+j*1.41,2.74,z),Vector3(0.44,0.24,0.44),"ffe5ae")

func garage():
	pavilion(6.85,0.8,4.84,6.34,"02   ГАРАЖ","2c5369")
	for k in 2:
		t.b(5.47+k*2.76,0.009,1.45,0.111,0.015,6.8,"faf0bd")
	for i in 3:
		t.solid(4.90,0.295+i*0.54,-1.44,0.71,0.52,1.38,"ad4935")
		t.b(4.90,0.34+i*0.54,-0.72,0.53,0.07,0.04,t.IVORY)
	for z in [-1.4,0,1.4]:
		t.b(9.11,1.25,z,0.16,0.82,0.62,"d49a39")
	for i in 4:
		t.b(-5+i*2.28,0.002,19.1,0.11,0.012,3.82,"f5eaca")
	for z in [17.43,20.72]:
		t.b(6.53,0.002,z,5.21,0.012,0.11,"fff3c8")

func library():
	pavilion(-23,0,9,7,"03   БИБЛИОТЕКА","246d77")
	for x in [-26.2,-24.1,-21.95,-19.83]:
		t.solid(x,1.19,-2.88,1.92,2.38,0.48,"925536")
		for shelf in 4:
			for i in 11:
				var h := 0.31+0.027*((i*3+shelf)%6)
				t.b(x-0.77+i*0.154,0.12+shelf*0.58+h/2,-2.57,0.142,h,0.22,t.FACADES[(i+shelf)%7])
	t.bench(-25.68,1.58)
	t.bench(-20.26,1.58)
	t.solid(-23,0.31,-0.13,2.19,0.62,0.71,"84513e")
	t.solid(-23,0.645,-0.13,2.56,0.09,0.78,"dda268")
	t.solid(-23,1.53,-0.08,2.36,1.18,0.095,"142e43")
	t.b(-23,0.84,-0.08,0.16,0.38,0.10,t.INK)
	t.label_at(Vector3(-23,1.99,-0.025),"ЧИТАЛЬНЫЙ ЗАЛ",0.093,0,"74dacb")
	screen = t.label_at(Vector3(-23,1.55,-0.024),"",0.109)
	selection = t.label_at(Vector3(-23,1.081,-0.024),"",0.089,0,"fad880")
	keyboard.position = DESK
	add_child(keyboard)
	var keys := BoxShape3D.new()
	keys.size = Vector3(1.32,0.53,0.086)
	f.collider(keyboard,keys)
	f.box(keyboard,Vector3.ZERO,keys.size,"20435a")
	for i in 36:
		var u := (i%9-4)*0.144
		var v := (1.5-floori(i/9.0))*0.128
		f.box(keyboard,Vector3(u,v,0.046),Vector3(0.13,0.112,0.025),"bb6c36" if i>=33 else "356177")
		t.label_at(DESK+Vector3(u,v,0.061),KEYS[i],0.082)
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://media/books.json"))
	if parsed is Array:
		books = parsed
	# Local, operator-supplied reading material. No direct route into Baddle's memory.
	var extra := "res://.local/books.json"
	if FileAccess.file_exists(extra):
		var pages = JSON.parse_string(FileAccess.get_file_as_string(extra))
		if pages is Array:
			for i in mini(pages.size(),256):
				var data = pages[i]
				if data is Dictionary and data.get("title") is String and data.get("page") is String:
					books.append({"title":data.title.left(26),"page":data.page.left(140),"local":i})
	show_book()

func show_book():
	if books.is_empty():
		screen.text = "Нет книг"
		return
	var record: Dictionary = books[document]
	screen.text = record.title+"\n\n"+record.page
	selection.text = "› "+query+"     ·     "+str(document+1)+" / "+str(books.size())
	narration = PackedByteArray()
	var path := "res://media/book%d.wav" % document
	if record.has("local"):
		path = "res://.local/book%d.wav" % int(record.local)
	if FileAccess.file_exists(path):
		var audio := AudioStreamWAV.load_from_file(path)
		if audio and audio.mix_rate == 22050 and not audio.stereo and audio.format == AudioStreamWAV.FORMAT_16_BITS:
			narration = audio.data
	cursor = -1

func type_key(k: int):
	network_text = ""
	if k == 33:
		query = query.left(maxi(0,query.length()-1))
	elif k == 34:
		query = ""
		document = (document+1)%books.size()
	elif k == 35:
		if network and not query.is_empty():
			request = query
			selection.text = "Поиск…"
		else:
			selection.text = "Введите слово" if network else "Только местные книги"
		return
	elif k<33 and query.length()<18:
		query += KEYS[k]
	if not query.is_empty():
		for i in books.size():
			if query in (str(books[i].title)+" "+str(books[i].page)).to_upper():
				document = i
				show_book()
				cursor = 0
				return
		screen.text = "Нет совпадений"
		selection.text = "› "+query
		cursor = -1
		return
	show_book()
	cursor = 0

func web_result(answer: String):
	network_text = answer.left(140)
	var lines := PackedStringArray()
	for start in range(0,network_text.length(),28):
		lines.append(network_text.substr(start,28))
	screen.text = "\n".join(lines)
	selection.text = "› "+query+"   ·   Википедия"

func school():
	pavilion(-23,22,8,7,"04   ШКОЛА","b85e48")
	t.solid(-23,1.57,18.71,5.24,2.16,0.18,"21665d")
	t.label_at(Vector3(-23,1.94,18.82),"○     +     ○     =     ○ ○",0.51)
	t.label_at(Vector3(-23,1.13,18.82),"1        2        3        4",0.42,0,"f8d272")
	t.solid(-23,0.71,21.7,3.31,0.1,1.1,"d99d5c")
	for side in [-1,1]:
		t.solid(-23+side*1.41,0.33,21.7,0.135,0.66,0.86,"9b553e")
		t.bench(-23+side*2.59,23.6)
	for i in 4:
		f.toy(Vector3(-24.17+i*0.46,0.88,21.64),0.202,[t.GOLD,t.RED,t.TEAL,"9476bf"][i],"ball" if i%2 else "box")
	school_switch.position = Vector3(-22.08,0.863,21.93)
	add_child(school_switch)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.33,0.19,0.31)
	f.collider(school_switch,shape)
	f.box(school_switch,Vector3.ZERO,shape.size,"ed653d")
	add_child(school_light)
	school_light.position = Vector3(-23,2.18,21.8)
	school_light.light_color = Color("ffd16c")
	school_light.light_energy = 2.4
	school_light.omni_range = 5.1
	school_light.visible = false

func workshop():
	pavilion(2,24.3,7.7,6.0,"05   МАСТЕРСКАЯ","337672")
	t.solid(2,1.54,21.64,4.47,1.94,0.16,"87553d")
	for row in 5:
		for col in 14:
			t.b(0.19+0.28*col,0.91+row*0.31,21.74,0.048,0.048,0.042,"482f27")
	for x in [0.71,1.51,2.23,3.18]:
		t.b(x,1.69,21.82,0.079,0.81,0.06,"ffc972",0)
		t.b(x,2.08,21.82,0.32,0.14,0.095,"90a9ad")
	t.solid(2,1.055,23.7,3.38,0.086,1.36,"dba864")
	for side in [-1,1]:
		t.solid(2+side*1.39,0.507,23.7,0.22,1.01,1.22,t.INK)
	t.solid(2,0.15,23.7,2.48,0.30,1.26,"3c5964")
	drawer.position = Vector3(2,0.63,23.79)
	drawer.sync_to_physics = false
	add_child(drawer)
	for spec in [[0,0,0.6,2.25,0.54,0.09],[0,-0.248,0,2.23,0.065,1.16],
			[0,0,-0.55,2.22,0.44,0.08],[-1.08,0,0,0.07,0.44,1.1],[1.08,0,0,0.07,0.44,1.1],
			[0,0,0.716,0.69,0.12,0.15]]:
		var p := Vector3(spec[0],spec[1],spec[2])
		var shape := BoxShape3D.new()
		shape.size = Vector3(spec[3],spec[4],spec[5])
		f.collider(drawer,shape,p)
		f.box(drawer,p,shape.size,t.GOLD if spec[2]>0.61 else "bd583d")
	f.toy(Vector3(1.75,0.522,24.03),0.215,t.GOLD,"ball")
	f.toy(Vector3(2.43,0.5195,24.06),0.21,"346dbc","box")
	for i in 4:
		f.toy(Vector3(0.7 if i<2 else 3.3,1.227 if i%2 else 1.192,23.50+(i%2)*0.41),0.18,[t.RED,t.IVORY,t.GOLD,t.INK][i],"cylinder" if i%2 else "box")

func park():
	t.b(25,0.001,22,12.26,0.01,13.56,"72a454")
	t.b(25,0.008,22,2.54,0.01,14.28,"ebbf80")
	t.b(25,0.008,22,12.98,0.01,2.31,"ebbf80")
	for x in [20.7,29.41]:
		for z in [17,20.34,25.2,27.44]:
			t.tree(x,z,1.22 if z==17 else 0.96)
		t.bench(x,23.72)
	for i in 36:
		var angle := i*TAU/36
		var p := Vector3(25+cos(angle)*2.37,0.26,22+sin(angle)*2.37)
		t.stamp("block",p,Vector3(0.32,0.52,0.49),t.IVORY,-angle)
	t.pole(25,0.21,22,2.28,0.39,"4ab8cb")
	var basin := CylinderShape3D.new()
	basin.height = 0.56
	basin.radius = 2.54
	f.collider(t.root,basin,Vector3(25,0.28,22))
	t.pole(25,1.02,22,0.29,1.44,"ddd6bb")
	t.pole(25,1.64,22,0.91,0.14,t.IVORY)
	for i in 12:
		water.append(f.orb(self,Vector3(25,1.89,22),0.095,"9feef0"))
	for x in [23,27]:
		t.solid(x,1.69,16.63,0.14,3.38,0.14,t.TEAL)
	t.b(25,3.27,16.63,4.76,0.82,0.21,t.TEAL)
	t.label_at(Vector3(25,3.28,16.49),"06   ПАРК",0.52,PI)
	dog.position = Vector3(24,0,25.6)
	dog.sync_to_physics = false
	add_child(dog)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.40,0.60,0.78)
	f.collider(dog,shape,Vector3(0,0.34,0))
	f.orb(dog,Vector3(0,0.41,0),0.26,"c47532").scale = Vector3(0.73,0.83,1.43)
	f.orb(dog,Vector3(0,0.64,-0.34),0.22,"efb860")
	f.orb(dog,Vector3(0,0.58,-0.51),0.115,t.IVORY)
	f.orb(dog,Vector3(0,0.63,-0.61),0.049,t.INK)
	f.orb(dog,Vector3(0,0.55,0.36),0.091,"efb860").scale.y = 1.92
	for side in [-1,1]:
		f.orb(dog,Vector3(side*0.084,0.69,-0.52),0.04,t.INK)
		f.orb(dog,Vector3(side*0.184,0.72,-0.31),0.097,"803728").scale.y = 1.57
		for z in [-0.21,0.16]:
			paws.append(f.tube(dog,Vector3(side*0.11,0.158,z),0.061,0.31,"ac6334"))
	for i in 3:
		f.toy(Vector3(19.8+1.22*i,0.181,26.54),0.39,[t.RED,t.GOLD,t.TEAL][i],"ball")

func laboratory():
	pavilion(-23,-25,10,8,"07   ЛАБОРАТОРИЯ","495699")
	t.solid(-23,0.69,-25.3,3.6,0.09,1.32,"e3b881")
	for side in [-1,1]:
		t.solid(-23+side*1.48,0.33,-25.3,0.19,0.66,1.22,t.INK)
		t.solid(-23+side*3.62,1.04,-28.51,2.48,2.08,0.49,"397d88")
		for j in 6:
			var x: float = -23+side*3.62+(j-2.5)*0.374
			t.pole(x,2.32,-28.51,0.109,0.45,t.FACADES[j])
			t.pole(x,2.58,-28.51,0.071,0.11,"fbdfb5")
	t.solid(-23,1.49,-25.87,1.97,1.33,0.14,"233e56")
	scale_text = t.label_at(Vector3(-23,1.19,-25.78),"0 г",0.23,0,"9ee4bf")
	dial.position = Vector3(-23,1.44,-25.77)
	add_child(dial)
	f.box(dial,Vector3.UP*0.218,Vector3(0.041,0.436,0.025),"ff7954")
	for mark in 13:
		var a := (mark-6)*0.19
		t.b(-23+sin(a)*0.54,1.44+cos(a)*0.54,-25.775,0.024,0.07 if mark%3==0 else 0.04,0.024,t.IVORY)
	t.solid(-23,0.78,-25.28,0.90,0.09,0.78,"496079")
	t.solid(-23,0.845,-25.28,0.87,0.04,0.74,"9ec9ca")
	for k in 3:
		var x: float = [-23.0,-23.87,-22.08][k]
		var sample = f.toy(Vector3(x,0.966 if k==0 else 0.836,-25.24),0.2,[t.RED,t.GOLD,t.TEAL][k],"box")
		sample.mass = [0.15,0.30,0.45][k]
	scale_button.position = Vector3(-22.48,0.81,-24.77)
	add_child(scale_button)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.16,0.14,0.20)
	f.collider(scale_button,shape)
	f.box(scale_button,Vector3.ZERO,shape.size,"ef815a")
	t.label_at(scale_button.position+Vector3.BACK*0.102,"0",0.09)
	t.label_at(Vector3(-23,2.32,-28.87),"m    ·    100 г     200 г     300 г",0.29)
	t.bench(-26.44,-22.84)
	t.bench(-19.64,-22.84)

func measure(robot,down: bool):
	var grams := 0
	for obj in f.get_children():
		if obj is RigidBody3D and not obj.freeze and not robot.holding(obj):
			var p: Vector3 = obj.position
			if absf(p.x+23.0)<0.435 and absf(p.z+25.28)<0.37 and p.y>=0.86 and p.y<1.35 and obj.linear_velocity.length()<0.05:
				grams += roundi(obj.mass*1000)
	if down and not scale_down:
		tare = grams
	scale_down = down
	weighed = grams - tare
	dial.rotation.z = 1.14-clampf(weighed/900.0,0,1)*2.28
	scale_text.text = "%d г" % weighed

func tram_line():
	for side in [-1,1]:
		t.b(-51.68+side*0.66,0.008,0,0.09,0.04,82,"546577")
	for z in range(-40,41):
		t.b(-51.68,0.001,z,1.87,0.017,0.21,"795840")
	for z in [-15,10,34]:
		t.b(-49.25,0.01,z,2.27,0.038,7.61,"d6c8a6")
		t.pole(-48.47,1.14,z+2.03,0.055,2.28,t.INK)
		t.b(-48.47,2.28,z+2.03,0.11,0.85,0.82,t.TEAL)
		t.label_at(Vector3(-48.39,2.28,z+2.03),"T",0.54,PI/2)
	tram.position = Vector3(-51.68,0,34)
	tram.sync_to_physics = false
	add_child(tram)
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.03,2.75,6.4)
	f.collider(tram,shape,Vector3(0,1.45,0))
	f.box(tram,Vector3(0,1.64,0),Vector3(2.04,2.38,6.41),"da5540")
	f.box(tram,Vector3(0,2.94,0),Vector3(2.12,0.25,6.58),t.IVORY)
	f.box(tram,Vector3(0,1.28,0),Vector3(2.09,0.16,6.48),t.GOLD)
	for side in [-1,1]:
		f.box(tram,Vector3(0,2.11,side*3.21),Vector3(1.76,1.08,0.042),t.INK)
		for k in 6:
			f.box(tram,Vector3(side*1.02,2.11,(k-2.5)*1.04),Vector3(0.043,1.08,0.89),t.INK)
		for k in [-1,1]:
			f.orb(tram,Vector3(k*0.76,0.87,side*3.18),0.125,"ffeb97")
			f.tube(tram,Vector3(side*0.69,0.33,k*2.16),0.31,0.20,t.INK).rotation.z = PI/2

func build(town,furniture):
	t = town
	f = furniture
	garage()
	library()
	school()
	workshop()
	park()
	laboratory()
	tram_line()

func advance(robot,dt: float,elapsed: float,driving: bool):
	var tare_down := false
	var push_drawer := false
	var near_drawer := false
	var push_switch := false
	var near_switch := false
	for i in robot.arms.size():
		var arm = robot.arms[i]
		var contact: Object = null if driving else arm.touched
		var p: Vector3 = arm.hand.position
		tare_down = tare_down or contact==scale_button
		push_drawer = push_drawer or contact==drawer
		push_switch = push_switch or contact==school_switch
		near_drawer = near_drawer or absf(p.z-drawer.position.z)<=.99
		near_switch = near_switch or p.distance_to(school_switch.position)<=.38
		if contact==keyboard and not books.is_empty():
			var delta := p-DESK
			var key := clampi(roundi(delta.x/.144+4),0,8)+9*clampi(roundi(1.5-delta.y/.128),0,3)
			if last_key[i]!=key:
				type_key(key)
			last_key[i] = key
		elif absf(p.z-DESK.z)>.17:
			last_key[i] = -1
	measure(robot,tare_down)
	tram.position.z = 34.0*cos(elapsed*.17)
	if push_drawer and not latched:
		drawer_target = .89 if drawer_target<.1 else 0
	latched = near_drawer and (latched or push_drawer)
	drawer_out = move_toward(drawer_out,drawer_target,dt*.68)
	drawer.position.z = 23.79+drawer_out
	if push_switch and not pressed:
		lit = not lit
		school_light.visible = lit
	pressed = near_switch and (pressed or push_switch)
	var a := elapsed*0.27
	dog.position = Vector3(25+3.64*sin(a),0,22+3.62*cos(a))
	dog.rotation.y = a-PI/2
	for i in paws.size():
		paws[i].rotation.x = sin(elapsed*9.2)*(0.46 if i in [0,3] else -0.46)
	for i in water.size():
		var phase := fmod(elapsed*1.28+i*0.31,1.0)
		var r := phase*1.81
		water[i].position = Vector3(25+cos(i*2.4)*r,1.72+4.2*phase-5.47*phase*phase,22+sin(i*2.4)*r)

func mix(pcm: PackedByteArray,p: Vector3):
	if cursor<0 or cursor>=narration.size():
		return
	var gain := 1.0/(1.0+p.distance_squared_to(DESK))
	for i in range(0,pcm.size(),2):
		var sample := pcm.decode_s16(i) + gain*narration.decode_s16(cursor)
		pcm.encode_s16(i,clampi(roundi(sample),-32768,32767))
		cursor += 2
		if cursor >= narration.size():
			cursor = -1
			break

