extends Node3D
## Town plan in metres. Geometry, fixtures and lighting stay on the simulator side.
const ASPHALT = "414e62"
const GOLD = "f6bd52"
const IVORY = "fff0cd"
const INK = "233d54"
const TEAL = "247c82"
const RED = "ce5345"
const ROOFS = 2
const FACADES = ["de8871","88b8ae","efbe76","83a7bc","f1d1aa","c48069","96a890"]
var group := {}
var root := StaticBody3D.new()
var signs: Array[Label3D] = []
var glazing: StandardMaterial3D
var rng := RandomNumberGenerator.new()
var streetlights: Array[OmniLight3D] = []
var f
var env: Environment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var sky := ProceduralSkyMaterial.new()
var door := AnimatableBody3D.new()
var open := 0.0
var light_level := 1.0
var clock := 0.0
const DAY := 1200.0

func stamp(kind: String, p: Vector3, size: Vector3, paint: String, rot := 0.0, tilt := 0.0):
	if not group.has(kind):
		group[kind] = []
	var basis3 := Basis.from_euler(Vector3(tilt,rot,0)).scaled_local(size)
	group[kind].append([Transform3D(basis3,p),Color.from_string(paint,Color.WHITE)])

func b(x: float,y: float,z: float,w: float,h: float,d: float,paint: String,rot := 0.0):
	stamp("block",Vector3(x,y,z),Vector3(w,h,d),paint,rot)

func roof(p: Vector3, size: Vector3, paint: String):
	stamp("roof",p,size,paint)

func pole(x: float,y: float,z: float,r: float,h: float,paint: String):
	stamp("pole",Vector3(x,y,z),Vector3(r*2,h,r*2),paint)

func roundel(x: float,y: float,z: float,w: float,h: float,d: float,paint: String):
	stamp("round",Vector3(x,y,z),Vector3(w,h,d),paint)

func barrier(p: Vector3, size: Vector3):
	var shape := BoxShape3D.new()
	shape.size = size
	f.collider(root,shape,p)

func solid(x: float,y: float,z: float,w: float,h: float,d: float,paint: String):
	b(x,y,z,w,h,d,paint)
	barrier(Vector3(x,y,z),Vector3(w,h,d))

func label_at(p: Vector3, message: String, height: float, yaw := 0.0, paint := "fff1ca"):
	var label := Label3D.new()
	label.text = message
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = height/64.0
	label.position = p
	label.rotation.y = yaw
	label.modulate = Color.from_string(paint,Color.WHITE)
	label.double_sided = false
	label.visibility_range_end = 55
	add_child(label)
	signs.append(label)
	return label

func bake():
	for kind in group:
		var geo: PrimitiveMesh
		if kind in ["block","roof","light","glass"]:
			geo = BoxMesh.new()
		elif kind == "round":
			var s := SphereMesh.new()
			s.radial_segments = 12
			s.rings = 7
			geo = s
		else:
			var c := CylinderMesh.new()
			c.radial_segments = 12
			c.height = 1
			if kind == "cone":
				c.top_radius = 0
			geo = c
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.roughness = 0.9
		if kind == "light":
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		elif kind == "glass":
			glazing = mat
			mat.emission_enabled = true
			mat.emission = Color("ffb761")
			mat.emission_energy_multiplier = 0
		geo.material = mat
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = geo
		batch.instance_count = group[kind].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,group[kind][i][0])
			batch.set_instance_color(i,group[kind][i][1])
		var holder := MultiMeshInstance3D.new()
		holder.multimesh = batch
		if kind == "roof":
			holder.layers = ROOFS
			holder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(holder)
	group.clear()

