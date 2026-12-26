extends SceneTree
# Run with --headless --script tests/physics.gd, independent of Baddle.
var room
var tick := 0
var initial := {}
var failed := false
func _initialize():
	room = load("res://room.tscn").instantiate()
	root.add_child(room)

func _physics_process(_dt):
	tick += 1
	if tick == 1:
		for child in room.life.bodies:
			if child is RigidBody3D:
				initial[child] = child.position
	if tick in [1,3,15,45]:
		for child in initial:
			if child.position.distance_to(initial[child]) > 0.03:
				printerr(tick," idle drift ",initial[child]," to ",child.position, " speed ", child.linear_velocity)
				failed = true
	if tick == 45:
		print("Idle check: ", initial.size(), " bodies, drift=", failed)
		quit(1 if failed or initial.size() != 27 else 0)
	return false
