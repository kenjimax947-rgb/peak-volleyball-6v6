extends Node
## Load cached court Foley once, or synthesize it if the cache is missing.
## Bump the signature and regenerate with qa/sound_bank.gd -- --bake after
## changing synthesis, sample layout or rate. No gameplay writes required.

const CACHE := "res://assets/court.pcm"
const SIGNATURE := "VBFX04"
const RATE := 24000
const POOL_SIZE := 10
# See qa/build_force.py. All takes have the same 100 ms equivalent energy
# before gain, so switching timbre never resets the loudness curve.
const STRIKES := preload("res://assets/heavy/force.wav")
const FORCE_LAYERS := 15
const FORCE_TAKES := 4
const FORCE_LEVEL_DB := -12.
static var _strikes: Array[AudioStreamWAV] = []
# One uncompressed WAV per action. Each holds the takes back to back, so
# a hard hit still uses a single voice, with no delay between its layers.
const IMPACTS := {
	"spike": preload("res://assets/heavy/spike.wav"),
	"smash": preload("res://assets/heavy/smash.wav"),
	"hammer": preload("res://assets/heavy/hammer.wav"),
	"roof": preload("res://assets/heavy/roof.wav"),
	"slam": preload("res://assets/heavy/slam.wav"),
}
const SERVE_CROWD := [
	preload("res://assets/stands/serve1.ogg"),
	preload("res://assets/stands/serve2.ogg"),
]
const POINT_CROWD := [
	preload("res://assets/stands/point1.ogg"),
	preload("res://assets/stands/point2.ogg"),
]
# body pitch, resonant tail, air burst length, dry contact, upper mode, gain
const CONTACT := {
	"serve": [141.0, 0.051, 0.012, 0.79, 0.49, -9.0],
	"dig": [171.0, 0.044, 0.020, 0.48, 0.39, -11.0],
	"set": [275.0, 0.021, 0.008, 0.43, 0.22, -14.0],
	"tip": [205.0, 0.027, 0.010, 0.37, 0.38, -13.5],
	"block": [156.0, 0.038, 0.011, 1.06, 0.67, -9.0],
	"floor": [101.0, 0.078, 0.006, 0.55, 0.59, -10.0],
}
const AMBIENCE := {
	"net": [0.275, -15.5],
	"whistle": [0.395, -22.0],
	"cheer": [1.505, -17.5],
	"click": [0.065, -18.0],
}
# Number of distinct takes, duration, peak gain. Movement has headroom
# for the simultaneous ball strike, blocks and the scoring whistle.
const FOLEY := {
	"step": [5, 0.205, -18.0],
	"brake": [3, 0.236, -16.5],
	"land": [3, 0.309, -13.0],
	"spike": [3, 0.365, -5.2],
	"smash": [3, 0.405, -3.9],
	"hammer": [4, 0.525, -3.55],
	"roof": [4, 0.384, -8.20],
	"slam": [4, 0.481, -8.05],
}
static var _clips := {}
static var _meter_tones: Array[AudioStreamWAV] = []
var _take := {}
var _voices: Array[AudioStreamPlayer] = []
var _stand := AudioStreamPlayer.new()
var _crowd_take := [0,0]
var _next := 0
var _enabled := true
var _rng := RandomNumberGenerator.new()


static func layout() -> Array:
	var entries := []
	for tag in CONTACT: entries.append([tag, 0.37])
	for tag in AMBIENCE: entries.append([tag, AMBIENCE[tag][0]])
	for tag in FOLEY:
		for k in range(FOLEY[tag][0]): entries.append([tag, FOLEY[tag][1]])
	return entries


