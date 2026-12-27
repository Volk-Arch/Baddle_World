extends Node3D
## Everything here belongs to the world, never to the sensor protocol.
var finishes := {}

func material(paint: String) -> StandardMaterial3D:
	if not finishes.has(paint):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color.from_string(paint, Color.WHITE)
		m.roughness = 0.73
		finishes[paint] = m
	return finishes[paint]

func mesh(parent: Node3D, geometry: Mesh, p: Vector3, paint: String) -> MeshInstance3D:
	var v := MeshInstance3D.new()
	v.mesh = geometry
	v.material_override = material(paint)
	v.position = p
	parent.add_child(v)
	return v

func box(parent: Node3D, p: Vector3, size: Vector3, paint: String) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(parent, b, p, paint)

func orb(parent: Node3D, p: Vector3, r: float, paint: String) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 32
	s.rings = 16
	return mesh(parent, s, p, paint)

func tube(parent: Node3D, p: Vector3, r: float, h: float, paint: String, taper := 1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r * taper
	c.bottom_radius = r
	c.height = h
	return mesh(parent, c, p, paint)

func collider(parent: CollisionObject3D, shape: Shape3D, p := Vector3.ZERO):
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = p
	parent.add_child(c)

func solid(p: Vector3, size: Vector3, paint: String):
	var fixed := StaticBody3D.new()
	add_child(fixed)
	fixed.position = p
	var b := BoxShape3D.new()
	b.size = size
	collider(fixed, b)
	box(fixed, Vector3.ZERO, size, paint)

func toy(p: Vector3, size: float, paint: String, kind: String, striped := true):
	var body := RigidBody3D.new()
	body.set_meta("sound_material", {"ball":"rubber", "cylinder":"metal"}.get(kind,"wood"))
	body.set_meta("toy_kind",kind)
	body.position = p
	body.mass = 0.18
	body.continuous_cd = true
	body.physics_material_override = PhysicsMaterial.new()
	body.physics_material_override.friction = 0.7
	add_child(body)
	match kind:
		"ball":
			var s := SphereShape3D.new()
			s.radius = size / 2
			body.physics_material_override.bounce = 0.5
			collider(body, s)
			orb(body, Vector3.ZERO, s.radius, paint)
			if striped:
				var stripe := tube(body, Vector3.ZERO, s.radius * 1.003, 0.014, "fff0cb")
				stripe.rotation.z = 0.45
		"cylinder":
			var c := CylinderShape3D.new()
			c.radius = size / 2
			c.height = size * 1.4
			collider(body, c)
			tube(body, Vector3.ZERO, c.radius, c.height, paint)
			tube(body, Vector3.UP * 0.053, c.radius + 0.001, 0.016, "ffebbd")
		_:
			var b := BoxShape3D.new()
			b.size = Vector3.ONE * size
			collider(body, b)
			box(body, Vector3.ZERO, b.size, paint)
			for axis in [Vector3.BACK, Vector3.UP, Vector3.RIGHT]:
				var dot := tube(body, axis * (size / 2 + 0.0005), size * 0.21, 0.001, "fff4d3")
				if axis == Vector3.BACK:
					dot.rotation.x = PI / 2
				elif axis == Vector3.RIGHT:
					dot.rotation.z = PI / 2
	return body

func plant(p: Vector3, k: float):
	var pot := Node3D.new()
	add_child(pot)
	pot.position = p
	pot.scale *= k
	tube(pot, Vector3(0,0.18,0), 0.17, 0.36, "bc6046", 1.28)
	tube(pot, Vector3(0,0.35,0), 0.235, 0.06, "e48354")
	tube(pot, Vector3(0,0.385,0), 0.206, 0.012, "604037")
	for i in 12:
		var angle := i * 2.4
		var root := Node3D.new()
		pot.add_child(root)
		root.rotation.y = angle
		var leaf := orb(root, Vector3(0.17,0.56 + 0.065 * (i % 4),0), 0.14, ["367462","42885c","669c61","96b858"][i%4])
		leaf.scale = Vector3(0.42,2.42,0.72)
		leaf.rotation.z = -0.98 + i % 4 * 0.26

func shelves():
	for h in [0.16, 0.71, 1.26, 1.81]:
		solid(Vector3(-1.82,h,-2.63),Vector3(1.64,0.07,0.5),"b8784b")
	for x in [-2.60,-1.04]:
		solid(Vector3(x,0.94,-2.63),Vector3(0.075,1.88,0.5),"d6a16d")
	for i in 20:
		var h := 0.28 + 0.03 * (i * 7 % 5)
		var x := -2.46 + (i % 10) * 0.102 + (0.39 if i >= 10 else 0.0)
		var y := 0.195 + (0.55 if i >= 10 else 0.0)
		box(self, Vector3(x,y+h/2,-2.57),Vector3(0.094,h,0.26),["337887","ebba4c","e07352","ffedce","406067"][i%5])
		box(self, Vector3(x,y+h*0.72,-2.437),Vector3(0.061,0.019,0.01),"fff1c7")
	for x in [-2.31, -1.66]:
		box(self, Vector3(x,1.48,-2.62),Vector3(0.48,0.35,0.38),"f9d7a2")
		box(self, Vector3(x,1.5,-2.42),Vector3(0.16,0.05,0.02),"785139")
	plant(Vector3(-2.04,1.845,-2.6),0.8)

func window():
	# Recessed window and three panes. The wall remains solid.
	box(self, Vector3(1.51,1.95,-2.917),Vector3(2.44,1.99,0.07),"a7def0")
	for i in 7:
		var x := 0.5 + i * 0.31
		var hill := orb(self,Vector3(x,1.43 + sin(i*1.3)*0.18,-2.853),0.31,"79b8b2" if i%2 else "7eb6a2")
		hill.scale = Vector3(1.3,1.3,0.08)
	box(self,Vector3(1.51,1.21,-2.82),Vector3(2.45,0.5,0.05),"8cb994")
	for x in [0.26,1.09,1.92,2.75]:
		box(self,Vector3(x,1.97,-2.77),Vector3(0.078,2.02,0.12),"fff6dd")
	for y in [0.98,2.43,2.96]:
		box(self,Vector3(1.51,y,-2.76),Vector3(2.55,0.075,0.14),"fff6dd")
	solid(Vector3(1.50,0.91,-2.71),Vector3(2.76,0.09,0.42),"d49661")
	plant(Vector3(2.19,0.96,-2.64),0.59)

func build():
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("b7dadd")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fff6ed")
	env.environment.ambient_light_energy = 0.51
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54,-38,0)
	sun.light_color = Color("fff1d7")
	sun.light_energy = 0.44
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 12
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-22,145,0)
	fill.light_color = Color("dceeff")
	fill.light_energy = 0.28
	add_child(fill)
	solid(Vector3(0,-0.085,0),Vector3(7,0.16,6),"97694d")
	for i in 24:
		box(self,Vector3(0,-0.01,i*0.25-2.875),Vector3(7,0.02,0.244),["d89c65","d49a66","e0ad78","dda774","dca36c"][i%5])
	solid(Vector3(0,1.75,-3),Vector3(7,3.5,0.10),"569c99")
	box(self,Vector3(0,0.1,-2.93),Vector3(7,0.2,0.1),"fff1da")
	for side in [-1,1]:
		solid(Vector3(side*2.24,1.75,3),Vector3(2.52,3.5,0.10),"fae7c3")
		box(self,Vector3(side*2.24,0.1,2.93),Vector3(2.52,0.2,0.1),"fff1da")
	solid(Vector3(0,3,3),Vector3(2,1,0.1),"fae7c3")
	for x in [-3.5,3.5]:
		solid(Vector3(x,1.75,0),Vector3(0.10,3.5,6),"ffebcf")
		box(self,Vector3(x*0.98,0.1,0),Vector3(0.08,0.2,6),"e2bb87")
	shelves()
	window()
	plant(Vector3(-2.83,0,-1.48),1.45)
	plant(Vector3(2.84,0,1.78),1.2)
	# Framed print on the side wall.
	box(self,Vector3(-3.39,1.84,0.22),Vector3(0.10,1.74,1.42),"ac6941")
	box(self,Vector3(-3.32,1.84,0.22),Vector3(0.05,1.63,1.31),"fff2cd")
	for i in 4:
		var disc := tube(self,Vector3(-3.29+i*0.009,2.19-i*0.24,0.08+i*0.1),0.32,0.012,["eeb546","e17543","3c8c85","27445b"][i])
		disc.rotation.z = PI/2
	box(self,Vector3(0,0.002,0.25),Vector3(3.82,0.004,3.24),"36586a")
	for z in [-1.25,-1.18,1.68,1.75]:
		box(self,Vector3(0,0.005,z),Vector3(3.8,0.002,0.025),"f4ba64")
	# Workbench, top at 0.76 m.
	for x in [-0.86,0.86]:
		for z in [-0.44,0.44]:
			solid(Vector3(x,0.34,z),Vector3(0.112,0.68,0.112),"aa603c")
	solid(Vector3(0,0.71,0),Vector3(2.04,0.10,1.18),"edb474")
	box(self,Vector3(0,0.761,0),Vector3(1.84,0.002,1.02),"83b4a1")
	toy(Vector3(0.15,0.85,0.078),0.174,"e74933","box")
	toy(Vector3(-0.26,0.88,0.17),0.226,"ffa51c","ball")
	toy(Vector3(0.55,0.88,-0.081),0.164,"268aca","cylinder")
	toy(Vector3(-0.56,0.84,-0.22),0.15,"9168c3","box")
	toy(Vector3(-0.06,0.86,-0.31),0.186,"19a68f","ball")
	toy(Vector3(-1.69,0.19,-0.83),0.35,"e76648","ball")
	toy(Vector3(1.61,0.16,0.63),0.31,"3989ca","box")
