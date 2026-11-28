class_name Track
extends RefCounted
## Builds a real 3D course (curves + hills) from a list of segments and
## answers "where is distance s along the road?" queries.

const STEP := 4.0              # metres between centre-line samples
const ROAD_HALF := 10.0        # asphalt half width (4 lanes of 5 m)
const RUMBLE := 1.6            # kerb width each side
const GROUND_HALF := 260.0     # how far the ground strip reaches sideways

var positions := PackedVector3Array()
var headings := PackedFloat32Array()
var curvatures := PackedFloat32Array()   # rad per metre, + = turning right
var length := 0.0
var zones := PackedFloat32Array()   # optional scenery zone per sample (goes to UV2.x)


## segments: Array of [length_m, turn_degrees, height_delta_m]
func build(segments: Array) -> void:
	var pos := Vector3.ZERO
	var heading := 0.0
	positions.clear()
	headings.clear()
	curvatures.clear()
	positions.append(pos)
	headings.append(heading)
	curvatures.append(0.0)
	for seg in segments:
		var seg_len: float = seg[0]
		var turn: float = deg_to_rad(seg[1])
		var dh: float = seg[2]
		var n := int(seg_len / STEP)
		var y0 := pos.y
		for i in n:
			var t := (i + 0.5) / n
			# bell-shaped bend: eases in and out so curves feel smooth
			var w := (1.0 - cos(t * TAU)) / n
			var dtheta := turn * w
			heading += dtheta
			var fwd := Vector3(sin(heading), 0.0, -cos(heading))
			pos += fwd * STEP
			var tt := float(i + 1) / n
			pos.y = y0 + dh * (tt * tt * (3.0 - 2.0 * tt))
			positions.append(pos)
			headings.append(heading)
			curvatures.append(dtheta / STEP)
	length = (positions.size() - 1) * STEP


func sample_count() -> int:
	return positions.size()


## Returns {pos, fwd, right, heading, curv} for a distance along the track.
func frame(s: float) -> Dictionary:
	s = clampf(s, 0.0, length - 0.001)
	var f := s / STEP
	var i := int(f)
	var t := f - i
	var j := mini(i + 1, positions.size() - 1)
	var p := positions[i].lerp(positions[j], t)
	var h := lerpf(headings[i], headings[j], t)
	var fwd := Vector3(sin(h), 0.0, -cos(h))
	var right := Vector3(cos(h), 0.0, sin(h))
	# pitch the forward vector along the slope for a proper 3D camera
	var slope := (positions[j].y - positions[i].y) / STEP
	var fwd3 := (fwd + Vector3(0, slope, 0)).normalized()
	return {
		"pos": p, "fwd": fwd3, "flat_fwd": fwd, "right": right,
		"heading": h, "curv": lerpf(curvatures[i], curvatures[j], t),
	}


func point(s: float, x: float, y := 0.0) -> Vector3:
	var fr := frame(s)
	return fr.pos + fr.right * x + Vector3.UP * y


## A flat ribbon between lateral offsets x0..x1. UV = (lateral metres, distance).
func build_ribbon(x0: float, x1: float, y_off: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := positions.size()
	for i in n - 1:
		var s0 := i * STEP
		var s1 := (i + 1) * STEP
		var r0 := Vector3(cos(headings[i]), 0, sin(headings[i]))
		var r1 := Vector3(cos(headings[i + 1]), 0, sin(headings[i + 1]))
		var up := Vector3(0, y_off, 0)
		var z0 := zones[i] if zones.size() == n else 0.0
		var z1 := zones[i + 1] if zones.size() == n else 0.0
		var a := positions[i] + r0 * x0 + up
		var b := positions[i] + r0 * x1 + up
		var c := positions[i + 1] + r1 * x0 + up
		var d := positions[i + 1] + r1 * x1 + up
		_v(st, a, Vector2(x0, s0), z0); _v(st, b, Vector2(x1, s0), z0); _v(st, c, Vector2(x0, s1), z1)
		_v(st, b, Vector2(x1, s0), z0); _v(st, d, Vector2(x1, s1), z1); _v(st, c, Vector2(x0, s1), z1)
	st.generate_normals()
	return st.commit()


func _v(st: SurfaceTool, p: Vector3, uv: Vector2, zone: float) -> void:
	st.set_uv(uv)
	st.set_uv2(Vector2(zone, 0.0))
	st.add_vertex(p)