func tree(x: float,z: float,k := 1.0):
	var tone: String = ["317462","528b53","70a14e","367e61","92b054"][rng.randi_range(0,4)]
	pole(x,1.0*k,z,0.115*k,2.0*k,"83533b")
	barrier(Vector3(x,1.04*k,z),Vector3(0.23,2.08,0.23)*k)
	if rng.randf() > 0.42:
		roundel(x,2.38*k,z,1.96*k,2.64*k,1.88*k,tone)
		roundel(x+0.59*k,2.05*k,z-0.27*k,1.16*k,1.5*k,1.33*k,"72a659")
		roundel(x-0.67*k,1.86*k,z,1.25*k,1.23*k,1.3*k,"408368")
	else:
		for i in 3:
			var w := (2.05 - i*0.44)*k
			stamp("cone",Vector3(x,(1.84+i*0.73)*k,z),Vector3(w,2.12*k,w),tone if i != 1 else "31796a")

func bench(x: float,z: float):
	for i in 4:
		b(x,0.45,z-0.18+i*0.12,1.86,0.07,0.106,"b16c42")
	for i in 2:
		b(x,0.69+i*0.16,z-0.23,1.86,0.126,0.06,"c58141")
	for dx in [-0.70,0.70]:
		b(x+dx,0.22,z,0.09,0.44,0.42,INK)
		b(x+dx,0.52,z-0.28,0.09,0.82,0.06,INK)
	barrier(Vector3(x,0.38,z),Vector3(1.86,0.76,0.53))

func lamp(x: float,z: float,lit := false):
	pole(x,1.76,z,0.062,3.52,INK)
	barrier(Vector3(x,1.6,z),Vector3(0.16,3.2,0.16))
	pole(x,0.20,z,0.15,0.40,INK)
	b(x,3.72,z,0.5,0.10,0.50,INK)
	stamp("light",Vector3(x,3.5,z),Vector3(0.32,0.34,0.32),"ffe0a5")
	if lit:
		var light := OmniLight3D.new()
		add_child(light)
		light.position = Vector3(x,3.12,z)
		light.light_color = Color("ffd692")
		light.omni_range = 8
		streetlights.append(light)

func building(x: float,z: float,w: float,d: float,floors: int,style: int):
	var h := 2.95*floors + 0.4
	var paint: String = FACADES[style%FACADES.size()]
	var trim: String = [TEAL,RED,"28485d","e59838"][style%4]
	solid(x,h/2,z,w,h,d,paint)
	b(x,h,z,w+0.38,0.34,d+0.38,IVORY)
	b(x,h+0.24,z,w+0.12,0.24,d+0.12,trim)
	b(x+0.9,h+0.64,z-0.7,2.7,0.7,1.69,"839296")
	b(x+0.9,h+1.05,z-0.7,2.9,0.14,1.86,INK)
	for level in floors:
		var y := level*2.95+1.74
		b(x,y+1.2,z,w+0.12,0.13,d+0.12,IVORY)
		for side in [-1,1]:
			var face: float = z+side*d/2.0
			for j in 3:
				var px := x + (j-1)*w*0.306
				var window_w := w*0.212
				if j==1 and level==0:
					b(px,1.17,face,1.46,2.34,0.21,trim)
					b(px,1.49,face+0.12*side,1.08,1.06,0.06,INK)
					continue
				b(px,y,face,window_w+0.16,1.76,0.17,IVORY)
				var glass: String = ["34566c","427187","528096","456a7d"][(style+j+level)%4]
				var pane := "glass" if (j*11+level*3+style)%5<2 else "block"
				stamp(pane,Vector3(px,y,face+0.10*side),Vector3(window_w,1.55,0.09),glass)
				b(px,y,face+0.15*side,0.065,1.6,0.06,IVORY)
				b(px,y-0.86,face+0.15*side,window_w+0.35,0.105,0.35,IVORY)
				if (level+j+style)%4==0:
					b(px,y-0.72,face+0.22*side,window_w,0.24,0.28,"984f38")
					roundel(px,y-0.50,face+0.26*side,window_w,0.39,0.35,"568946")
			for q in [-1,1]:
				b(x+side*w*0.5,y,z+q*d*0.23,0.14,1.5,1.60,INK)
				b(x+side*w*0.5,y-0.81,z+q*d*0.23,0.31,0.14,1.76,IVORY)
		for col in 11:
			var zz := (col - 5)*w/11.0
			if level == 0:
				for side in [-1,1]:
					stamp("block",Vector3(x+zz,2.61,z+side*(d/2+0.49)),Vector3(w/11,0.12,1.06),trim if col%2==0 else IVORY,0,0.24*side)