static func digest(samples: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(samples)
	return ctx.finish()


static func read_cache() -> PackedByteArray:
	var empty := PackedByteArray()
	if not FileAccess.file_exists(CACHE): return empty
	var file := FileAccess.open(CACHE, FileAccess.READ)
	if not file: return empty
	var expected := 0
	for entry in layout(): expected += 2*int(entry[1]*RATE)
	if file.get_length() != SIGNATURE.length()+32+expected: return empty
	if file.get_buffer(SIGNATURE.length()).get_string_from_ascii()!=SIGNATURE: return empty
	var checksum := file.get_buffer(32)
	var samples := file.get_buffer(expected)
	return samples if samples.size()==expected and digest(samples)==checksum else empty


static func build_bank(samples: PackedByteArray) -> Dictionary:
	var bank := {}
	var noise := RandomNumberGenerator.new()
	noise.seed = 739841
	var offset := 0
	for entry in layout():
		var tag: String = entry[0]
		var duration: float = entry[1]
		var clip: AudioStreamWAV
		if samples.is_empty():
			clip = _foley(tag,duration,noise) if FOLEY.has(tag) else _synth(tag,duration,noise)
		else:
			var end := offset+2*int(duration*RATE)
			clip = _wav(samples.slice(offset,end))
			offset = end
		if FOLEY.has(tag):
			if not bank.has(tag): bank[tag] = []
			bank[tag].append(clip)
		else: bank[tag] = clip
	return bank


static func _add_impacts(bank: Dictionary) -> void:
	# Keep the dry bank separate for --bake, and as a fallback for an
	# accidental trim or conversion to compressed audio on reimport.
	for tag in IMPACTS:
		var pack: AudioStreamWAV = IMPACTS[tag]
		var count: int = FOLEY[tag][0]
		var stride := 2 * int(RATE * FOLEY[tag][1])
		var samples := pack.data
		if pack.format != AudioStreamWAV.FORMAT_16_BITS or pack.stereo or pack.mix_rate != RATE or samples.size() != count * stride:
			push_warning("Invalid impact WAV import: " + tag)
			continue
		for i in count:
			bank[tag][i] = _wav(samples.slice(i * stride, (i + 1) * stride))


func _ready() -> void:
	if _clips.is_empty():
		_clips = build_bank(read_cache())
		_add_impacts(_clips)
	if _strikes.is_empty():
		var stride := 2 * int(.6 * RATE)
		var pcm := STRIKES.data
		if STRIKES.format == AudioStreamWAV.FORMAT_16_BITS and not STRIKES.stereo and STRIKES.mix_rate == RATE and pcm.size() == stride * FORCE_LAYERS * FORCE_TAKES:
			for i in FORCE_LAYERS * FORCE_TAKES:
				_strikes.append(_wav(pcm.slice(i * stride, (i + 1) * stride)))
		else:
			push_warning("Invalid force bank import, using dry contact levels")
	if _meter_tones.is_empty():
		for tier in 4: _meter_tones.append(_meter_tone(tier))
	_stand.name = "Grandstand"
	add_child(_stand)
	for i in range(POOL_SIZE):
		var voice := AudioStreamPlayer.new()
		voice.name = "CourtVoice%d" % i
		add_child(voice)
		_voices.append(voice)


func set_enabled(value: bool) -> void:
	_enabled = value
	if not _enabled:
		stop_crowd()
		for voice in _voices:
			voice.stop()


func stop_crowd() -> void:
	_stand.stop()


func crowd(team: int, point: bool) -> void:
	# A single independent stereo voice. A service fault can replace a
	# short reaction instantly without cutting off the referee or ball.
	if not _enabled: return
	var takes := POINT_CROWD if point else SERVE_CROWD
	var slot := int(point)
	_stand.stream = takes[_crowd_take[slot]]
	_crowd_take[slot] = (_crowd_take[slot]+1)%takes.size()
	_stand.volume_db = (-10.5 if point else -14.5) - (1.8 if team==1 else 0.)
	_stand.pitch_scale = _rng.randf_range(.975,1.025)
	_stand.play()


func _next_voice() -> AudioStreamPlayer:
	for i in range(POOL_SIZE):
		var slot := (_next+i) % POOL_SIZE
		if not _voices[slot].playing:
			_next = slot
			break
	var voice := _voices[_next]
	_next = (_next + 1) % POOL_SIZE
	return voice


# Separate from the cached court recordings. Keep the first 50 ms clear
# for the ball, then step up a plucked fifth and octave on faster shots.
static func _meter_tone(tier: int) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(.46 * RATE))
	var root_hz := 587.33 * pow(2.0, tier / 12.0)
	_mode(samples, .050, root_hz, .052, .76, -.10)
	_mode(samples, .050, 3.03 * root_hz, .012, .25, -.06)
	if tier >= 1: _mode(samples, .106, 1.5 * root_hz, .063, .73, -.08)
	if tier >= 2: _mode(samples, .052, .25 * root_hz, .058, .40, .36)
	if tier >= 3: _mode(samples, .176, 2.0 * root_hz, .069, .68, -.04)
	var peak := .001
	for i in samples.size():
		samples[i] *= minf(1., (samples.size()-1-i)/340.)
		peak = maxf(peak, absf(samples[i]))
	return _encode(samples, peak)


