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
var ambience: AudioStreamPlayer
var ambience_db := -24.0
var ambience_trim := 0.0
var duck_time := 0.0
const AMBIENCES: Array[String] = ["amb_bells", "amb_market", "amb_canal", "amb_lanterns", "amb_lagoon"]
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
	clips["drop"] = _wave("drop", 0.7, false)
	clips["motif"] = _wave("motif", 2.4, false)
	clips["finale"] = _wave("finale", 4.2, false)
	clips["bell"] = _wave("bell", 3.0, false)
	clips["port_bell"] = _wave("port_bell", 2.0, false)
	clips["stamp"] = _wave("stamp", 0.7, false)
	clips["wake"] = _wave("wake", 0.9, false)
	clips["snow"] = _wave("snow", 1.1, false)
	clips["splash"] = _wave("splash", 0.6, false)
	clips["flap"] = _wave("flap", 0.8, false)
	clips["party"] = _wave("party", 8.0, true)
	clips["rattle"] = _wave("rattle", 1.2, true)
	ambience = _player(-80.0)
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
			"drop":
				# A single water drop: falling chirp then a soft splash.
				s = sin(TAU * (1400.0 * t - 1500.0 * t * t)) * exp(-t * 22.0) * 0.45
				noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.2)
				s += noise * exp(-maxf(t - 0.04, 0.0) * 14.0) * 0.25 * (1.0 if t >= 0.04 else 0.0)
			"motif", "finale":
				# Signature: three original notes (D5, A5, F#5). The finale repeats them over city bells.
				var motif: Array[float] = [587.33, 880.0, 739.99]
				for k: int in range(3):
					var start := float(k) * 0.34
					if t >= start:
						var local := t - start
						var hold := 2.6 if k == 2 else 1.2
						s += (sin(TAU * motif[k] * local) + 0.32 * sin(TAU * motif[k] * 2.0 * local)
							+ 0.12 * sin(TAU * motif[k] * 3.0 * local)) * exp(-local * 2.2 / hold) * 0.26
				if kind == "finale":
					for k: int in range(4):
						var start := 1.1 + float(k) * 0.55
						if t >= start:
							s += _bell(t - start, [392.0, 329.63, 293.66, 196.0][k]) * 0.20
			"port_bell":
				s = (_bell(t, 523.25) + _bell(maxf(t - 0.28, 0.0), 523.25) * (1.0 if t > 0.28 else 0.0)) * 0.35
			"stamp":
				s = (sin(TAU * 180.0 * t) * 0.6 + rng.randf_range(-0.3, 0.3)) * exp(-t * 30.0)
				s += sin(TAU * 1046.5 * t) * exp(-maxf(t - 0.08, 0.0) * 6.0) * 0.3 * (1.0 if t > 0.08 else 0.0)
			"wake", "snow", "splash":
				noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.08 if kind == "snow" else 0.3)
				var shape := sin(PI * clampf(t / duration, 0.0, 1.0))
				s = noise * shape * (0.7 if kind != "splash" else 1.0) * (exp(-t * 6.0) if kind == "splash" else 1.0)
			"flap":
				var beat := fmod(t, 0.11)
				s = rng.randf_range(-1.0, 1.0) * exp(-beat * 60.0) * 0.6 * maxf(0.0, 1.0 - t / duration)
			"rattle":
				var tick := fmod(t, 0.075)
				s = (rng.randf_range(-1.0, 1.0) * 0.5 + sin(TAU * 140.0 * t) * 0.3) * exp(-tick * 70.0)
			"party":
				# Festive loop: tambourine, plucked bass and a dancing melody in D.
				var step: int = int(t * 6.0) % 12
				var local: float = fmod(t, 1.0 / 6.0)
				var melody: Array[float] = [587.33, 659.25, 739.99, 880.0, 739.99, 659.25, 587.33, 493.88, 587.33, 739.99, 659.25, 587.33]
				s = sin(TAU * melody[step] * local) * exp(-local * 9.0) * 0.28
				s += sin(TAU * melody[step] * 1.5 * local) * exp(-local * 12.0) * 0.08
				var bass_step: int = int(t * 2.0) % 4
				s += sin(TAU * [146.83, 110.0, 123.47, 110.0][bass_step] * fmod(t, 0.5)) * exp(-fmod(t, 0.5) * 5.0) * 0.25
				s += rng.randf_range(-1.0, 1.0) * exp(-fmod(t + 0.083, 1.0 / 6.0) * 55.0) * 0.18
			"amb_bells", "amb_market", "amb_canal", "amb_lanterns", "amb_lagoon":
				noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.04)
				bass_noise = lerpf(bass_noise, rng.randf_range(-1.0, 1.0), 0.01)
				var fade := minf(1.0, minf(t, duration - t) * 8.0)
				match kind:
					"amb_market":
						# Murmur: band-limited noise with syllable-like gating.
						s = noise * (0.5 + 0.5 * absf(sin(TAU * 3.3 * t) * sin(TAU * 1.7 * t + 1.0))) * 1.2
					"amb_canal":
						s = bass_noise * 2.4 * (0.7 + 0.3 * sin(TAU * 0.6 * t)) + noise * 0.25
					"amb_lanterns":
						s = bass_noise * 1.6 + noise * 0.2
					"amb_lagoon":
						s = bass_noise * 2.0 + noise * 0.45 * (0.6 + 0.4 * sin(TAU * 0.3 * t))
					_:
						s = bass_noise * 1.4 + noise * 0.3
				s *= fade
			"bell":
				s = _bell(t, 293.66) * 0.5
		bytes.encode_s16(i*2,int(clampf(s,-1.0,1.0)*32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = bytes
	if looping:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
	return wav

## Inharmonic partials of a church bell (hum, prime, tierce, quint, nominal).
static func _bell(local: float, base: float) -> float:
	var partials: Array[float] = [0.5, 1.0, 1.183, 1.506, 2.0, 2.514]
	var gains: Array[float] = [0.35, 0.6, 0.45, 0.25, 0.5, 0.2]
	var out := 0.0
	for k: int in range(partials.size()):
		out += sin(TAU * base * partials[k] * local) * gains[k] * exp(-local * (0.9 + k * 0.6))
	return out * minf(1.0, local * 200.0)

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
func set_ambience(stage: int) -> void:
	if ambience == null:
		return
	ambience.stream = _wave(AMBIENCES[clampi(stage, 0, 4)], 6.0, true)
	ambience.volume_db = -80.0 if muted else ambience_db
	ambience.play()

## Under the Rialto gallery the square's ambience fades; leaving it, the bunting flaps.
var in_gallery := false
func set_gallery(inside: bool) -> void:
	if inside == in_gallery or ambience == null:
		return
	in_gallery = inside
	ambience_trim = -11.0 if inside else 0.0
	if not inside:
		play_event("flap")

## Leaves room for a danger cue (cart wheels, bells) by lowering the ambience briefly.
func duck(seconds: float) -> void:
	duck_time = seconds

func _process(delta: float) -> void:
	if ambience == null:
		return
	duck_time = maxf(0.0, duck_time - delta)
	var target := -80.0 if muted else ambience_db + ambience_trim - (8.0 if duck_time > 0.0 else 0.0)
	ambience.volume_db = lerpf(ambience.volume_db, target, minf(1.0, delta * 4.0))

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
		if ambience != null:
			ambience.stream_paused = not active

func set_muted(value: bool) -> void:
	muted = value
	if music != null:
		music.volume_db = -80.0 if muted else -16.0
		if muted: fx.stop()
