extends Node
## Stage 1 — "Palm Coast". Real 3D road + billboarded SpriteLab pixel art,
## rendered at low resolution for that 1986 arcade look.

const SEGMENTS := [
	# [length m, turn degrees, height delta m]
	[320, 0, 0],
	[420, -32, 0],
	[300, 0, 14],
	[480, 48, -8],
	[280, 0, 22],
	[420, -62, -6],
	[380, 22, -28],
	[300, 0, 10],     # checkpoint area
	[520, 72, 0],
	[400, -44, 18],
	[320, 0, -22],
	[560, -54, 4],
	[420, 34, 12],
	[380, 0, -16],
	[360, 0, 0],      # goal straight
]
const START_TIME := 60.0
const CHECKPOINT_BONUS := 20.0
const ZONE_NAMES := ["PALM COAST", "ROCK CANYON", "FLOWER FIELDS"]
const ZONE_BLEND := 500.0          # metres over which one zone fades into the next
const SKY := [Color(0.98, 0.55, 0.42), Color(0.99, 0.80, 0.50), Color(0.60, 0.66, 0.93)]
const FOG := [Color(0.98, 0.62, 0.50), Color(0.97, 0.80, 0.56), Color(0.72, 0.78, 0.95)]
const RENDER_SHRINK := 3          # 3D drawn at 1/3 resolution, upscaled nearest

# Car tuning (metres / seconds)
const LEN_SCALE := 4.0            # course stretched so the stage still lasts ~1 minute
const LOW_MAX := 232.0
const HIGH_MAX := 410.0           # shown on the HUD as ~370 km/h (see Hud.KMH)
const OFFROAD_MAX := 115.0
const STEER_SPEED := 30.0
const DRIFT := 0.075

# Car visuals: the sprite is cut into horizontal bands placed at different
# depths, so the car has real parallax when it yaws.
const CAR_HEIGHT := 2.3
const CAR_SLICES := 16
const CAR_DEPTH := 1.5            # metres between rear bumper and windscreen slices
const SLICE_OVERLAP := 6         # extra px each far slice extends down (hides gaps)
const MAX_VIS_YAW := 40.0         # degrees of visible turn at full lock
const FRAME_YAW := {"n": 0.0, "nnw": -15.0, "nne": 15.0, "nw": -45.0, "ne": 45.0}

const PROPS := {
	# name: [height_m, collision half width]
	"palm_tall": [12.0, 1.0],
	"palm_short": [7.0, 1.4],
	"palm_pair": [10.0, 2.4],
	"umbrella": [4.0, 1.2],
	"lighthouse": [26.0, 0.0],
	"bush": [3.0, 1.6],
	"boulder": [4.5, 2.4],
	"billboard": [8.0, 3.6],
	"shack": [7.0, 3.6],
	"cliff": [26.0, 5.0],
	"cactus": [6.0, 1.0],
	"rocks": [4.0, 2.6],
	"sign_warn": [5.0, 0.6],
	"sign_blue": [7.0, 2.5],
	"oak": [17.0, 1.6],
	"pine": [11.0, 1.2],
	"flowers": [2.2, 0.0],
	"hay": [3.0, 1.6],
	"fence": [2.4, 2.2],
	"windmill": [15.0, 0.0],
}
const TRAFFIC := ["hatch", "pickup", "wagon", "van", "bug", "sedan", "truck", "police", "semi", "semi"]
const SPIN_ORDER := ["n", "ne", "e", "se", "s", "sw", "w", "nw"]

enum State { COUNTDOWN, RACE, GOAL, TIMEUP }

var segments: Array = []
var track := Track.new()
var state := State.COUNTDOWN
var countdown := 3.5
var time_left := START_TIME
var score := 0.0
var checkpoints: Array = []      # distances of the zone-entry checkpoints
var next_checkpoint := 0
var zone_starts: Array = []      # where canyon and meadow begin
var zone_shown := -1
var env: Environment
var horizon_tex: Array = []
var goal_s := 0.0
var result_timer := 0.0

# player
var s := 20.0
var x := 0.0
var v := 0.0
var gear_high := false
var spin_t := 0.0
var bump_t := 0.0
var shake := 0.0

var world: Node3D
var camera: Camera3D
var horizon_pivot: Node3D
var horizon_mat: ShaderMaterial
var car: Node3D
var car_slices: Array[Sprite3D] = []
var steer_vis := 0.0
var car_frame := "n"
var shadow: MeshInstance3D
var car_tex := {}
var traffic: Array = []
var props: Array = []
var engine: AudioStreamPlayer
var hud: Hud


