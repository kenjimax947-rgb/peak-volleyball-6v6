extends SceneTree
## Deterministic, offline preview using the same selected PCM, pitch and gain
## as the game. Run with --script qa/sound_bank.gd -- <absolute wav path>.
const Bank = preload("res://arena_audio.gd")
const RATE := Bank.RATE
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func bake() -> void:
	var bank := Bank.build_bank(PackedByteArray())
	var samples := PackedByteArray()
	for tag in bank:
		if Bank.FOLEY.has(tag):
			for take in bank[tag]: samples.append_array(take.data)
		else: samples.append_array(bank[tag].data)
	var out := FileAccess.open(Bank.CACHE, FileAccess.WRITE)
	check(out!=null,"Cannot write audio bank")
	if not out: return
	out.store_buffer(Bank.SIGNATURE.to_ascii_buffer())
	out.store_buffer(Bank.digest(samples))
	out.store_buffer(samples)
	out.close()
	check(Bank.read_cache()==samples,"Cache failed roundtrip")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--bake" in args:
		args.remove_at(args.find("--bake"))
		bake()
	var sound := Bank.new()
	var start := Time.get_ticks_msec()
	root.add_child(sound)
	print("Foley startup (ms): ",Time.get_ticks_msec()-start)
	sound._rng.seed = 712
	var level := {}
	for tag in Bank.FOLEY:
		var unique := {}
		var total := 0.0
		var rendered := PackedByteArray()
		for wav in Bank._clips[tag]:
			var pcm: PackedByteArray = wav.data
			if Bank.IMPACTS.has(tag):rendered.append_array(pcm)
			unique[hash(pcm)] = true
			check(pcm.decode_s16(0)==0 and pcm.decode_s16(pcm.size()-2)==0,"Bad edge: "+tag)
			var peak := 0
			var energy := 0.0
			var onset := -1
			var tail := 0.0
			for i in range(0,pcm.size(),2):
				var sample := pcm.decode_s16(i)
				peak = maxi(peak,absi(sample))
				energy += float(sample)*sample
				if onset<0 and absi(sample)>3400:onset=i>>1
				if i>=int(.19*RATE)*2:tail+=float(sample)*sample
			check(peak>28000 and peak<=30000,"Out of range: "+tag)
			if tag in ["hammer","roof","slam"]:
				check(onset>=0 and onset<.0015*RATE,"Late contact: "+tag)
				check(tail/energy<.03 and tail/energy>.00001,"Room decay: "+tag)
			total += energy/1073741824.0
		check(unique.size()==Bank.FOLEY[tag][0],"Repeated sample: "+tag)
		if Bank.IMPACTS.has(tag):
			check(rendered==Bank.IMPACTS[tag].data,"Wrong impact samples: "+tag)
		level[tag] = linear_to_db(sqrt(total/(unique.size()*RATE*0.10))) + Bank.FOLEY[tag][2]
	print("Energy, 100ms equivalent dBFS: ",level)
	check(level.smash>level.spike+1.0 and level.spike>level.step+9.0,"Poor dynamic contrast")
	check(level.hammer>level.smash+1.3 and level.slam>level.land+4.0 and level.roof>level.land+3.0,"Hard hits lack contrast")
	# At the net a block can sound on the very same mix buffer as a hit.
	# Bound these pairs independently of take, phase and playback rate.
	for tag in ["roof","slam"]:
		var pair := 30000./32768.*(db_to_linear(Bank.FOLEY.hammer[2])+db_to_linear(Bank.FOLEY[tag][2]))
		check(pair<.98,"Too little simultaneous contact headroom: "+tag)
	var mix := PackedFloat32Array()
	mix.resize(RATE*11)
	var schedule := [
		[0.1,"step",0.46],[0.56,"step",0.44],[1.06,"step",0.49],[1.47,"step",0.58],
		[1.8,"step",0.71],[2.1,"step",0.78],[2.35,"step",0.97],[2.56,"brake",0.82],
		[2.99,"spike",0.88],[3.36,"land",0.81],[3.97,"tip",0.9],[4.58,"spike",1.0],
		[5.24,"smash",1.0],[5.62,"land",1.0],[6.15,"step",0.9],[6.35,"brake",1.0],
		[6.76,"smash",1.0],[6.8,"block",0.86],[7.11,"land",1.0],[7.16,"floor",1.0],
		[7.16,"whistle",0.76],[7.16,"cheer",0.81],
		[8.56,"hammer",1.0],[8.805,"slam",1.0],[8.84,"land",1.0],
		[9.54,"hammer",1.0],[9.59,"roof",1.0],[9.78,"slam",1.0],
		[9.78,"whistle",0.76],[9.78,"cheer",0.81]]
	var prev: AudioStreamWAV
	for item in schedule:
		sound.play_cue(item[1],item[2])
		var voice: AudioStreamPlayer = sound._voices[sound._next-1]
		check(voice.stream!=prev,"Identical consecutive take")
		prev = voice.stream
		var pcm := prev.data
		var offset := int(item[0]*RATE)
		var gain := db_to_linear(voice.volume_db)/32768.0
		for i in range(mix.size()-offset):
			var frame := i*voice.pitch_scale
			var j := int(frame)*2
			if j+3>=pcm.size():break
			mix[offset+i] += lerpf(pcm.decode_s16(j),pcm.decode_s16(j+2),frame-int(frame))*gain
	sound.set_enabled(false)
	var old := sound._next
	for tag in ["smash","hammer","slam","roof"]:sound.play_cue(tag,1.0)
	check(sound._next==old,"Mute failed")
	for voice in sound._voices:check(not voice.playing,"Voice not stopped")
	var peak := 0.0
	var data := PackedByteArray()
	data.resize(mix.size()*2)
	for i in range(mix.size()):
		peak = maxf(peak,absf(mix[i]))
		data.encode_s16(2*i,roundi(32767.0*clampf(mix[i],-1.0,1.0)))
	print("Mix peak dBFS: ",linear_to_db(peak))
	check(peak<.94,"Insufficient mix headroom")
	if args.size()>0:
		var preview := AudioStreamWAV.new()
		preview.format = AudioStreamWAV.FORMAT_16_BITS
		preview.mix_rate = RATE
		preview.data = data
		check(preview.save_to_wav(args[0])==OK,"Failed to export")
	sound.silence()
	sound.free()
	# Allow the audio thread to release the stopped playback handles.
	var deadline:=Time.get_ticks_msec()+140
	while Time.get_ticks_msec()<deadline:
		OS.delay_msec(4)
		await process_frame
	quit(1 if failed else 0)

