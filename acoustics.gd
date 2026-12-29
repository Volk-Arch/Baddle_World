extends RefCounted
## Passive acoustics. Read Jolt contacts after each physics step, never alter
## impulses or send contact names to the controller. Only the next PCM tick hears them.
const RATE := 22050.
const TAP_SAMPLES := 900
const TEXTURE_SIZE := 16384
# Dominant resonance (Hz), decay time (s), microtexture (samples per metre).
const MATERIAL := {
	"rubber": Vector3(143., .006, 910.),
	"wood": Vector3(438., .008, 3400.),
	"metal": Vector3(1270., .044, 5200.),
	"stone": Vector3(313., .007, 6800.)
}
var touch := [false,false]
var bump := false
var bodies: Array = []
var guides: Array = []
var previous := []
var responses := {}
var texture := PackedFloat32Array()
var pulses := []
var tracks := {}
var ground_space: PhysicsDirectSpaceState3D

func build(props: Array, sliding: Array = []):
	bodies = props
	guides = sliding
	previous.clear()
	for slider in guides:
		var p: Vector3 = slider.global_position
		previous.append([p.x,p.y,p.z])
	for part in bodies:
		part.max_contacts_reported = maxi(part.max_contacts_reported, 6)
	# Precompute damped modes once. A material resonates with the same modes
	# under a tap and under an impact. Surface roughness excites them differently.
	var noise := RandomNumberGenerator.new()
	noise.seed = 842
	texture.resize(TEXTURE_SIZE)
	for i in TEXTURE_SIZE:
		texture[i] = noise.randf_range(-1., 1.)
	for key in MATERIAL:
		var material: Vector3 = MATERIAL[key]
		var samples := PackedFloat32Array()
		samples.resize(maxi(TAP_SAMPLES, roundi(RATE * 5. * material.y)))
		for i in samples.size():
			var t := i / RATE
			var angle := TAU * material.x * t
			var mode := sin(angle) + 0.48 * sin(2.69 * angle) + 0.27 * sin(4.13 * angle)
			samples[i] = mode * exp(-t / material.y) + texture[i] * exp(-t / .002)
		responses[key] = samples

func material_of(body) -> String:
	if body:
		var key: String = body.get_meta("sound_material", "wood")
		if MATERIAL.has(key):
			return key
	return "wood"

func floor_material(p: Vector3) -> String:
	if ground_space:
		var ray := PhysicsRayQueryParameters3D.create(p + .12 * Vector3.UP, p - .3 * Vector3.UP)
		ray.hit_from_inside = false
		var hit := ground_space.intersect_ray(ray)
		return material_of(hit.get("collider"))
	return "wood"

func strike(p: Vector3, key: String, amplitude: float):
	if amplitude <= 0.:
		return
	pulses.append({"at":[p.x,p.y,p.z], "material":key, "gain":minf(amplitude, 14000.), "age":0})

func footfall(position: Vector3, speed: float):
	strike(position, floor_material(position), 3200. * absf(speed))

func tap(position: Vector3, material: String, impulse: float):
	# Momentum transferred by a kinematic palm, in N·s.
	strike(position, material if MATERIAL.has(material) else "wood", 56000. * impulse)

func rub(id: String, p: Vector3, key: String, slip: float, rolling: float, load_ratio: float):
	# Travel across a fixed rough surface. Rolling excites a wider contact
	# patch (lower spatial frequencies) and dissipates less energy than slip.
	var speed := slip + .19 * rolling
	if speed < .025 or load_ratio <= 0.:
		return
	var material: Vector3 = MATERIAL[key]
	var gain := 2350. * sqrt(minf(3., load_ratio * (slip + .048 * rolling)))
	var head: float = tracks.get(id, {}).get("head", 0.)
	tracks[id] = {"at":[p.x,p.y,p.z], "gain":gain, "head":head,
		"rate":minf(1., material.z * speed / RATE), "active":true}

func contact(body: RigidBody3D, index: int, dt: float):
	if body.sleeping or body.freeze:
		return
	var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
	if not state or not state.get_contact_count():
		return
	var impulse := 0.
	var closing := 0.
	var slip := 0.
	var rolling := 0.
	for j in state.get_contact_count():
		var other := state.get_contact_collider_object(j)
		# The chassis and hand already measure their own impacts. Each
		# shared contact between two moving props contributes only once.
		if other is CharacterBody3D:
			continue
		if other is RigidBody3D and bodies.find(other) > index and not other.sleeping:
			continue
		var n := state.get_contact_local_normal(j)
		var relative := state.get_contact_local_velocity_at_position(j) - state.get_contact_collider_velocity_at_position(j)
		var normal := absf(state.get_contact_impulse(j).dot(n))
		var arm := state.get_contact_local_position(j) - state.transform.origin
		impulse += normal
		closing = maxf(closing, -relative.dot(n))
		slip += normal * relative.slide(n).length()
		rolling += normal * state.angular_velocity.cross(arm).slide(n).length()
	if impulse <= 0.:
		return
	var key := material_of(body)
	var pos := body.global_position
	# Suppress the support impulse of gravity and the initial settling of
	# props placed a few millimetres above a worktop.
	var support := body.mass * state.total_gravity.length() * dt
	if closing > .8 and impulse > support:
		strike(pos, key, 7400. * sqrt(.5 * closing * (impulse - support)))
	var roll := rolling / impulse
	var slide := maxf(0., slip / impulse - .08 * roll)
	rub(str(index), pos, key, slide, roll, impulse / maxf(.001, support))