func _ready() -> void:
	Controls.ensure()
	for seg in SEGMENTS:
		segments.append([seg[0] * LEN_SCALE, seg[1], seg[2] * 2.5])
	track.build(segments)
	goal_s = track.length - 700.0
	zone_starts = [_segment_start(5), _segment_start(10)]
	checkpoints = [zone_starts[0] + 200.0, zone_starts[1] + 200.0]
	track.zones.resize(track.sample_count())
	for i in track.sample_count():
		track.zones[i] = zone_at(i * Track.STEP)
	for d in SPIN_ORDER + ["nnw", "nne"]:
		car_tex[d] = load("res://assets/sprites/cars/player_%s.png" % d)
	_build_viewport()
	_build_environment()
	_build_ground()
	_build_horizon()
	_build_gate(40.0, "KNOWN RUN", Color(0.95, 0.3, 0.45))
	for cp in checkpoints:
		_build_gate(cp, "CHECKPOINT", Color(0.2, 0.75, 0.85))
	_build_gate(goal_s, "GOAL", Color(1.0, 0.75, 0.2))
	_place_props()
	_spawn_traffic()
	_build_player()
	engine = preload("res://scripts/engine_audio.gd").new()
	add_child(engine)
	hud = Hud.new()
	add_child(hud)
	hud.set_course(goal_s, checkpoints)
	if Controls.mobile_controls_on():
		add_child(preload("res://scripts/touch_controls.gd").new())
		hud.lift_dashboard(120.0)
	_update_camera(0.0)


## 0 = coast, 1 = rock canyon, 2 = flower meadow, fractional while blending.
func zone_at(dist: float) -> float:
	var z := 0.0
	for zs in zone_starts:
		z += smoothstep(zs - ZONE_BLEND * 0.5, zs + ZONE_BLEND * 0.5, dist)
	return z


func _segment_start(idx: int) -> float:
	var d := 0.0
	for i in idx:
		d += segments[i][0]
	return d


# ---------------------------------------------------------------- building

func _build_viewport() -> void:
	var container := SubViewportContainer.new()
	container.stretch = true
	container.stretch_shrink = RENDER_SHRINK
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	var vp := SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.audio_listener_enable_3d = false
	container.add_child(vp)
	world = Node3D.new()
	vp.add_child(world)
	camera = Camera3D.new()
	camera.fov = 58.0
	camera.near = 0.3
	camera.far = 4200.0
	world.add_child(camera)
	camera.make_current()


func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.98, 0.55, 0.42)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.7, 0.75)
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_light_color = Color(0.98, 0.62, 0.5)
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.72, 0.5)
	sun.light_energy = 1.1
	sun.rotation_degrees = Vector3(-25, 160, 0)
	world.add_child(sun)


func _build_ground() -> void:
	var road := MeshInstance3D.new()
	road.mesh = track.build_ribbon(-Track.ROAD_HALF - Track.RUMBLE, Track.ROAD_HALF + Track.RUMBLE, 0.0)
	var rmat := ShaderMaterial.new()
	rmat.shader = load("res://shaders/road.gdshader")
	rmat.set_shader_parameter("half_width", Track.ROAD_HALF)
	rmat.set_shader_parameter("start_s", 40.0)
	rmat.set_shader_parameter("goal_s", goal_s)
	road.material_override = rmat
	world.add_child(road)

	var gmat := ShaderMaterial.new()
	gmat.shader = load("res://shaders/ground.gdshader")
	var edge := Track.ROAD_HALF + Track.RUMBLE
	for span in [[-Track.GROUND_HALF, -edge], [edge, Track.GROUND_HALF]]:
		var g := MeshInstance3D.new()
		g.mesh = track.build_ribbon(span[0], span[1], -0.05)
		g.material_override = gmat
		world.add_child(g)