func play_spike_meter(kmh: float) -> void:
	if not _enabled or _voices.is_empty() or not is_finite(kmh): return
	var tier := int(kmh >= 65.) + int(kmh >= 90.) + int(kmh >= 108.)
	var amount := smoothstep(40., 125., kmh)
	var voice := _next_voice()
	voice.stream = _meter_tones[tier]
	voice.volume_db = lerpf(-16.5, -11.5, amount)
	voice.pitch_scale = lerpf(.95, 1.05, amount)
	voice.play()


func play_strike(newtons: float, distance_gain: float = 1.) -> void:
	if not _enabled or _voices.is_empty() or distance_gain <= 0. or not is_finite(newtons): return
	if _strikes.is_empty():
		play_cue("hammer" if newtons > 700. else "spike", distance_gain * clampf(newtons / 850., .15, 1.))
		return
	var take := (int(_take.get("force", -1)) + _rng.randi_range(1, FORCE_TAKES - 1)) % FORCE_TAKES
	_take.force = take
	var layer := clampi(roundi((newtons - 250.) / 50.), 0, FORCE_LAYERS - 1)
	var voice := _next_voice()
	voice.stream = _strikes[layer * FORCE_TAKES + take]
	# Keep the typical 550-800 N range responsive. Above 800 N there is
	# still room for exceptional hits, with a gradual approach to the limit.
	var level := -23. + 19. * pow(clampf(newtons / 800., 0., 1.), 1.38)
	level += 1.9 * (1. - exp(-maxf(0., newtons - 800.) / 180.))
	voice.pitch_scale = 1.11 - .25 * clampf((newtons - 200.) / 800., 0., 1.)
	# A lower note lasts longer. Compensate for its extra duration.
	voice.volume_db = level - FORCE_LEVEL_DB + linear_to_db(distance_gain * sqrt(voice.pitch_scale))
	voice.play()


func play_cue(tag: String, power: float = 1.0) -> void:
	if tag in ["dive", "body"]: tag = "dig"
	if not _enabled or power <= 0.0 or not _clips.has(tag) or _voices.is_empty():
		return
	var voice := _next_voice()
	var amount := clampf(power, 0.0, 1.0)
	if FOLEY.has(tag):
		var count: int = FOLEY[tag][0]
		var index := (int(_take.get(tag, -1)) + _rng.randi_range(1, count-1)) % count
		_take[tag] = index
		voice.stream = _clips[tag][index]
		var foot := tag in ["step", "brake", "land"]
		voice.volume_db = FOLEY[tag][2] + linear_to_db(pow(amount, 0.8 if foot else 0.6))
		voice.pitch_scale = (0.89 + 0.12*amount if foot else 1.08 - 0.08*amount) + _rng.randf_range(-0.035, 0.035)
	else:
		var impact := CONTACT.has(tag)
		var gain: float = CONTACT[tag][5] if impact else AMBIENCE[tag][1]
		var spread := 0.055 if impact else 0.015
		voice.stream = _clips[tag]
		voice.volume_db = gain + linear_to_db(maxf(0.01, sqrt(amount)))
		voice.pitch_scale = (0.89 + amount*0.13 if impact else 1.0) + _rng.randf_range(-spread, spread)
	voice.play()