func advance(robot, car, dt: float):
	ground_space = robot.base.get_world_3d().direct_space_state
	for i in robot.arms.size():
		var arm = robot.arms[i]
		var pressed: bool = arm.tick_contact > 0.
		if pressed and not touch[i]:
			strike(arm.hand.global_position,material_of(arm.touched),8000.*arm.tick_contact)
		touch[i] = pressed
	var blocked: bool = robot.tick_bump > 0.
	if blocked and not bump:
		strike(robot.base.global_position + .45 * Vector3.UP, "metal" if car.driving else "wood", 9700. * robot.tick_bump)
	bump = blocked
	for i in bodies.size():
		contact(bodies[i], i, dt)
	# Guided mechanisms have kinematic colliders. Their motion along the
	# rail creates sound only for the distance they actually traversed.
	for i in guides.size():
		var p: Vector3 = guides[i].global_position
		if i == previous.size():
			previous.append([p.x,p.y,p.z]) # An old save has no previous sample.
			continue
		var before: Array = previous[i]
		var speed := p.distance_to(Vector3(before[0],before[1],before[2])) / dt
		if speed > .025:
			rub("rail%d" % i, p, material_of(guides[i]), speed, 0., .35)
		previous[i] = [p.x,p.y,p.z]
	# This body has two wheels. Use actual ground speed, including the
	# differential travel during a turn, so a stalled motor is quiet.
	if not car.driving:
		var speed := maxf(absf(robot.speed), absf(robot.spin) * .226)
		if speed > .04:
			var p: Vector3 = robot.base.global_position
			rub("wheels", p, floor_material(p), 0., speed, 1.)
	for id in tracks.keys():
		if tracks[id].active:
			tracks[id].active = false
		else:
			tracks.erase(id)

func mix(pcm: PackedByteArray, listener: Vector3):
	if pulses.is_empty() and tracks.is_empty():
		return
	var mixdown := render(pcm.size() >> 1, listener)
	for i in mixdown.size():
		var sample := pcm.decode_s16(i*2) + roundi(mixdown[i])
		pcm.encode_s16(i*2, clampi(sample, -32768, 32767))

func mix_air(air):
	if not pulses.is_empty() or not tracks.is_empty():
		render(air.count, Vector3.ZERO, air)

func render(frames: int, listener: Vector3, air = null) -> PackedFloat32Array:
	var mixdown := PackedFloat32Array()
	mixdown.resize(frames)
	for j in range(pulses.size()-1,-1,-1):
		var pulse: Dictionary = pulses[j]
		var clip: PackedFloat32Array = responses[pulse.material]
		var p := Vector3(pulse.at[0], pulse.at[1], pulse.at[2])
		var gain: float = pulse.gain if air else pulse.gain / sqrt(1.+p.distance_squared_to(listener))
		var age := int(pulse.age)
		var count := mini(frames, clip.size()-age)
		for i in count:
			mixdown[i] += clip[age+i] * gain
		if air:
			air.emit(mixdown, p, str(p))
			mixdown.fill(0.)
		pulse.age = age + count
		if pulse.age >= clip.size():
			pulses.remove_at(j)
	for id in tracks:
		var track: Dictionary = tracks[id]
		var p := Vector3(track.at[0], track.at[1], track.at[2])
		var gain: float = track.gain if air else track.gain / sqrt(1.+p.distance_squared_to(listener))
		var head: float = track.head
		var rate: float = track.rate
		for i in mixdown.size():
			var k := int(head)
			mixdown[i] += gain * lerpf(texture[k], texture[(k+1)%TEXTURE_SIZE], head-k)
			head += rate
			if head >= TEXTURE_SIZE:
				head -= TEXTURE_SIZE
		track.head = head
		if air:
			air.emit(mixdown, p, id)
			mixdown.fill(0.)
	return mixdown

func snapshot() -> Dictionary:
	return {"touch":touch[0],"left_touch":touch[1], "bump":bump, "pulses":pulses.duplicate(true),
		"tracks":tracks.duplicate(true), "previous":previous.duplicate(true)}

func restore(saved: Dictionary, legacy_contact: bool):
	touch = [saved.get("touch",legacy_contact),saved.get("left_touch",false)]
	bump = saved.get("bump", legacy_contact)
	pulses = saved.get("pulses", []).duplicate(true)
	tracks = saved.get("tracks", {}).duplicate(true)
	previous = saved.get("previous", []).duplicate(true)
