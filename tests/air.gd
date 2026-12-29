extends SceneTree
## Headless impulse tests. No microphone, renderer, assets or controller.
const Air = preload("res://air.gd")
const Sound = preload("res://acoustics.gd")
const Room = preload("res://room.gd")
const HEAD := Transform3D.IDENTITY
var failed := false

func verify(ok: bool, why: String):
	if not ok:
		failed = true
		printerr("FAIL ", why)

func impulse(p: Vector3, head := HEAD) -> PackedByteArray:
	var air := Air.new()
	air.begin(head, 368)
	air.emit(PackedFloat32Array([12000.]), p, "pulse")
	return air.finish()

func arrival(pcm: PackedByteArray, ear: int) -> Vector2:
	var energy := 0.
	var moment := 0.
	for i in pcm.size() >> 2:
		var x := float(pcm.decode_s16(4*i+ear*2))
		energy += x
		moment += i*x
	return Vector2(moment/energy,energy)

func contacts(parts: Array, reload: bool) -> PackedByteArray:
	var air := Air.new()
	var sound := Sound.new()
	sound.build([])
	sound.strike(Vector3(1.3,0.,-.7),"wood",4500.)
	var result := PackedByteArray()
	for frames in parts:
		air.begin(HEAD, frames)
		sound.mix_air(air)
		result.append_array(air.finish())
		if reload:
			var copy := Air.new()
			verify(copy.restore(JSON.parse_string(JSON.stringify(air.snapshot()))),"load")
			air = copy
	return result

func _initialize():
	verify(Room.audio_channels({})==1,"legacy session")
	for channels in [1,2]:
		var packet = JSON.parse_string(JSON.stringify({"audio_channels":channels}))
		verify(Room.audio_channels(packet)==channels,"JSON channel negotiation")
	for bad in [true, 0, 1.5, 3, "2", null]:
		verify(Room.audio_channels({"audio_channels":bad})==0,"bad channel count")
	var right := impulse(2.*Vector3.RIGHT)
	var left := impulse(2.*Vector3.LEFT)
	var middle := impulse(Vector3.FORWARD)
	var r := arrival(right,1)
	var l := arrival(right,0)
	var delta := 2.*Air.EAR_X*Air.SAMPLES_PER_METRE
	verify(absf(l.x-r.x-delta)<.001 and r.y>l.y,"arrival difference and attenuation")
	verify(absf(r.x-(2.-Air.EAR_X)*Air.SAMPLES_PER_METRE)<.001,"absolute travel time")
	verify(left==impulse(2.*Vector3.RIGHT,HEAD.rotated(Vector3.UP,PI)),"ears rotate with head")
	for i in 368:
		verify(right.decode_s16(4*i)==left.decode_s16(4*i+2),"mirror")
		verify(middle.decode_s16(4*i)==middle.decode_s16(4*i+2),"forward")
	var full := contacts([2205],false)
	verify(full.size()==8820 and full.count(0)<full.size(),"one stereo block")
	verify(contacts([368,367,368,367,368,367],true)==full,"continuous samples across ticks and restore")
	var air := Air.new()
	verify(air.restore({}),"legacy mono checkpoint")
	air.begin(HEAD,368)
	air.emit(PackedFloat32Array([12000.]),Vector3(0,0,-8),"far")
	verify(air.finish().count(0)==1472,"no arrival before the wave")
	var resumed := Air.new()
	verify(resumed.restore(JSON.parse_string(JSON.stringify(air.snapshot()))),"travelling front")
	resumed.begin(HEAD,367)
	verify(resumed.finish().count(0)<1468,"late arrival after source stops")
	print("Ear delay samples=",l.x-r.x," pressure sums L=",l.y," R=",r.y," success=",not failed)
	quit(1 if failed else 0)
