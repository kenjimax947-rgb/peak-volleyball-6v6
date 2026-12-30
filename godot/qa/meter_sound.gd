extends SceneTree
## Run with --headless --script qa/meter_sound.gd after importing.
const Sound = preload("res://arena_audio.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func run() -> void:
	var audio := Sound.new()
	root.add_child(audio)
	audio.play_cue("hammer")
	var strike := audio._voices[0]
	var tones := {}
	var last_gain := -100.
	for speed in [42.,65.,90.,108.]:
		audio.play_spike_meter(speed)
		var voice := audio._voices[audio._next-1]
		var data: PackedByteArray = voice.stream.data
		tones[hash(data)] = true
		var onset := -1
		var peak := 0
		for i in range(0,data.size(),2):
			var sample := absi(data.decode_s16(i))
			peak = maxi(peak,sample)
			if onset < 0 and sample > 100: onset = i >> 1
		check(onset >= .049*Sound.RATE and onset < .052*Sound.RATE,"strike onset masked")
		check(peak == 30000 and data.decode_s16(data.size()-2) == 0,"level or tail")
		check(voice.volume_db > last_gain and voice.volume_db <= -11.5,"gain")
		last_gain = voice.volume_db
		print(speed," km/h  ",voice.volume_db," dB  pitch ",voice.pitch_scale)
	check(tones.size()==4 and strike.playing and strike.stream in Sound._clips.hammer,"voice collision or repeated tone")
	audio.set_enabled(false)
	var slot := audio._next
	audio.play_spike_meter(115.)
	check(slot == audio._next,"muted playback")
	for voice in audio._voices: check(not voice.playing,"mute left active voices")
	audio.set_enabled(true)
	audio.play_spike_meter(115.)
	check(audio._voices[slot].playing,"unmute")
	audio.silence()
	for voice in audio._voices: check(voice.stream == null,"silence retained voices")
	# Let the mixer release its stopped streams before tearing down the tree.
	audio.free()
	var deadline := Time.get_ticks_msec()+160
	while Time.get_ticks_msec()<deadline:
		OS.delay_msec(4)
		await process_frame
	print("Meter audio failures: ",failures)
	quit(1 if failures else 0)
