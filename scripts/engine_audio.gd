extends AudioStreamPlayer
## Tiny procedural engine + skid + crash synth, no audio files needed.

const RATE := 22050.0

var rpm := 0.0          # 0..1
var skid := 0.0         # 0..1 tyre / off-road noise
var _crash := 0.0
var _phase := 0.0
var _phase2 := 0.0
var _pb: AudioStreamGeneratorPlayback


func _ready() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.1
	stream = gen
	volume_db = -10.0
	play()
	_pb = get_stream_playback()


func crash() -> void:
	_crash = 1.0


func _process(_delta: float) -> void:
	if _pb == null:
		return
	var frames := _pb.get_frames_available()
	var f1 := 38.0 + rpm * 150.0
	var f2 := f1 * 1.5
	for i in frames:
		_phase = fmod(_phase + f1 / RATE, 1.0)
		_phase2 = fmod(_phase2 + f2 / RATE, 1.0)
		var saw := (_phase * 2.0 - 1.0) * 0.35
		var pulse := (0.18 if _phase2 < 0.3 else -0.18)
		var s := (saw + pulse) * (0.35 + rpm * 0.4)
		s += (randf() * 2.0 - 1.0) * (skid * 0.25 + _crash * 0.8)
		_crash = maxf(0.0, _crash - 1.0 / (RATE * 0.6))
		_pb.push_frame(Vector2(s, s))