func _build_horizon() -> void:
	horizon_pivot = Node3D.new()
	horizon_pivot.top_level = true
	world.add_child(horizon_pivot)
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var w := 7600.0
	var h := w / (257.0 / 72.0) / 0.6   # quad shows 60% of the image width
	qm.size = Vector2(w, h)
	quad.mesh = qm
	quad.position = Vector3(0, h * 0.30 - 20.0, -2000.0)
	horizon_mat = ShaderMaterial.new()
	horizon_mat.shader = load("res://shaders/horizon.gdshader")
	for f in ["horizon", "horizon_canyon", "horizon_meadow"]:
		horizon_tex.append(load("res://assets/bg/%s.png" % f))
	horizon_mat.set_shader_parameter("tex_a", horizon_tex[0])
	horizon_mat.set_shader_parameter("tex_b", horizon_tex[1])
	horizon_mat.set_shader_parameter("repeat_x", 0.6)
	horizon_mat.render_priority = -100
	quad.material_override = horizon_mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	horizon_pivot.add_child(quad)


func _build_gate(at_s: float, text: String, col: Color) -> void:
	var fr := track.frame(at_s)
	var gate := Node3D.new()
	gate.position = fr.pos
	gate.rotation.y = -fr.heading
	world.add_child(gate)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.6
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.97, 0.95, 0.9)
	var span := Track.ROAD_HALF + Track.RUMBLE + 1.2
	for side in [-1, 1]:
		var pillar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.4, 11.0, 1.4)
		pillar.mesh = bm
		pillar.material_override = white
		pillar.position = Vector3(side * span, 5.5, 0)
		gate.add_child(pillar)
	var beam := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(span * 2.0 + 1.4, 3.0, 0.8)
	beam.mesh = bb
	beam.material_override = mat
	beam.position = Vector3(0, 11.5, 0)
	gate.add_child(beam)
	var label := Label3D.new()
	label.text = text
	label.font_size = 160
	label.outline_size = 36
	label.pixel_size = 0.012
	label.modulate = Color(1, 1, 0.92)
	label.outline_modulate = Color(0.15, 0.05, 0.2)
	label.position = Vector3(0, 11.5, 0.45)
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.shaded = false
	gate.add_child(label)


func _make_sprite(tex: Texture2D, height_m: float) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.pixel_size = height_m / tex.get_height()
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.shaded = false
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.offset = Vector2(0, tex.get_height() * 0.5)
	return sp


func _add_prop(pname: String, at_s: float, at_x: float, scale := 1.0) -> void:
	var info: Array = PROPS[pname]
	var sp := _make_sprite(load("res://assets/sprites/props/%s.png" % pname), info[0] * scale * randf_range(0.9, 1.1))
	sp.visibility_range_end = 2600.0
	sp.position = track.point(at_s, at_x)
	sp.flip_h = randf() < 0.5
	world.add_child(sp)
	props.append({"s": at_s, "x": at_x, "half": info[1]})


func _place_props() -> void:
	seed(1986)
	var seg_start := 0.0
	for i in segments.size():
		var seg_len: float = segments[i][0]
		var avenue := i % 3 == 0
		var d := seg_start + 50.0
		var zone := 0 if i < 5 else (1 if i < 10 else 2)
		while d < seg_start + seg_len:
			if zone == 1:
				d += _canyon_props(d)
			elif zone == 2:
				d += _meadow_props(d, avenue)
			elif avenue:
				# iconic palm avenue lining both kerbs
				_add_prop("palm_tall", d, -14.5)
				_add_prop("palm_tall", d, 14.5)
				d += 22.0
			else:
				var right: String = ["palm_short", "palm_pair", "bush", "boulder", "billboard", "palm_tall"].pick_random()
				_add_prop(right, d + randf() * 6.0, randf_range(16.0, 34.0))
				var left: String = ["umbrella", "palm_tall", "palm_pair", "shack", "umbrella"].pick_random()
				_add_prop(left, d + randf() * 6.0, -randf_range(16.0, 48.0))
				d += randf_range(18.0, 30.0)
		seg_start += seg_len
	for ls in [2800.0, 6400.0]:
		_add_prop("lighthouse", ls, -95.0)
	randomize()


## Rock walls close on both sides, a taller second row behind, odd gaps with cacti.
func _canyon_props(d: float) -> float:
	for side in [-1.0, 1.0]:
		if randf() < 0.12:
			var gap: String = ["cactus", "rocks", "sign_warn", "cactus"].pick_random()
			_add_prop(gap, d, side * randf_range(14.0, 20.0))
		else:
			_add_prop("cliff", d + randf() * 8.0, side * randf_range(21.0, 25.0), randf_range(0.85, 1.25))
		if randf() < 0.6:
			_add_prop("cliff", d + randf() * 12.0, side * randf_range(40.0, 58.0), randf_range(1.5, 2.1))
	return 26.0