static func _synth(tag: String, duration: float, noise: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(duration * RATE)
	var dry := PackedFloat32Array()
	dry.resize(n)
	var mode: Array = CONTACT.get(tag, [])
	var body := 0.0
	var bright := 0.0
	var phase := 0.0
	var dt := 1.0 / RATE
	for i in range(n):
		var t := i * dt
		var white := noise.randf_range(-1.0, 1.0)
		body += (white - body) * 0.047
		bright += (white - bright) * 0.43
		var band := bright - body
		var sample := 0.0
		if not mode.is_empty():
			var pitch: float = mode[0]
			phase += TAU * dt * pitch * (1.0 + 0.55 * exp(-t * 130.0))
			sample = sin(phase) * exp(-t / float(mode[1]))
			sample += sin(phase * 2.43) * exp(-t * 52.0) * float(mode[4])
			sample += (band + white * 0.44) * exp(-t / float(mode[2])) * float(mode[3])
			if tag == "floor":
				sample += sin(TAU * t * 73.0) * 0.37 * exp(-t * 13.0)
			if tag == "set":
				sample += (white + sin(phase * 1.63)) * 0.28 * exp(-absf(t - 0.019) * 212.0)
		else:
			match tag:
				"click":
					sample = (sin(TAU*865.0*t) + 0.27*band) * exp(-t*120.0)
				"net":
					sample = band * (0.44+absf(sin(98.0*t))) * exp(-t*17.0)
					sample += 0.23 * sin(1077.0*t + 3.6*sin(87.0*t)) * exp(-t*19.0)
				"whistle":
					var freq := 2330.0 - 180.0*exp(-t*59.0) + 18.0*sin(33.0*t)
					phase += TAU * dt * freq
					var air := smoothstep(0.0,0.025,t) * (1.0-smoothstep(0.228,0.312,t))
					sample = air * (sin(phase) + 0.25*sin(phase*1.029) + 0.29*band) * (0.85+0.15*sin(133.0*t))
				"cheer":
					var rise := smoothstep(0.0,0.158,t) * (1.0-smoothstep(0.45,1.48,t))
					var crowd := 3.0 * body + 0.57*band
					for k in range(5):
						var hz := 335.0 + k * 67.2
						crowd += 0.072*sin(TAU*hz*t + 4.0*sin((35.0+k*6.4)*t+k))
					sample = rise * (crowd + 0.16*white*pow(absf(cos(52.0*t)), 6))
		dry[i] = sample * minf(t * 2300.0, 1.0)
	# Early reflections and a short, diffuse tail. The final fade suppresses
	# discontinuities even when consecutive bounces play at different speeds.
	if tag in ["dig","tip","block","set","serve"]:
		# Damped ball skin and brief hand contact keep the softer touches
		# related to the spike without giving a tip its low-end weight.
		_texture(dry,noise,0.0,0.0007,0.008,1.3,0.52)
		_texture(dry,noise,0.002,0.0015,0.018,1.6,0.23)
		_mode(dry,0.0008,772,0.008,0.44,0.42)
		_mode(dry,0.003,144,0.028,0.52,0.31)
	var wet := PackedFloat32Array()
	wet.resize(n)
	var peak := 0.001
	for i in range(n):
		var s := dry[i]
		if tag != "click":
			if i >= 773:
				s += 0.162 * wet[i-773]
			if i >= 1217:
				s += 0.137 * wet[i-1217]
			if i >= 1901:
				s -= 0.094 * wet[i-1901]
		wet[i] = s * minf(1.0, float(n-1-i)/340.0)
		peak = maxf(peak, absf(wet[i]))
	return _encode(wet, peak)


static func _encode(wet: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var n := wet.size()
	var pcm := PackedByteArray()
	pcm.resize(2*n)
	for i in range(n):
		pcm.encode_s16(2*i, roundi(30000.0 * wet[i]/peak))
	return _wav(pcm)


static func _wav(pcm: PackedByteArray) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.mix_rate = RATE
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.stereo = false
	clip.data = pcm
	return clip


# Integrate falling resonance frequency. The higher modes die early so the
# leading edge stays sharp and the tail never resolves into a musical note.
static func _mode(buf: PackedFloat32Array, start: float, hz: float, decay: float,
		gain: float, bend: float = 0.15) -> void:
	var offset := int(start * RATE)
	for i in range(mini(buf.size()-offset, int(6.5*decay*RATE))):
		var t := float(i)/RATE
		var cycles := hz*(t + 0.007*bend*(1.0-exp(-t/0.007)))
		buf[offset+i] += gain*sin(TAU*cycles)*exp(-t/decay)


# Filtered aperiodic excitation, with separate attack and decay for the soft
# heel, tread edges, palm slap and delayed finger contact.
static func _texture(buf: PackedFloat32Array, rng: RandomNumberGenerator, start: float,
		rise: float, fall: float, gain: float, cutoff: float) -> void:
	var offset := int(start * RATE)
	var low := 0.0
	var mid := 0.0
	for i in range(mini(buf.size()-offset, int(5.8*fall*RATE))):
		var t := float(i)/RATE
		mid += cutoff*(rng.randf_range(-1.0,1.0)-mid)
		low += 0.045*(mid-low)
		buf[offset+i] += (mid-low)*gain*minf(1.0,t/rise)*exp(-t/fall)


static func _power_contact(tag: String, buf: PackedFloat32Array, rng: RandomNumberGenerator, pitch: float) -> void:
	# The first 2 ms locate the collision. Layers only follow it so that
	# playing a cue on a recorded contact frame works in slow motion too.
	var lag := rng.randf_range(.0027,.0047)
	_texture(buf,rng,.0,.00022,.0048,1.84,.86)
	_texture(buf,rng,.0009,.00074,.018,2.56,.26)
	_mode(buf,.00042,924*pitch,.0061,.49,.51)
	_mode(buf,.00112,587*pitch,.0097,.45,.37)
	match tag:
		"hammer":
			# A cupped palm, successive fingers, then the compressed ball
			# releasing at a lower pitch. Keep the low push out of soft hits.
			_texture(buf,rng,lag,.00023,.0083,2.16,.84)
			_texture(buf,rng,lag+.002,.0014,.018,2.54,.49)
			_texture(buf,rng,.012,.003,.015,1.32,.51)
			_texture(buf,rng,.003,.004,.032,2.64,.139)
			_mode(buf,.00072,318*pitch,.013,.87,.71)
			_mode(buf,lag,207*pitch,.024,.57,.76)
			_mode(buf,.0017,124*pitch,.033,1.23,.78)
			_mode(buf,.0046,71*pitch,.043,1.14,.87)
			_mode(buf,.010,92*pitch,.034,.48,-.33)
		"roof":
			# Hands at a block are spread. A second group of fingers
			# catches the rebounding ball just after the first palm.
			var offset := rng.randf_range(.0084,.0143)
			_texture(buf,rng,lag,.0003,.0073,1.28,.67)
			_texture(buf,rng,offset,.00048,.0107,2.24,.76)
			_texture(buf,rng,offset+.004,.001,.022,1.68,.285)
			_mode(buf,.0013,193*pitch,.019,.84,.62)
			_mode(buf,.0025,114*pitch,.025,.78,.5)
			_mode(buf,offset,418*pitch,.0094,.66,.51)
			_mode(buf,offset+.002,147*pitch,.022,.82,.5)
		"slam":
			# Ball shell and floorboard flex have separate decay times.
			# Do not bake another bounce into the clip; physics owns it.
			_texture(buf,rng,.00032,.001,.013,2.15,.61)
			_texture(buf,rng,lag,.002,.028,2.13,.18)
			_texture(buf,rng,.014,.012,.047,1.22,.106)
			_mode(buf,.0009,356*pitch,.012,.56,.26)
			_mode(buf,.0015,194*pitch,.021,.81,.37)
			_mode(buf,.0021,133*pitch,.042,.84,.52)
			_mode(buf,.0018,85*pitch,.047,1.12,.50)
			_mode(buf,.0068,61*pitch,.050,.73,.23)
			_mode(buf,.010,248*pitch,.016,.27,.15)
	# Short, diffuse gym response after the direct sound. The denser
	# first reflections are shared with the rest of the court Foley.
	_texture(buf,rng,.019,.014,.066,.79,.32)
	_texture(buf,rng,.048,.023,.095,.53,.14)


static func _foley(tag: String, duration: float, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var buf := PackedFloat32Array()
	buf.resize(int(duration * RATE))
	var pitch := rng.randf_range(0.94,1.06)
	var special := tag in ["hammer","roof","slam"]
	var attack := special or tag in ["spike", "smash"]
	if special:
		_power_contact(tag,buf,rng,pitch)
	elif attack:
		var hard := tag == "smash"
		var lag := rng.randf_range(0.003,0.0055)
		# Palm, fingers and the ball skin snap within a few milliseconds.
		_texture(buf,rng,0.0,0.00021,0.005,1.97,0.91)
		_texture(buf,rng,lag,0.0002,0.012,1.36 if hard else 0.89,0.78)
		_texture(buf,rng,0.001,0.0012,0.025,1.75,0.25)
		_texture(buf,rng,0.024,0.011,0.089,0.50,0.31)
		_texture(buf,rng,lag+.0013,.002,.025,1.87 if hard else 1.34,.195)
		_mode(buf,0.0005,1086*pitch,0.0068,0.59,0.52)
		_mode(buf,0.0011,861*pitch,0.011,0.43,0.34)
		_mode(buf,lag,611*pitch,0.009,0.58,0.24)
		_mode(buf,0.001,282*pitch,0.019,0.52,0.71)
		_mode(buf,0.002,149*pitch,0.032,0.59,0.58)
		_mode(buf,0.005,81*pitch,0.052 if hard else 0.04,0.83 if hard else 0.52,0.66)
	else:
		# Wood resonance under a rubber sole. The heel and forefoot do not
		# strike in unison. Landing adds a second, slightly offset foot.
		var landing := tag == "land"
		var brake := tag == "brake"
		var delay := rng.randf_range(0.028,0.065)
		var contact := rng.randf_range(0.007,0.015)
		_texture(buf,rng,0.0,contact,0.027,0.33,0.32)
		_mode(buf,contact,96*pitch,0.029,0.58,0.48)
		_mode(buf,contact+0.001,184*pitch,0.013,0.36)
		_mode(buf,contact+0.002,316*pitch,0.008,0.18)
		_texture(buf,rng,contact,0.0024,0.018,1.6,0.10)
		_texture(buf,rng,contact+0.003,0.0023,0.009,0.25,0.54)
		_mode(buf,delay,127*pitch,0.021,0.30 if landing else 0.22)
		_texture(buf,rng,delay,0.0015,0.013,rng.randf_range(0.55,1.04),0.20)
		_texture(buf,rng,delay,0.009,0.049,0.19,0.29)
		if landing:
			_mode(buf,contact+0.005,72*pitch,0.042,0.50,0.3)
			_mode(buf,delay,88*pitch,0.031,0.63)
			_texture(buf,rng,delay,0.0009,0.021,1.08,0.32)
		if brake or landing:
			# Uneven slip and grip, never a repeating oscillator.
			var at := 0.012
			for j in range(6 if brake else 3):
				at += rng.randf_range(0.009,0.018)
				_texture(buf,rng,at,0.003,0.016,rng.randf_range(0.27,0.63),0.41)
				_mode(buf,at,pitch*rng.randf_range(589,872),0.005,0.092)
	# Soft-knee compression before reflections. The short diffuse response
	# is much quieter for footsteps heard from the player's own perspective.
	var wet := PackedFloat32Array()
	wet.resize(buf.size())
	var room := 1.04 if special else 1.23 if attack else 0.52
	var peak := 0.001
	var filtered := 0.0
	for i in range(buf.size()):
		var s := tanh(buf[i]*(1.42 if special else 1.14 if attack else 1.33))
		var reflected := 0.0
		if i >= 405: reflected += 0.16*wet[i-405]
		if i >= 731: reflected -= 0.14*wet[i-731]
		if i >= 1103: reflected += 0.12*wet[i-1103]
		if i >= 1517: reflected -= 0.11*wet[i-1517]
		if i >= 2011: reflected += 0.068*wet[i-2011]
		filtered += 0.62*(reflected-filtered)
		var sample := s+room*filtered
		if special:
			# Keep the release quieter than the initial contact even if
			# low resonances from a reflection happen to add in phase.
			var force := 1.61 if tag=="hammer" else 1.34
			sample = tanh(force*sample)*(1.-.33*smoothstep(.016,.071,float(i)/RATE))
		elif tag=="smash":
			sample = tanh(1.03*sample)*(1.-.15*smoothstep(.012,.057,float(i)/RATE))
		wet[i] = sample * minf(1.0,float(buf.size()-1-i)/420.0)
		peak = maxf(peak,absf(wet[i]))
	if attack:
		# Suppress near-Nyquist transients from soft saturation before
		# resampling to the device rate. A centred kernel adds no latency.
		var prior := wet[0]
		peak = .001
		for i in range(1,wet.size()-1):
			var current := wet[i]
			wet[i] = .56*current+.22*(prior+wet[i+1])
			prior = current
			peak = maxf(peak,absf(wet[i]))
	return _encode(wet, peak)


func silence() -> void:
	_enabled = false
	stop_crowd()
	_stand.stream = null
	for voice in _voices:
		voice.stop()
		voice.stream = null
