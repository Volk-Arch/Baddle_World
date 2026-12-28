extends RefCounted
## Antagonistic windings, one signed excitation per shaft. All quantities
## are relative to one winding's stall current, rating and shaft speed.
const COOLING_S := 20.0

var reserve: Array = []
var power := 0.0

func _init(count: int):
	reserve.resize(count)
	reserve.fill(1.)

func snapshot() -> Dictionary:
	return {"version":1, "reserve":reserve.duplicate()}

func restore(saved) -> bool:
	if not saved is Dictionary or saved.get("version") != 1:
		return false
	var row = saved.get("reserve")
	if not row is Array or row.size() != reserve.size():
		return false
	for x in row:
		if typeof(x) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(x) or x > 1. or x < 0.:
			return false
	reserve = row.duplicate()
	return true

func step(command: Array, velocity: Array, transmission: Array, dt: float) -> Array:
	var force: Array = []
	var cool := 1. - exp(-dt/COOLING_S)
	power = 0.
	for i in reserve.size():
		# Inertia belongs to the shaft. The supply sees the same signal as MM.
		var a: float = command[i]
		var g: float = 1. if transmission.is_empty() else transmission[i]
		var p: float = reserve[i] * absf(a) * g*g
		# Positive work plus Joule heat. Opposing motion is dissipated,
		# never credited to the supply. Stable positive root of I² + v I = p.
		var v := maxf(0., signf(a) * velocity[i])
		var current := 2.*p / (sqrt(v*v + 4.*p) + v) if p > 0. else 0.
		force.append(signf(a) * current)
		power += p
		# 1 - reserve is temperature rise. Integrate cooling at this tick's I².
		reserve[i] = lerpf(reserve[i], 1. - current*current, cool)
	power /= reserve.size()
	return force