## Open flower fields with big oaks, fences, hay bales and the odd windmill.
func _meadow_props(d: float, avenue: bool) -> float:
	if avenue:
		_add_prop("oak", d, -17.0)
		_add_prop("oak", d, 17.0)
		for side in [-1.0, 1.0]:
			_add_prop("flowers", d + 22.0, side * randf_range(13.0, 15.0))
		return 46.0
	for side in [-1.0, 1.0]:
		var big: String = ["oak", "oak", "pine", "hay", "fence", "sign_blue", "oak"].pick_random()
		var near := 13.5 if big == "fence" or big == "sign_blue" else randf_range(17.0, 44.0)
		_add_prop(big, d + randf() * 10.0, side * near)
		for k in 2:
			_add_prop("flowers", d + randf() * 40.0, side * randf_range(13.0, 40.0))
		if randf() < 0.06:
			_add_prop("windmill", d, side * randf_range(70.0, 110.0))
	return randf_range(36.0, 60.0)


func _spawn_traffic() -> void:
	var lanes := [-7.5, -2.5, 2.5, 7.5]
	var d := 800.0
	while d < goal_s - 60.0:
		var kind: String = TRAFFIC.pick_random()
		var tex: Texture2D = load("res://assets/sprites/cars/traffic_%s.png" % kind)
		var sp := Sprite3D.new()
		sp.texture = tex
		sp.pixel_size = (3.5 if kind == "semi" else 3.1) / tex.get_width()
		sp.visibility_range_end = 2600.0
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.shaded = false
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.offset = Vector2(0, tex.get_height() * 0.5)
		world.add_child(sp)
		var speed := randf_range(80.0, 110.0) if kind == "semi" else randf_range(90.0, 160.0)
		traffic.append({"node": sp, "s": d, "x": lanes.pick_random(), "v": speed})
		d += randf_range(300.0, 560.0)


func _build_player() -> void:
	car = Node3D.new()
	world.add_child(car)
	var tex: Texture2D = car_tex["n"]
	var h := tex.get_height()
	var w := tex.get_width()
	var ps := CAR_HEIGHT / h
	var band := float(h) / CAR_SLICES
	for i in CAR_SLICES:
		# i = 0 is the top band (windscreen, furthest forward)
		var r0 := roundi(i * band)
		var r1 := mini(h, roundi((i + 1) * band) + (SLICE_OVERLAP if i < CAR_SLICES - 1 else 0))
		var sp := Sprite3D.new()
		sp.texture = tex
		sp.region_enabled = true
		sp.region_rect = Rect2(0, r0, w, r1 - r0)
		sp.pixel_size = ps
		sp.shaded = false
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		var depth := CAR_DEPTH * float(CAR_SLICES - 1 - i) / (CAR_SLICES - 1)
		sp.position = Vector3(0, (h - (r0 + r1) * 0.5 - 6.0) * ps, -depth)
		car.add_child(sp)
		car_slices.append(sp)
	shadow = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.4, 4.6)
	shadow.mesh = pm
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.1, 0.05, 0.15, 0.45)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = sm
	world.add_child(shadow)


# ---------------------------------------------------------------- game loop

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("back"):
		get_tree().change_scene_to_file("res://scenes/menu.tscn")
		return
	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
		return

	# preview keys: 1 / 2 / 3 jump to the start of each scenery zone
	for k in 3:
		if Input.is_physical_key_pressed(KEY_1 + k) and state == State.RACE and absf(zone_at(s) - k) > 0.6:
			s = 30.0 if k == 0 else zone_starts[k - 1] + ZONE_BLEND * 0.5
			x = 0.0
			next_checkpoint = k
	if Input.is_action_just_pressed("mute"):
		hud.set_sound(Controls.toggle_sound())

	match state:
		State.COUNTDOWN:
			countdown -= delta
			hud.show_message(str(ceili(countdown - 0.5)) if countdown > 0.5 else "GO!", Color(1, 0.9, 0.3))
			if countdown <= 0.0:
				state = State.RACE
				hud.show_message("", Color.WHITE)
		State.RACE:
			time_left -= delta
			if time_left <= 0.0:
				time_left = 0.0
				state = State.TIMEUP
				hud.show_message("TIME UP", Color(1, 0.3, 0.3), "Press ENTER for menu  ·  R to retry")
		State.GOAL, State.TIMEUP:
			result_timer += delta
			if result_timer > 1.0 and Input.is_action_just_pressed("confirm"):
				get_tree().change_scene_to_file("res://scenes/menu.tscn")
				return

	if state == State.GOAL and result_timer < 3.0 and time_left > 0.0:
		var drain := minf(time_left, delta * 20.0)
		time_left -= drain
		score += drain * 5000.0

	_update_player(delta)
	_update_traffic(delta)
	_update_camera(delta)
	hud.update_hud(score, time_left, v, gear_high, s, state == State.RACE)


