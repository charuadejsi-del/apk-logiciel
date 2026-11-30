extends Node
## Original synthesized audio, generated locally without third-party recordings.
const RATE: int = 22050
var engine: AudioStreamPlayer
var music: AudioStreamPlayer
var ground: AudioStreamPlayer
var current_surface: int = -1
var surface_loops: Array[AudioStreamWAV] = []
var fx: AudioStreamPlayer
var clips: Dictionary = {}
var muted: bool = false
# Synthesis runs once per process: levels are rebuilt on every replay and regenerating ~0.5 M
# samples in GDScript each time caused a visible pause on phones.
static var _cache: Dictionary = {}

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	# Honour a saved mute before the very first sound of the session.
	var settings := ConfigFile.new()
	if settings.load("user://display.cfg") == OK:
		muted = bool(settings.get_value("audio", "muted", false))
	engine = _player(-20.0)
	music = _player(-16.0)
	fx = _player(-8.0)
	engine.stream = _wave("wind",2.0,true)
	ground = _player(-24.0)
	for surface: String in ["stone", "snow", "stone", "water", "snow", "ice"]:
		surface_loops.append(_wave(surface, 1.4, true))
	music.stream = _wave("music",8.0,true)
	for key: String in ["coin","boost","hit","finish","land"]:
		clips[key] = _wave(key,0.65 if key!="finish" else 1.6,false)
	clips["sting"] = _wave("sting", 2.2, false)
	clips["venice"] = _wave("venice", 3.4, false)
	if muted:
		music.volume_db = -80.0
		engine.volume_db = -80.0
	engine.play()
	music.play()

func _player(db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = db
	add_child(p)
	return p

func _wave(kind: String, duration: float, looping: bool) -> AudioStreamWAV:
	var key := "%s|%.2f|%s" % [kind, duration, looping]
	if not _cache.has(key):
		_cache[key] = _synth(kind, duration, looping)
	return _cache[key]

func _synth(kind: String, duration: float, looping: bool) -> AudioStreamWAV:
	var count: int = int(duration*RATE)
	var bytes := PackedByteArray()
	bytes.resize(count*2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261130
	var noise: float = 0.0
	var bass_noise: float = 0.0
	var notes: Array[float] = [261.63,329.63,392.0,523.25,293.66,349.23,440.0,587.33,329.63,392.0,493.88,659.25,293.66,349.23,440.0,392.0]
	for i: int in range(count):
		var t: float = float(i)/RATE
		var s: float = 0.0
		var env: float = minf(1.0,t*70.0)*maxf(0.0,1.0-t/duration)
		match kind:
			"wind":
				noise = lerpf(noise,rng.randf_range(-1.0,1.0),0.11)
				s = (noise*0.8+sin(TAU*73.0*t)*0.08)*minf(1.0,minf(t,duration-t)*18.0)
			"stone", "snow", "water", "ice":
				var white := rng.randf_range(-1.0, 1.0)
				noise = lerpf(noise, white, 0.27)
				bass_noise = lerpf(bass_noise, white, 0.048)
				var fade := minf(1.0, minf(t, duration - t) * 42.0)
				match kind:
					"stone":
						s = (noise * 0.66 + sin(TAU * 87.0 * t) * 0.16) * (0.77 + 0.23 * sin(TAU * 16.0 * t))
					"snow":
						s = noise * 0.38 + bass_noise * 0.96
					"water":
						s = (bass_noise * 1.15 + noise * 0.36) * (0.72 + 0.28 * sin(TAU * 3.0 * t))
					"ice":
						s = (white - bass_noise) * 0.24 + sin(TAU * 270.0 * t) * 0.04
				s *= fade
			"music":
				var step: int = int(t*4.0)%notes.size()
				var local: float = fmod(t,0.25)
				var note: float = notes[step]
				var pluck: float = minf(local*90.0,1.0)*exp(-local*7.0)
				s = (sin(TAU*note*local)+0.23*sin(TAU*note*2.0*local))*pluck*0.32
				s += sin(TAU*notes[step-step%4]*0.5*local)*pluck*0.17
				var beat: float=fmod(t,0.5)
				s+=sin(TAU*(55.0*beat+20.0*beat*beat))*exp(-beat*17.0)*0.32
				s+=rng.randf_range(-0.12,0.12)*exp(-local*40.0)
			"coin":
				s = sin(TAU*(780.0*t+650.0*t*t))*env*0.55
			"boost":
				s = (sin(TAU*(110.0*t+460.0*t*t))*0.6+rng.randf_range(-0.2,0.2))*env
			"hit":
				s = (sin(TAU*65.0*t)*0.65+rng.randf_range(-0.3,0.3))*env*exp(-t*4.0)
			"land":
				s=(sin(TAU*85.0*t)*0.5+rng.randf_range(-0.24,0.24))*env*exp(-t*8.0)
			"finish":
				var n: float = notes[mini(int(t*4.0),5)]
				s = sin(TAU*n*t)*env*0.45
			"sting":
				# Opening identity: water lapping under a rising four-bell motif.
				noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.05)
				s = noise * 0.55 * (0.6 + 0.4 * sin(TAU * 1.7 * t)) * minf(1.0, t * 4.0) * maxf(0.0, 1.0 - t / duration)
				var bells: Array[float] = [392.0, 523.25, 659.25, 783.99]
				for b: int in range(4):
					var start := 0.35 + b * 0.22
					if t >= start:
						var local := t - start
						s += (sin(TAU * bells[b] * local) + 0.35 * sin(TAU * bells[b] * 2.01 * local)) * exp(-local * 3.2) * 0.22
			"venice":
				# Venice signature for the campaign finale.
				var tune: Array[float] = [392.0, 493.88, 587.33, 783.99, 659.25, 587.33, 783.99, 987.77]
				var idx: int = mini(int(t / 0.32), tune.size() - 1)
				var local := t - float(idx) * 0.32
				var hold := 1.0 if idx < tune.size() - 1 else 2.2
				s = (sin(TAU * tune[idx] * local) + 0.3 * sin(TAU * tune[idx] * 2.0 * local)) * exp(-local * 2.6 / hold) * 0.34
				s += sin(TAU * tune[0] * 0.5 * t) * 0.10 * maxf(0.0, 1.0 - t / duration)
		bytes.encode_s16(i*2,int(clampf(s,-1.0,1.0)*32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	if looping:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
	return wav

func update_ride(speed: float, sector: int, grounded: bool, turbo: bool, finished: bool) -> void:
	if engine == null:
		return
	var audible := not muted and not finished
	engine.volume_db = -80.0 if not audible else lerpf(-29.0, -11.0, clampf(speed / 42.0, 0.0, 1.0))
	engine.pitch_scale = 0.85 + speed / 45.0
	if current_surface != sector:
		current_surface = sector
		ground.stream = surface_loops[sector]
		ground.play()
	ground.volume_db = lerpf(ground.volume_db, -15.0 if audible and grounded else -80.0, 0.16)
	ground.pitch_scale = 0.72 + speed / 64.0
	music.volume_db = -80.0 if muted else (-13.0 if turbo else -17.0)
func play_event(key: String) -> void:
	if fx == null or muted or not clips.has(key): return
	fx.stream = clips[key]
	fx.play()
func set_driving(active: bool) -> void:
	if engine != null:
		engine.stream_paused = not active
		music.stream_paused = not active
		ground.stream_paused = not active
		fx.stream_paused = not active

func set_muted(value: bool) -> void:
	muted = value
	if music != null:
		music.volume_db = -80.0 if muted else -16.0
		if muted: fx.stop()
