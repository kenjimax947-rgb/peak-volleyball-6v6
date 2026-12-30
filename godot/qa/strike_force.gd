extends "res://qa/fixture.gd"
## --headless --fixed-fps 60 --script qa/strike_force.gd -- <optional WAV path>
const RATE:=24000
const FORCES:=[300,450,550,650,750,800,900,1050]
const SLOT:=18000

func contact(n:int,distance:float=0.)->Dictionary:
    # Hold exit speed constant within each group. Only the incoming
    # velocity distinguishes the last four full-power strikes.
    var v:=Vector3.FORWARD*(22. if n<750 else 29.)
    var incoming:=v-Vector3.FORWARD*(n/27.)
    var fx:Dictionary=g._contact_event({
        "move":"spike","take":"power" if n>=650 else "spike","q":.9,
        "id":g.active if distance==0. else (g.active+1)%6,
        "at":g.human.position+Vector3.FORWARD*distance,"v":v,"incoming":incoming})
    g.spike_meter.record(incoming,v,"")
    check(absf(fx.get("newtons",-1.)-g.spike_meter.force_n)<.01,"same force as meter")
    return fx

func render(voice:AudioStreamPlayer,data:PackedByteArray,start:int)->Vector2:
    var wav:AudioStreamWAV=voice.stream
    check(wav.mix_rate==RATE and not wav.stereo and wav.format==AudioStreamWAV.FORMAT_16_BITS,"strike format")
    var pcm:=wav.data
    var gain:=db_to_linear(voice.volume_db)/32768.
    var total:=0.
    var bass:=0.
    var low:=0.
    var peak:=0.
    for i in range(SLOT-1200):
        var frame:=i*voice.pitch_scale
        var j:=2*int(frame)
        if j+3>=pcm.size():break
        var x:=lerpf(pcm.decode_s16(j),pcm.decode_s16(j+2),frame-int(frame))*gain
        low+=.046*(x-low) # ~180 Hz low-pass at 24 kHz
        total+=x*x
        bass+=low*low
        peak=maxf(peak,absf(x))
        data.encode_s16(2*(start+i),roundi(clampf(x,-1.,1.)*32767.))
    check(peak>0. and peak<1.,"audible strike with headroom")
    return Vector2(linear_to_db(sqrt(total/(RATE*.1))),linear_to_db(sqrt(bass/(RATE*.1))))

func run()->void:
    await setup()
    check(g.audio._strikes.size()==60,"loaded every force layer and variation")
    var protected_mix:=false
    for i in AudioServer.get_bus_effect_count(0):
        var effect:=AudioServer.get_bus_effect(0,i)
        if effect is AudioEffectHardLimiter and AudioServer.is_bus_effect_enabled(0,i):
            protected_mix=effect.ceiling_db<=-1.
    check(protected_mix,"limit overlapping strikes, blocks and meter sounds")
    g.menu_action("shirt9")
    g.menu_action("mode1")
    tap(KEY_ENTER)
    await physics_frame
    g.audio.set_enabled(true)
    g.audio._rng.seed=712
    var data:=PackedByteArray()
    data.resize(2*SLOT*FORCES.size())
    var prior:=-INF
    var prior_bass:=-INF
    var light:=0.
    for i in FORCES.size():
        var n:int=FORCES[i]
        g._play_event(contact(n),g.clock)
        var levels:=render(g.audio._voices[g.audio._next-1],data,i*SLOT+1200)
        print("%d N   100 ms %.2f dBFS   bass %.2f dBFS"%[n,levels.x,levels.y])
        check(levels.x>prior,"louder at %d N"%n)
        check(levels.y>prior_bass,"more bass at %d N"%n)
        prior=levels.x
        prior_bass=levels.y
        if i==0:light=levels.y
        if i==FORCES.size()-1:check(levels.y>light,"heavier bass at full force")
    var near_hit:=contact(800,2.)
    var far_hit:=contact(800,15.)
    check(far_hit.gain<near_hit.gain and far_hit.newtons==near_hit.newtons,"distance attenuation")
    g._play_event(near_hit,g.clock)
    var near_level:float=g.audio._voices[g.audio._next-1].volume_db
    g._play_event(far_hit,g.clock)
    check(g.audio._voices[g.audio._next-1].volume_db<near_level,"distance audible")
    g.audio.set_enabled(false)
    var slot:int=g.audio._next
    g._play_event(near_hit,g.clock)
    check(slot==g.audio._next,"muted strike")
    var args:=OS.get_cmdline_user_args()
    if not args.is_empty():
        var preview:=AudioStreamWAV.new()
        preview.format=AudioStreamWAV.FORMAT_16_BITS
        preview.mix_rate=RATE
        preview.data=data
        check(preview.save_to_wav(args[0])==OK,"write preview")
    await done()