func _update_player(delta: float) -> void:
	var racing := state == State.RACE
	var accel := Input.is_action_pressed("accelerate") and racing
	var brake := Input.is_action_pressed("brake") and racing
	var steer := 0.0
	if racing and spin_t <= 0.0:
		steer = Input.get_axis("steer_left", "steer_right")
		if Input.is_action_just_pressed("gear"):
			gear_high = not gear_high
			hud.flash_gear()

	var offroad := absf(x) > Track.ROAD_HALF + Track.RUMBLE * 0.5
	var top := HIGH_MAX if gear_high else LOW_MAX
	if offroad:
		top = minf(top, OFFROAD_MAX)

	if spin_t > 0.0:
		spin_t -= delta
		v = move_toward(v, 0.0, 260.0 * delta)
	elif accel:
		var a := 96.0
		if gear_high:
			a = 20.0 if v < 144.0 else 60.0    # high gear bogs down from low speed
		if v > top:
			v = move_toward(v, top, 100.0 * delta)
		else:
			v = minf(v + a * delta, top)
	else:
		v = move_toward(v, 0.0, (18.0 if not offroad else 90.0) * delta)
	if brake:
		v = move_toward(v, 0.0, 130.0 * delta)
	if state == State.GOAL or state == State.TIMEUP:
		v = move_toward(v, 0.0, 90.0 * delta)

	# steering + centrifugal drift on bends
	var fr := track.frame(s)
	var speed_k := clampf(v / 80.0, 0.0, 1.0)
	x += steer * STEER_SPEED * speed_k * delta
	x -= fr.curv * v * v * DRIFT * delta
	x = clampf(x, -46.0, 46.0)

	s += v * delta
	if racing:
		score += v * delta * 3.0

	# checkpoint / goal
	if racing and next_checkpoint < checkpoints.size() and s >= checkpoints[next_checkpoint]:
		next_checkpoint += 1
		time_left += CHECKPOINT_BONUS
		hud.show_message("CHECKPOINT", Color(0.4, 0.95, 1.0), "+%d SEC" % CHECKPOINT_BONUS, 2.0)
	if racing and s >= goal_s:
		state = State.GOAL
		hud.show_message("STAGE CLEAR!", Color(1, 0.85, 0.25), "Stage 1 complete  ·  ENTER for menu")
	s = minf(s, track.length - 30.0)

	# roadside collisions (big crash + spin)
	if offroad and spin_t <= 0.0 and v > 8.0:
		for p in props:
			if p.half > 0.0 and absf(p.s - s) < maxf(2.5, v * delta) and absf(p.x - x) < p.half + 1.2:
				_crash(true)
				break

	# sprite + feedback (re-sample the road at the car's new position)
	fr = track.frame(s)
	bump_t -= delta
	shake = move_toward(shake, 0.0, delta * 2.0)
	if offroad and v > 5.0:
		shake = maxf(shake, 0.25)
	# smoothed visual steering: player input plus a lean into bends
	var vis_target := clampf(steer * 0.85 + fr.curv * v * 1.3, -1.0, 1.0) * clampf(v / 48.0, 0.0, 1.0)
	steer_vis = lerpf(steer_vis, vis_target, 1.0 - exp(-7.0 * delta))
	var want_yaw := steer_vis * MAX_VIS_YAW
	var tex_key := car_frame
	var residual := 0.0
	if spin_t > 0.0:
		tex_key = SPIN_ORDER[int(spin_t * 14.0) % SPIN_ORDER.size()]
		steer_vis = 0.0
	else:
		# pick the drawn view closest to the wanted angle (with hysteresis),
		# then yaw the 3D slice stack by whatever is left over
		var a := absf(want_yaw)
		var side := "w" if want_yaw < 0.0 else "e"
		var level := 0
		if car_frame.length() == 3:
			level = 1
		elif car_frame.length() == 2:
			level = 2
		if level == 0 and a > 8.5: level = 1
		elif level == 1 and a < 6.5: level = 0
		elif level == 1 and a > 29.0: level = 2
		elif level == 2 and a < 26.0: level = 1
		tex_key = ["n", "nn" + side, "n" + side][level]
		residual = clampf(want_yaw - FRAME_YAW[tex_key], -9.0, 9.0)
	if tex_key != car_frame:
		car_frame = tex_key
		for sp in car_slices:
			sp.texture = car_tex[tex_key]
	var bounce := (sin(Time.get_ticks_msec() * 0.05) * 0.06 * shake) + (0.015 * sin(Time.get_ticks_msec() * 0.03) if v > 2.0 else 0.0)
	car.position = fr.pos + fr.right * x + Vector3.UP * bounce
	car.rotation = Vector3(0.0, -fr.heading - deg_to_rad(residual), -steer_vis * 0.05)
	shadow.position = fr.pos + fr.right * x + Vector3.UP * 0.04
	shadow.rotation.y = -fr.heading

	var rpm := 0.0
	if gear_high:
		rpm = clampf(v / HIGH_MAX, 0.0, 1.0)
	else:
		rpm = clampf(v / LOW_MAX, 0.0, 1.0)
	engine.rpm = lerpf(engine.rpm, rpm, 0.2)
	engine.skid = (0.6 if offroad and v > 5.0 else 0.0) + (absf(fr.curv) * v * 3.0 if v > 200.0 else 0.0)


