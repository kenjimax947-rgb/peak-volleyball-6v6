extends SceneTree

const Voice = preload("res://setter_voice.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        push_error(message)

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var audio := Voice.new()
    root.add_child(audio)
    audio.call_route(0)
    check(not audio._voice.playing, "No automatic placeholder")
    var tap := AudioEffectCapture.new()
    tap.buffer_length = .75
    AudioServer.add_bus_effect(0, tap)
    var unique := {}
    for route in range(1,6):
        for take in 2:
            audio.call_route(route)
            var clip := audio._voice.stream as AudioStreamWAV
            check(clip == Voice.LINES[route-1][take], "Route mapped to wrong take")
            check(clip.get_length() >= .39 and clip.get_length() <= 1.06, "Invalid length")
            check(clip.loop_mode == AudioStreamWAV.LOOP_DISABLED, "Looping")
            check(clip.mix_rate == 24000 and not clip.stereo, "Expected 24 kHz mono")
            check(audio._voice.playing, "Playback never started")
            if route == 1 and take == 0:
                # Dummy audio has its own real clock even under --fixed-fps.
                for tick in 20:
                    OS.delay_msec(10)
                    await process_frame
                var samples := tap.get_buffer(tap.get_frames_available())
                var peak := .0
                for sample in samples: peak = maxf(peak, absf(sample.x))
                print("First call mix peak: ", peak)
                check(peak > .025 and peak < 1., "Muted or clipped mix")
            unique[clip] = true
        audio.call_route(route)
        check(audio._voice.stream == Voice.LINES[route-1][0], "Take did not alternate")
    check(unique.size() == 10, "Missing take")
    check(audio.get_child_count() == 1, "Overlapping calls")
    audio.silence()
    check(not audio._voice.playing, "Mute did not stop voice")
    # Allow the mixer to flush the rapid route changes before shutdown.
    for tick in 13:
        OS.delay_msec(10)
        await process_frame
    AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
    audio.free()
    for tick in 10:
        OS.delay_msec(10)
        await process_frame
    print("Setter voice: ", unique.size(), " lines. Failures: ", failures)
    quit(failures)
