extends RefCounted
## A sealed, evenly lit arena outside the city. Coordinates in metres. Only
## the external recorder receives the nominal placements; the ball is free.
const ORIGIN := Vector3(0.,0.,90.)
const TOP := 1.075
const WIDTH := .61
const DEPTH := .56
const THICKNESS := .05
const RADIUS := .085
const CENTER := Vector3(.35,TOP,-.945)
const SPOT := Vector3(.20,TOP+RADIUS,-.78)
const MIRROR := Vector3(-1.,1.,1.)
const TILT := -atan2(1.36-SPOT.y,-SPOT.z)

static func build(town) -> RigidBody3D:
	var f = town.f
	town.env.fog_enabled = false
	town.sun.rotation_degrees = Vector3(-75,0,0)
	town.sun.directional_shadow_max_distance = 7.
	town.fill.rotation_degrees = Vector3(-28,180,0)
	f.solid(ORIGIN-Vector3.UP*.06,Vector3(6.,.12,6.),"868987")
	var ceiling: MeshInstance3D = f.box(f,ORIGIN+Vector3.UP*3.6,Vector3(6.,.1,6.),"e6e4dc")
	ceiling.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side in [-1.,1.]:
		f.solid(ORIGIN+Vector3(2.95*side,1.8,0.),Vector3(.1,3.6,6.),"dcdcd6")
		f.solid(ORIGIN+Vector3(0.,1.8,2.95*side),Vector3(6.,3.6,.1),"dcdcd6")
		var center := ORIGIN + CENTER * Vector3(side,1.,1.)
		f.solid(center-Vector3.UP*THICKNESS*.5,Vector3(WIDTH,THICKNESS,DEPTH),"c19b70")
		var length := TOP-THICKNESS
		for x in [-1.,1.]:
			for z in [-1.,1.]:
				var leg := center + Vector3((WIDTH*.5-.045)*x,length*.5-TOP,(DEPTH*.5-.045)*z)
				f.solid(leg,Vector3(.055,length,.055),"635c54")
	return f.toy(ORIGIN+SPOT*MIRROR,2.*RADIUS,"ff270d","ball",false)

static func xyz(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

static func geometry(index: int) -> Dictionary:
	return {"ball":index,"a":xyz(ORIGIN+SPOT*MIRROR),"b":xyz(ORIGIN+SPOT),"radius":RADIUS,
		"top":TOP,"width":WIDTH,"depth":DEPTH,
		"center_a":xyz(ORIGIN+CENTER*MIRROR),"center_b":xyz(ORIGIN+CENTER)}