func roads():
	root.set_meta("sound_material","stone")
	# Four north/south streets and three east/west streets around six blocks.
	solid(0,-0.17,0,114,0.30,88,"759361")
	for sx in [-1,1]:
		solid(56*sx,0.54,0,0.26,1.08,86,TEAL)
		solid(0,0.54,43*sx,112,1.08,0.26,TEAL)
	for z in [-15,10,34]:
		var length := 69.0 if z==-15 else 97.0
		var cx := -14.0 if z==-15 else 0.0
		b(cx,-0.017,z,length,0.011,7.0,ASPHALT)
		for side in [-1,1]:
			b(cx,-0.013,z+side*3.99,length,0.012,1.0,"a8a495")
			b(cx,-0.008,z+side*3.33,length,0.009,0.068,IVORY)
		for x in range(-47,49,3):
			if (z == -15 and x>18) or abs(x+35)<4 or abs(x+11)<4 or abs(x-14)<4 or abs(x-37)<4:
				continue
			b(x,-0.009,z,1.63,0.009,0.095,GOLD)
	for x in [-35,-11,14,37]:
		var length := 33.0 if x==37 else 77.0
		var cz := 22.0 if x==37 else 0.0
		b(x,-0.011,cz,7,0.016,length,ASPHALT)
		for z in range(-38,39):
			if (x==37 and z<6) or abs(z+15)<5 or abs(z-10)<5 or abs(z-34)<5:
				continue
			for side in [-1,1]:
				b(x+side*4.0,-0.012,z,1,0.018,0.986,"b1afa1")
				b(x+side*3.33,-0.003,z,0.068,0.006,1.0,IVORY)
			if z%3 == 0:
				b(x,0,z,0.095,0.006,1.55,GOLD)
		for z in [-15,10,34]:
			if x==37 and z==-15:
				continue
			for side in [-1,1]:
				for k in 9:
					b(x+side*4.1,0.003,z-2.83+k*0.71,1.03,0.008,0.36,"f0ecd7")
			lamp(x+4.8,z+4.9,z==10)
	for x in [-46,-41,-29,-18,-5,8,20,31,45]:
		lamp(x,5.18,x in [-5,20])
		lamp(x,14.72)
	for x in [-43,-28,-16,-6,10,20,29,45]:
		tree(x,4.70,1.05)
		tree(x,15.12,0.94)
		tree(x,28.90,1.2)
		tree(x,39.18,1.1)

func plaza():
	# Stops, hedges and flower boxes leave a walking lane by the road.
	for px in [-28.6,-17.6,-5.1,10.45]:
		for pz in [2.96,17.81]:
			solid(px,0.21,pz,1.79,0.42,0.62,"ac5139")
			b(px,0.42,pz,1.85,0.08,0.68,"efad68")
			for j in 5:
				var x: float = px+0.34*(j-2)
				roundel(x,0.51,pz,0.55,0.49,0.56,"408365" if j%2==0 else "77a757")
				roundel(x,0.74,pz,0.14,0.18,0.14,"ff9d3e" if j%2==0 else "ff8672")
	for x in [-24.0,0.0,23.0]:
		bench(x,15.43)
		for side in [-1,1]:
			solid(x+side*1.53,1.18,15.01,0.14,2.36,0.14,INK)
		b(x,2.38,15.26,3.48,0.15,1.37,TEAL)
		b(x,2.25,14.58,3.5,0.31,0.13,RED)
		label_at(Vector3(x,2.27,14.50),"B   /   01",0.24,PI)
	for x in [-26,-20,-3,5]:
		tree(x,28.67,1.26)
		tree(x,-4.04,0.95)
	for z in [-1.5,1.2]:
		tree(-15.87,z,0.91)
		tree(-6.47,z,0.87)
	for i in 4:
		b(-5.71+0.67*i,-0.002,0.25,0.56,0.012,0.9,"baad96")