func _crash(big: bool) -> void:
	engine.crash()
	shake = 1.0
	if big:
		spin_t = 1.6
		v *= 0.25
		x = clampf(x, -Track.ROAD_HALF + 2.0, Track.ROAD_HALF - 2.0) if absf(x) < 20.0 else signf(x) * 9.0
	else:
		v *= 0.4


func _update_traffic(delta: float) -> void:
	for car in traffic:
		car.s += car.v * delta
		if car.s > track.length - 5.0:
			car.s = track.length - 5.0
		var node: Sprite3D = car.node
		var ahead: float = car.s - s
		node.visible = ahead > -20.0 and ahead < 2400.0
		if node.visible:
			node.position = track.point(car.s, car.x)
		# rear-end / side-swipe
		if spin_t <= 0.0 and bump_t <= 0.0 and absf(ahead) < maxf(3.2, (v - car.v) * delta) and absf(car.x - x) < 2.2:
			bump_t = 0.8
			if v > car.v + 60.0:
				_crash(v > 300.0)
			else:
				v = car.v * 0.8
				engine.crash()
				shake = 0.6
			x += signf(x - car.x + 0.01) * 1.8


func _update_camera(_delta: float) -> void:
	var fc := track.frame(s - 7.0)
	var ft := track.frame(s + 40.0)
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.12
	var cam_pos: Vector3 = fc.pos + fc.right * (x * 0.85) + Vector3.UP * 3.3 + jitter
	var target: Vector3 = ft.pos + ft.right * (x * 0.55) + Vector3.UP * 1.0
	camera.look_at_from_position(cam_pos, target, Vector3.UP)
	var fr := track.frame(s)
	var roll := clampf(fr.curv * v * 1.2, -0.1, 0.1)
	camera.rotate_object_local(Vector3.FORWARD, roll)
	camera.fov = 56.0 + clampf(v / HIGH_MAX, 0.0, 1.0) * 16.0

	# horizon follows camera position + yaw only, and scrolls with heading
	horizon_pivot.position = camera.global_position
	horizon_pivot.rotation = Vector3(0, camera.global_rotation.y, 0)
	var scroll := clampf(0.2 + fr.heading * 0.23, 0.0, 0.4)

	# scenery zone: blend sky, fog and horizon art, and name the area on the HUD
	var z := zone_at(s)
	var zi := clampi(int(z), 0, 1)
	var zt := clampf(z - zi, 0.0, 1.0)
	horizon_mat.set_shader_parameter("tex_a", horizon_tex[zi])
	horizon_mat.set_shader_parameter("tex_b", horizon_tex[zi + 1])
	horizon_mat.set_shader_parameter("blend", zt)
	env.background_color = SKY[zi].lerp(SKY[zi + 1], zt)
	env.fog_light_color = FOG[zi].lerp(FOG[zi + 1], zt)
	var zn := roundi(z)
	if zn != zone_shown and hud != null:
		zone_shown = zn
		hud.set_zone_name(ZONE_NAMES[zn])
	horizon_mat.set_shader_parameter("scroll", scroll)
