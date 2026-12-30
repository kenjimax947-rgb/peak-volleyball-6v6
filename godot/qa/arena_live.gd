extends "res://qa/play.gd"
## Input-driven test of an actual first serve and point. Then check the
## opposing stand, audio/visual controls and non-scoring drill events.

func verify_cue(team: int, scored: bool) -> void:
    var channel: AudioStreamPlayer = g.audio._stand
    var clips: Array = g.audio.POINT_CROWD if scored else g.audio.SERVE_CROWD
    check(channel.playing and channel.stream in clips, "correct crowd sample")
    check(not channel.stream.loop,"reaction is a one-shot")
    check(g.hall._status[0].text==("POINT" if scored else "SERVE"),"arena status")
    check(g.hall._ribbons.size()==10,"both tiers around four stands")
    for mat in g.hall._ribbons:
        check(mat.get_shader_parameter("side")==team,"ribbon team")
    var strength: float = g.hall._people.get_shader_parameter("reaction_power")
    check(is_equal_approx(strength,1.0 if scored else .45),"spectator strength")
    print("Cue ",channel.stream.resource_path," at ",snapped(g.clock,.001)," team ",team," dB ",channel.volume_db)

func run()->void:
    await setup()
    g.menu_action("shirt7")
    g.menu_action("mode0")
    hold_early=true
    tap(KEY_ENTER)
    var served := false
    for i in 4400:
        await physics_frame
        drive()
        if g.phase in ["toss","ready"]:
            check(g.audio._stand.stream==null,"no cheer for waiting or toss")
        if not served and g.phase=="live":
            verify_cue(0,false)
            served=true
        if g.phase=="dead":
            # Floor collisions can set phase between the Jolt step and
            # match._consume(), which drains events on the following tick.
            await physics_frame
            verify_cue(g.winner,true)
            break
    check(served and g.phase=="dead","actual serve followed by point")
    for j in g.hall._scores.size():
        check(g.hall._scores[j].text=="%02d"%g.score[j%2],"both scoreboards")
    var other:int=1-g.winner
    var last:AudioStream=g.audio._stand.stream
    g.start_replay()
    check(g.replaying and not g.audio._stand.playing,"no duplicate reaction in replay")
    g.end_replay()
    g.emit_event("point",{"winner":other})
    g._consume()
    verify_cue(other,true)
    check(last!=g.audio._stand.stream,"alternating point takes")
    g.pause_now()
    check(not g.audio._stand.playing and not g.hall.is_processing(),"pause clears reaction")
    g.resume()
    g._cheer(1,false)
    verify_cue(1,false)
    g.menu_action("sound")
    g._cheer(0,true)
    check(not g.audio._stand.playing and g.hall.is_processing(),"mute leaves visuals")
    g.show_menu()
    check(not g.hall.is_processing() and g.hall._status[0].text=="V S","menu resets signs")
    g.menu_action("sound")
    g.menu_action("mode1")
    tap(KEY_ENTER)
    g.emit_event("feed")
    g.emit_event("point",{"winner":1})
    g._consume()
    check(not g.audio._stand.playing and not g.hall.is_processing(),"no cheer for missed drill")
    g.begin(7,"learn_serve")
    g.last_kind="serve"
    g.emit_event("point",{"winner":0})
    g._consume()
    verify_cue(0,true)
    await create_timer(2.8,true,false,true).timeout
    check(not g.hall.is_processing() and g.hall._status[1].text=="V S","reaction settles")
    done()