func circuit():
	# Dedicated east circuit, with open access via the pit lane from the west.
	b(36,-0.012,-21,34,0.012,38,"80aa6a")
	b(22,-0.004,-15,12,0.014,5.8,ASPHALT)
	for i in 112:
		var a := TAU*i/112.0
		var p := Vector3(36+12*cos(a),0,-21+15*sin(a))
		var tangent := Vector3(-12*sin(a),0,15*cos(a)).normalized()
		var yaw := atan2(tangent.x,tangent.z)
		var normal := Vector3(tangent.z,0,-tangent.x)
		stamp("block",p,Vector3(6.26,0.018,1.08),ASPHALT,yaw)
		if i%4 < 2:
			stamp("block",p+Vector3.UP*0.013,Vector3(0.085,0.008,0.87),IVORY,yaw)
		for side in [-1,1]:
			if side==1 and p.x<28 and abs(p.z+15)<4.7:
				continue
			stamp("block",p+normal*3.16*side+Vector3.UP*0.02,Vector3(0.38,0.045,0.91),RED if i%2 else IVORY,yaw)
	for k in 12:
		for j in 2:
			b(33.24+k*0.5,0.022,-6.25+j*0.5,0.50,0.018,0.50,IVORY if (j+k)%2 else INK)
	for z in [-9.59,-2.41]:
		solid(36,2.16,z,0.3,4.32,0.3,INK)
		b(36,1.28,z,0.34,1,0.34,GOLD)
	b(36,4.26,-6,0.39,1.16,7.7,INK)
	label_at(Vector3(35.78,4.29,-6),"01   /   АВТОДРОМ",0.62,-PI/2)
	label_at(Vector3(36.22,4.29,-6),"START   /   01",0.63,PI/2)
	for j in 6:
		b(36,0.16+j*0.29,-12.76-j*0.62,8,0.32+j*0.58,0.72,"6a8289")
		for i in 10:
			b(32.52+0.77*i,0.43+j*0.58,-12.74-j*0.62,0.66,0.18,0.55,RED if i%3==0 else GOLD)
	barrier(Vector3(36,1.7,-14.3),Vector3(8,3.4,3.8))
	for z in [-29,-23,-16]:
		tree(40,z,1.1)
		tree(31,z,0.87)
	for k in 6:
		var x := 32.0 + k * 1.63
		pole(x,2.34,-16.84,0.034,4.68,INK)
		b(x+0.42,4.25,-16.84,0.82,0.48,0.07,RED if k%2 else IVORY)

func neighbourhood():
	for x in [-47,-27,-19,-4,5]:
		for z in [-33,-23]:
			if z==-23 and x in [-27,-19]:
				continue
			building(x,z,6.4,6.2,rng.randi_range(2,5),rng.randi_range(0,10))
		if x not in [-27,-19]:
			tree(x+1.3,-19.88,1.2)
	for x in [-46,46]:
		for z in [0,21]:
			building(x,z,7.86,8.92,3 if x<0 else 4,rng.randi_range(1,6))
	for x in [-31,-17,-6,6,21,32]:
		building(x,40.78,5.81,3.62,2+(abs(x)%4),abs(x))
	for x in [-27,-18,-5,7]:
		building(x,-7.86,6.35,4.25,2+(abs(x)%2),abs(x))
	for x in range(-70,71,9):
		var h := rng.randf_range(9,29)
		for z in [-58,58]:
			var tone: String = ["6c98aa","73a3b8","85a9b1"][rng.randi_range(0,2)]
			b(x,h/2,z,8.6,h,7.9,tone)
			for j in range(3,int(h),3):
				b(x,j,z,8.68,0.5,8.09,"abc8cb")
		roundel(x,0,-83,29,35+rng.randf()*30,26,"7ba4ab")
	for z in range(-44,45,6):
		for side in [-1,1]:
			tree(side*53.94,z,1.49)
			roundel(side*83,0,z,41,28+rng.randf()*30,29,"7aa7a5")
	for i in 16:
		var x := rng.randf_range(-89,89)
		var z := rng.randf_range(-93,93)
		for j in 4:
			roundel(x+j*3.7,30+sin(float(j))*1.8,z,11,5+sin(j*1.2)*3,7,"fffcf4")

