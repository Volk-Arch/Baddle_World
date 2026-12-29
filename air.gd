extends RefCounted
## Free-field propagation. Render each source once and sum pressure at two
## positions. Neither source positions nor path lengths enter the PCM stream.
const EAR_X := preload("res://body.gd").EAR_X
const SAMPLES_PER_METRE := 22050. / 343.
var ears: Array[Vector3] = []
var count := 0
var arrivals := PackedFloat32Array()
var previous := {}
var paths := {}

func begin(head: Transform3D, frames: int):
	count = frames
	ears = [head * (Vector3.LEFT*EAR_X), head * (Vector3.RIGHT*EAR_X)]
	previous = paths
	paths = {}
	if arrivals.size() < 2*count:
		arrivals.resize(2*count)

func play(device, at: Vector3, key: String):
	# Pick up the device at its own position. Its cursor, oscillator or
	# speech clock advances once, regardless of the number of receivers.
	var dry := PackedByteArray()
	dry.resize(2*count)
	device.mix(dry, at)
	if dry.count(0) == dry.size():
		return
	var wave := PackedFloat32Array()
	wave.resize(count)
	for i in count:
		wave[i] = dry.decode_s16(2*i)
	emit(wave, at, key)

func emit(wave: PackedFloat32Array, at: Vector3, key: String):
	var now := [at.distance_to(ears[0]), at.distance_to(ears[1])]
	var old: Array = previous.get(key, now)
	paths[key] = now
	for ear in 2:
		var d0: float = old[ear]
		var d1: float = now[ear]
		var length := 2 * (wave.size() + ceili(maxf(d0,d1) * SAMPLES_PER_METRE) + 1)
		if arrivals.size() < length:
			arrivals.resize(length)
		# Interpolate the change in path length over the physical tick.
		# Fractional arrival spans two samples, including across packets.
		var drift := (d1-d0)/count
		for i in wave.size():
			var d := d0 + drift*i
			var delay := d*SAMPLES_PER_METRE
			var slot := int(delay)
			var fraction := delay-slot
			var index := 2*(i+slot)+ear
			var pressure := wave[i]/sqrt(1.+d*d)
			arrivals[index] += pressure*(1.-fraction)
			arrivals[index+2] += pressure*fraction

func finish() -> PackedByteArray:
	var pcm := PackedByteArray()
	pcm.resize(4*count)
	for i in 2*count:
		pcm.encode_s16(2*i,clampi(roundi(arrivals[i]),-32768,32767))
	arrivals = arrivals.slice(2*count)
	return pcm

func snapshot() -> Dictionary:
	var flight := "" if arrivals.is_empty() else Marshalls.raw_to_base64(arrivals.to_byte_array())
	return {"flight": flight, "paths": paths.duplicate(true)}

func restore(state: Dictionary) -> bool:
	var flight = state.get("flight","")
	var distances = state.get("paths",{})
	if not flight is String or not distances is Dictionary:
		return false
	for pair in distances.values():
		if not pair is Array or pair.size()!=2:
			return false
		for d in pair:
			if typeof(d) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(d) or d<0.:
				return false
	var bytes := Marshalls.base64_to_raw(flight)
	if bytes.size()%8 != 0 or (not flight.is_empty() and bytes.is_empty()):
		return false
	arrivals = bytes.to_float32_array()
	paths = distances.duplicate(true)
	return true
