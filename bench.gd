extends Node3D
## A service laptop with four removable trainer cartridges. No scripted pick-up or release.
## The square stickers are ordinary textured quads, visible in the observer's pixels.
const Z := 23.748
const SURFACE := 1.142
const TINT := ["2ab2a5","3872c2","d87941","865699"]
const NAMES := ["RAM","SSD","COOL","CELL"]
# Printable 4x4 IDs 1 to 4, black border and a one-cell white quiet zone.
const INK := ["0000111110011010","0011001100101101","1001100101000110","0101010010011110"]
var parts: Array[RigidBody3D] = []
var f
var t
var slots := []
var indicators := []

func tag(part, number: int):
	var bits: String = INK[number]
	var source := Image.create(128,128,false,Image.FORMAT_RGB8)
	source.fill(Color.WHITE)
	source.fill_rect(Rect2i(16,16,96,96),Color.BLACK)
	for row in 4:
		for col in 4:
			if bits[row*4+col] == "1":
				source.fill_rect(Rect2i((col+2)*16,(row+2)*16,16,16),Color.WHITE)
	var finish := StandardMaterial3D.new()
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.albedo_texture = ImageTexture.create_from_image(source)
	finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var face := QuadMesh.new()
	face.size = Vector2(0.139,0.139)
	var label = f.mesh(part,face,Vector3(0,0.045,0),"ffffff")
	label.rotation.x = -PI/2
	label.material_override = finish

func cartridge(k: int,p: Vector3):
	var part := RigidBody3D.new()
	part.set_meta("sound_material","metal")
	part.mass = 0.13
	part.lock_rotation = true
	part.continuous_cd = true
	part.position = p + Vector3.UP*0.044
	part.physics_material_override = PhysicsMaterial.new()
	part.physics_material_override.friction = 0.85
	add_child(part)
	parts.append(part)
	slots.append(p)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.278,0.084,0.226)
	f.collider(part,shape)
	f.box(part,Vector3.ZERO,shape.size,TINT[k])
	f.box(part,Vector3(0,-0.011,0.115),Vector3(0.194,0.034,0.008),"182535")
	for side in [-1,1]:
		for j in 6:
			f.box(part,Vector3(side*0.104,0.042,-0.066+j*0.026),Vector3(0.040,0.005,0.014),
				"fcd176" if (k+j)%3==0 else "1a3349")
		for a in [-1,1]:
			f.tube(part,Vector3(0.117*side,0.043,0.093*a),0.008,0.002,"f4e4be")
		for n in 6:
			f.box(part,Vector3(side*(0.019+n*0.016),0.043,-0.093),Vector3(0.009,0.003,0.021),"f7c569")
	var text = t.label_at(Vector3.ZERO,NAMES[k],0.031)
	text.reparent(part,false)
	text.position = Vector3(0,0.045,0.091)
	text.rotation.x = -PI/2
	tag(part,k)

func build(furniture,town):
	f = furniture
	t = town
	f.solid(Vector3(2,1.109,Z),Vector3(1.88,0.022,0.87),"213746")
	f.solid(Vector3(2,1.131,Z),Vector3(0.749,0.022,0.63),"3f5a71")
	f.solid(Vector3(2,1.412,Z-0.351),Vector3(0.745,0.547,0.035),"202f3d")
	f.box(self,Vector3(2,1.417,Z-0.33),Vector3(0.695,0.468,0.009),"0a2432")
	t.label_at(Vector3(2,1.542,Z-0.32),"B   /   MOD   04",0.058,0,"97e3cb")
	for s in [-1,1]:
		f.solid(Vector3(2+s*0.575,1.128,Z),Vector3(0.341,0.016,0.622),"142838")
		for pos in [-1,1]:
			f.box(self,Vector3(2+s*0.575,1.137,Z+pos*0.143),Vector3(0.302,0.002,0.245),"354957")
			f.box(self,Vector3(2+s*0.575,1.139,Z+pos*0.143),Vector3(0.288,0.002,0.233),"152d40")
		for i in 10:
			f.box(self,Vector3(2+0.826*s,1.122,Z+(i-4.5)*0.065),Vector3(0.053 if i%3==0 else 0.026,0.002,0.005),"89abb7")
		f.tube(self,Vector3(2+0.27*s,1.161,Z-0.319),0.029,0.128,"a8c2d1").rotation.z = PI/2
	for i in 4:
		var p := Vector3(2+(-0.168 if i%2==0 else 0.168),SURFACE,Z+(-0.143 if i<2 else 0.143))
		f.box(self,p+Vector3.UP*0.001,Vector3(0.292,0.002,0.239),"142536")
		for j in 7:
			f.box(self,p+Vector3((j-3)*0.023,0.003,-0.053),Vector3(0.012,0.002,0.043),"daa453")
		var plate = t.label_at(p+Vector3(0,0.004,0.025),NAMES[i],0.037)
		plate.rotation.x = -PI/2
		var led = f.box(self,Vector3(1.775+0.15*i,1.406,Z-0.321),Vector3(0.121,0.088,0.004),TINT[i])
		indicators.append(led)
		t.label_at(Vector3(1.775+0.15*i,1.307,Z-0.318),NAMES[i],0.035)
		cartridge(i,p)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(2,2.37,24.18)
	lamp.light_energy = 0.61
	lamp.light_color = Color("e6faff")
	lamp.omni_range = 2.4
	add_child(lamp)

func advance():
	for i in parts.size():
		# LED on the service display indicates the presence of a module in this connector.
		var occupied := false
		for part in parts:
			if part.position.distance_to(slots[i]+Vector3.UP*0.044) < 0.057:
				occupied = true
		indicators[i].visible = occupied