func home():
	roof(Vector3(0,3.56,0),Vector3(7.43,0.2,6.51),INK)
	b(0,3.14,3.08,7.22,0.76,0.22,TEAL)
	label_at(Vector3(0,3.12,3.22),"01   •   ДОМ",0.47)
	b(0,2.62,3.48,3.12,0.14,1.22,GOLD)
	for side in [-1,1]:
		b(side*2.24,1.55,3.06,1.70,1.61,0.10,IVORY)
		b(side*2.24,1.55,3.12,1.49,1.39,0.06,"568899")
		b(side*2.24,1.55,3.16,0.08,1.42,0.055,IVORY)
	b(0,-0.009,4.65,2.45,0.01,3.35,"d4c6ac")
	door.position = Vector3(0,1.24,3.01)
	door.set_meta("sound_material","metal")
	door.sync_to_physics = false
	add_child(door)
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.94,2.48,0.09)
	f.collider(door,shape)
	f.box(door,Vector3.ZERO,shape.size,"247378")
	f.box(door,Vector3(0,0.41,0),Vector3(1.56,1.07,0.11),"9ccccc")
	f.box(door,Vector3(-0.72,-0.22,0),Vector3(0.09,0.33,0.15),GOLD)

func build(furniture):
	f = furniture
	add_child(root)
	rng.seed = 81
	for child in f.get_children():
		if child is WorldEnvironment:
			env = child.environment
		if child is DirectionalLight3D:
			if child.shadow_enabled:
				sun = child
			else:
				fill = child
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.fog_enabled = true
	env.fog_density = 0.0026
	env.fog_light_color = Color("b7d8e5")
	sun.directional_shadow_max_distance = 62
	roads()
	neighbourhood()
	plaza()
	circuit()
	home()

func animate(p: Vector3,elapsed: float,dt: float):
	var near := absf(p.z-3.0) < 1.48 and absf(p.x)<1.49
	open = move_toward(open,1.0 if near else 0.0,dt*1.86)
	door.position.x = open*2.03
	clock = fmod(10.0+elapsed*24.0/DAY,24.0)
	var v := smoothstep(-0.24,0.57,sin((clock-6.0)*TAU/24.0))
	if absf(light_level-v) < 0.002 and elapsed>0.15:
		return
	light_level = v
	var dusk := 1.0-absf(2*v-1)
	sun.light_energy = v*0.39
	sun.light_color = Color("fff6e6").lerp(Color("ff955c"),dusk)
	fill.light_energy = 0.09+v*0.14
	env.ambient_light_energy = 0.24+v*0.24
	env.ambient_light_color = Color("91adf7").lerp(Color("fff8f4"),v)
	env.fog_light_color = Color("27405f").lerp(Color("b7d8e5"),v)
	sky.sky_top_color = Color("101639").lerp(Color("388bd3"),v)
	sky.sky_horizon_color = Color("344575").lerp(Color("d3edff"),v).lerp(Color("ffbb93"),dusk)
	sky.ground_horizon_color = sky.sky_horizon_color
	for light in streetlights:
		light.light_energy = 2.1*(1.0-v)
	if glazing:
		glazing.emission_energy_multiplier = 0.91*(1.0-v)

