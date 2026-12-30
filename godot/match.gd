extends "res://rally.gd"
const Stage=preload("res://arena.gd")
const Lens=preload("res://view.gd")
const Screen=preload("res://overlay.gd")
const Sound=preload("res://arena_audio.gd")
var view
var hall
var screen
var audio
const Calls=preload("res://setter_voice.gd")
var calls:Calls
var impact
const SpikeMeter=preload("res://ui/spike_meter.gd")
var spike_meter=SpikeMeter.new()
var third_person:=false
var charge_source:=""
var preview_action:=false
const SPIKE_CLIPS=["spike","round","power","cut","tip"]
const SPIKE_LABELS=["高肘拉弓","绕臂鞭打","转髋重扣","切腕斜线","单手轻吊"]
const CLIP_TIME:=3.45
var stage_time:=0.
var portrait_yaw:=0.
var portrait_focus:=0 # -2 equipment, -1 full kit, 0 upper body, 1 face
var look_pitch:=0.
var mouse_idle:=10.
var sound_on:=true
var aim_sensitivity:=1.
const FOCUS_RATES=[.315,.515,.755]
var motion_rate:=.515
var tour=preload("res://campus/tour.gd").new()
var clutch=preload("res://clutch.gd").new()
var plan=preload("res://match_plan.gd").new()
var current_mode:=0
var preview_jersey:=-1
var match_length:=5
var matches:=0
var wins:=0
var rush_best:=0
var last_saved:=-1
const LINEUP_ORDER=[9,3,12,11,5,7,18,17,14,1,20,6,16]
var roster_away:=false
var roster_row:=0
var roster_rotation:=-1
var profile_unsaved:=false
var saved_featured:=9
var writer=preload("res://profile_writer.gd").new()
const TRAINING_SAVE="user://training_star32.cfg"
const PREVIOUS_STAR="user://training_star.cfg"
const LEGACY_SAVE="user://training_unlimited.cfg"
var scout=preload("res://scout.gd").new()
var market=preload("res://ui/market.gd").new()
var gallery=preload("res://ui/locker.gd").new()
var reward_tickets:=0
var model_view:=false
const SKY_TRAINING="user://training_sky.cfg"
const PREVIOUS_TRAINING="user://training_roster.cfg"
const PROFILE="user://volleyball_roster.cfg"
var growth=preload("res://growth.gd").new()
# The preview build never reads the regular or legacy match files.
const BONUS_DIR="user://points999999"
const RANK_DIR="user://rank99999"
var edition_path:String:
    get:return RANK_DIR if growth.rank_edition else BONUS_DIR
var training_path:String:
    get:return edition_path+"/training.cfg" if growth.bonus_edition else TRAINING_SAVE
var profile_path:String:
    get:return edition_path+"/roster.cfg" if growth.bonus_edition else PROFILE
var skill_repeat=preload("res://skill_repeat.gd").new()
var growth_unsaved:=false
var growth_write_failed:=false
var growth_backup:=""
var profile_backup:=""
var upgrading:=false
var stat_focus:=0
var stat_flash:=0.
var reward_points:=0
var action_tip:=false
var preferences=preload("res://ui/preferences.gd").new()
var follow_ball:=true
var control=preload("res://court_control.gd").new()
var assist=preload("res://assistance.gd").new()
var tutorial=preload("res://tutorial.gd").new()
var completed_training:=false
var report=preload("res://ui/match_report.gd").new()
var attack_report=preload("res://ui/attack_report.gd").new()
var point_pose=preload("res://point_pose.gd").new()
var replay_paused:=false
var replay_drag:=false
var replay_lens:=0
var replay_frames:Array=[]
var last_rally:Array=[]
var replay_anchor:={}
var replay_time:=0.
var replay_duration:=0.
var replay_index:=0
var replay_stroke:=-INF
var replay_subject:=-1
var replay_angle:=0.
var replay_close:=false
var replay_label:=""
var replay_speed:=.69
var replay_impact:=-INF
var replay_fx_index:=0
var whistle_at:=-1.
var last_floor_cue:=""
var block_touches:=0
var block_points:=0
var floor_pins:=0
var top_spike:=.0
var top_contact:=.0
var last_record:=0.
var pause_velocity:=Vector3.ZERO
var pause_omega:=Vector3.ZERO
var pause_held:=true
var test_run:=false
var test_controls:=false
var preview_drag:=false
var cursor_yaw:=.0
var pause_panel:=""
var bindings=preload("res://key_bindings.gd").new()
var pad=preload("res://gamepad.gd").new()
var flash_clock:=0.
var last_step:=-1.
var last_brake:=-1.
var last_foley:=""
var footfall_count:=0
var last_impact:=""
var active_keys:={}
var scene_alive:=false
var game_aim:=Vector2.ZERO
var online
var online_active:bool:
    get:return online!=null and online.page!=""

func enable_online()->void:
    if phase!="menu" or online_active:return
    skill_repeat.finish(self)
    if growth_unsaved or saved_featured!=scout.featured:_save()
    if online==null:online=preload("res://net/session.gd").new()
    online.open(self)

func approach_target()->Vector3:
    if online_active and online.page=="play":return online.marker
    return super.approach_target()

func _ready()->void:
    test_run="--qa" in OS.get_cmdline_user_args() or has_meta("qa")
    var first_bonus_run:=false
    if test_run:tour.open_all=growth.rank_edition
    else:
        _restore()
        if growth.bonus_edition and not _exists(training_path):
            first_bonus_run=true
            growth_unsaved=true
            _save()
    setup_world(true,714238 if test_run else Time.get_ticks_usec())
    hall=Stage.new()
    add_child(hall)
    view=Lens.new()
    add_child(view)
    impact=preload("res://smash_fx.gd").new()
    add_child(impact)
    audio=Sound.new()
    add_child(audio)
    calls=Calls.new()
    add_child(calls)
    audio.set_enabled(sound_on)
    var overlay:=CanvasLayer.new()
    add_child(overlay)
    screen=Screen.new()
    screen.g=self
    overlay.add_child(screen)
    screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    if not test_run:
        get_tree().auto_accept_quit=false
        get_window().close_requested.connect(shutdown)
        var edition:="999999 点体验版" if growth.bonus_edition else "自由操控版"
        if growth.rank_edition:edition="99999 级全解锁版"
        if OS.has_feature("online27"):edition="好友联机版 2.7"
        if OS.has_feature("online28"):edition="房间号联机版 2.8"
        if OS.has_feature("art29"):edition="写实版 3.0" if OS.has_feature("real30") else "精模版 2.9"
        if OS.has_feature("star31"):edition="星程版 3.1"
        if OS.has_feature("star32"):edition="星程版 3.2"
        if OS.has_feature("star33"):edition="星程版 3.3"
        if OS.has_feature("star34") or (OS.has_feature("editor") and not growth.bonus_edition):edition="星程版 3.4"
        get_window().title="巅峰排球 6V6  ·  浙江高校巡回赛  /  "+edition
        get_window().min_size=Vector2i(800,450)
        get_window().focus_exited.connect(_focus_left)
    scene_alive=true
    show_menu()
    Input.joy_connection_changed.connect(_pad_connection)
    if not test_run and pad.connected():
        _pad_connection(Input.get_connected_joypads()[0],true)
    if not test_run:
        var start_online:bool=(OS.has_feature("online28") or OS.has_feature("online27")) and not OS.has_feature("art29")
        if start_online or "--online" in OS.get_cmdline_user_args():enable_online()
        elif "--swing" in OS.get_cmdline_user_args():
            current_mode=1
        elif "--clutch" in OS.get_cmdline_user_args():menu_action("clutch")
        elif "--receive-board" in OS.get_cmdline_user_args():
            menu_action("roster")
            menu_action("receive_view")
        elif "--scout" in OS.get_cmdline_user_args():menu_action("scout")
        elif "--locker" in OS.get_cmdline_user_args():menu_action("locker")
        elif "--growth" in OS.get_cmdline_user_args() or first_bonus_run:
            menu_action("upgrade")
            stat_focus=2
        elif "--setter" in OS.get_cmdline_user_args():
            preview_jersey=jersey
            choose_shirt(12)
            current_mode=3
        elif "--show-spikes" in OS.get_cmdline_user_args():
            choose_shirt(9)
            preview_action=true
        elif "--learn-approach" in OS.get_cmdline_user_args():tutorial.start(self,6)
        elif "--learn-spike" in OS.get_cmdline_user_args():tutorial.start(self,5)
        elif "--learn-receive" in OS.get_cmdline_user_args():tutorial.start(self,3)
        elif "--tutorial" in OS.get_cmdline_user_args():tutorial.start(self)

func _pad_connection(id:int,joined:bool)->void:
    if online_active and not joined:
        online.controls.reset()
        if id==pad.device:
            pad.reset()
            pad.active=false
            pad.device=-1
        if online.page=="play" and not online.menu:online.toggle_menu()
        return
    if scene_alive:pad.connection(self,id,joined)

func shutdown()->void:
    if not scene_alive:return
    pad.reset()
    if online_active:online.shutdown()
    else:_save()
    scene_alive=false
    _capture_mouse(false)
    Engine.time_scale=1.
    audio.silence()
    calls.silence()
    await get_tree().create_timer(.056,true,false,true).timeout
    get_tree().quit()

func _focus_left()->void:
    if online_active:
        if online.page=="play" and not online.menu:online.toggle_menu()
        return
    skill_repeat.finish(self)
    gallery.scrub_stop(self)
    pad.reset()
    if learning and tutorial.uses_cursor():return
    if phase not in ["menu","end"] and not paused_play:
        if replaying:end_replay()
        pause_now()

func _restore()->void:
    tour.open_all=growth.rank_edition
    var has_cup_ledger:=false
    var training_data:=ConfigFile.new()
    # Import existing settings and points once. Other builds keep their files.
    var training_files:=[training_path]
    var profiles:=[profile_path]
    if growth.bonus_edition:
        var err:=DirAccess.make_dir_recursive_absolute(edition_path)
        if err!=OK:
            growth_write_failed=true
            profile_unsaved=true
            return
        # On the first visit carry over the player's lineup, controls and
        # real results from the points edition. Never write to the old slot.
        if growth.rank_edition and not _exists(profile_path) and not _exists(training_path):
            profiles.append(BONUS_DIR+"/roster.cfg")
    else:
        training_files.append_array([PREVIOUS_STAR,LEGACY_SAVE,SKY_TRAINING,PREVIOUS_TRAINING,"user://training_smash.cfg","user://training.cfg"])
        profiles.append_array(["user://volleyball_smash.cfg","user://volleyball.cfg"])
    writer.observe(training_path)
    writer.observe(profile_path)
    for path in training_files:
        training_data.clear()
        if training_data.load(path)==OK and training_data.has_section("growth"):
            var clean:bool=growth.restore(training_data)
            if path in [TRAINING_SAVE,PREVIOUS_STAR] and not training_data.has_section("scout"):clean=false
            if not scout.restore(training_data):clean=false
            if path==training_path and training_data.has_section("clutch"):
                clutch.restore(training_data)
                has_cup_ledger=true
            if not clean and path==training_path:growth_backup=_recovery("training")
            growth_unsaved=path!=training_path or (clean and training_data.get_value("growth","schema",1)!=growth.SCHEMA)
            break
        if path==training_path and _exists(path):growth_backup=_recovery("training")
    saved_featured=scout.featured
    var config:=ConfigFile.new()
    for path in profiles:
        config.clear()
        if config.load(path)==OK and config.has_section("play"):break
        if path==profile_path and _exists(path):profile_backup=_recovery("volleyball")
    if not config.has_section("play"):return
    _sanitize_profile(config)
    # The ledger wins over the settings mirror when two windows conflict.
    # The mirror also lets an older version save its training data without
    # discarding an already completed cup.
    if not has_cup_ledger:clutch.restore(config)
    bindings.restore(config)
    pad.restore(config)
    preferences.restore(config)
    action_tip=preferences.guide==2
    roster.restore(config)
    var n=config.get_value("play","jersey",9)
    if typeof(n)==TYPE_INT and n in SHIRTS:jersey=n
    feed_style=clampi(config.get_value("play","feed",0),0,2)
    training_defense=config.get_value("play","defense",false)
    tour.restore(config)
    sound_on=config.get_value("play","sound",true)
    follow_ball=config.get_value("play","auto_look",true)
    assist.restore(config)
    completed_training=config.get_value("play","tutorial",false)
    aim_sensitivity=clampf(config.get_value("play","sensitivity",1.),.5,1.8)
    motion_rate=clampf(config.get_value("play","slow",.515),.22,.81)
    if not config.has_section_key("play","tempo_v2"):
        motion_rate=FOCUS_RATES[0 if motion_rate<.29 else 1 if motion_rate<.44 else 2]
    match_length=config.get_value("play","length",5)
    if match_length not in [5,11,25]:match_length=5
    matches=config.get_value("score","matches",0)
    wins=config.get_value("score","wins",0)
    rush_best=config.get_value("score","rush",0)

# Keep a readable save useful even when just one hand-edited field has the
# wrong type. The original file is backed up before writing repaired data.
func _sanitize_profile(c:ConfigFile)->void:
    var defaults:={"play":{"jersey":9,"feed":0,"defense":false,"sound":true,"auto_look":true,
            "tutorial":false,"sensitivity":1.,"slow":.515,"length":5,"assist":true},
            "score":{"matches":0,"wins":0,"rush":0}}
    var changed:=false
    for section in defaults:
        for key in defaults[section]:
            if not c.has_section_key(section,key):continue
            var value=c.get_value(section,key)
            var fallback=defaults[section][key]
            var valid:=typeof(value)==typeof(fallback)
            if typeof(fallback)==TYPE_FLOAT:
                valid=typeof(value) in [TYPE_FLOAT,TYPE_INT] and is_finite(float(value))
            if section=="score" and valid:valid=value>=0
            if key=="length" and valid:valid=value in [5,11,25]
            if key=="jersey" and valid:valid=value in SHIRTS
            if not valid:
                changed=true
                c.set_value(section,key,fallback)
    var victories:int=c.get_value("score","wins",0)
    if c.get_value("score","matches",0)<victories:
        changed=true
        c.set_value("score","matches",victories)
    if changed and profile_backup=="" and _exists(profile_path):profile_backup=_recovery("volleyball")

func _exists(path:String)->bool:
    return FileAccess.file_exists(path) or DirAccess.get_files_at(path.get_base_dir()).has(path.get_file())

func _recovery(kind:String)->String:
    return profile_path.get_base_dir().path_join("%s-recovery-%d-%d-%d.cfg"%[kind,int(Time.get_unix_time_from_system()),OS.get_process_id(),Time.get_ticks_usec()])

func _commit_config(data:ConfigFile,path:String,backup:String)->bool:
    return writer.commit(data,path,backup)

func _save_training()->bool:
    var data:=ConfigFile.new()
    growth.save_into(data)
    scout.save_into(data)
    clutch.save_into(data)
    if not _commit_config(data,training_path,growth_backup):return false
    clutch.dirty=false
    growth_backup=""
    saved_featured=scout.featured
    return true

# Commit the card receipt and its training credit in the same verified file.
func recruit(amount:int)->Array:
    if online_active or phase!="menu" or market.page!="banner" or pause_panel!="":return []
    var before:=ConfigFile.new()
    growth.save_into(before)
    scout.save_into(before)
    var cards:Array=scout.draw(amount)
    if cards.is_empty():return []
    var ok:=true
    for card in cards:
        if not growth.grant_card(card.shirt,card.points):ok=false
    if not ok or (not test_run and not _save_training()):
        growth.restore(before)
        scout.restore(before)
        growth_write_failed=true
        return []
    growth_unsaved=false
    growth_write_failed=false
    return cards

func reward_jersey()->int:
    if mode=="match" and phase!="menu" and control.captain in SHIRTS:
        return control.captain
    return jersey

func preferred_jersey()->int:
    # The starting slot persists through a deliberate substitution. Quick
    # transfers only affect who has the controls for the rest of this match.
    var home:=reward_jersey()
    if mode=="match" and phase!="menu" and home!=18:
        return Roster.number(roster.starters[Roster.slot(home)])
    return home

func _save()->void:
    if test_run or online_active:return
    # Keep progress independent of older desktop builds that rewrite volleyball.cfg.
    if growth_unsaved or clutch.dirty or saved_featured!=scout.featured:
        growth_write_failed=not _save_training()
        growth_unsaved=growth_write_failed
    var c:=ConfigFile.new()
    if _exists(profile_path) and c.load(profile_path)!=OK:
        if profile_backup=="":profile_backup=_recovery("volleyball")
        c=ConfigFile.new()
    bindings.save_into(c)
    pad.save_into(c)
    preferences.save_into(c)
    tour.save_into(c)
    if not growth_write_failed and not writer.conflicts.has(training_path):
        clutch.save_into(c)
    roster.save_into(c)
    for entry in [["jersey",preview_jersey if preview_jersey>=0 else preferred_jersey()],["sound",sound_on],["sensitivity",aim_sensitivity],["slow",motion_rate],["length",match_length]]:
        c.set_value("play",entry[0],entry[1])
    c.set_value("play","tutorial",completed_training)
    c.set_value("play","tempo_v2",true)
    assist.save_into(c)
    c.set_value("play","auto_look",follow_ball)
    c.set_value("play","feed",feed_style)
    c.set_value("play","defense",training_defense)
    c.set_value("score","matches",matches)
    c.set_value("score","wins",wins)
    c.set_value("score","rush",rush_best)
    profile_unsaved=not _commit_config(c,profile_path,profile_backup)
    if not profile_unsaved:
        profile_backup=""
        tour.unsaved=false
    else:push_warning("未保存设置和战绩，已保留原文件。")

func _capture_mouse(on:bool)->void:
    if not test_run: Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE

func show_menu()->void:
    charge_source=""
    var home:=preferred_jersey()
    clutch.playing=false
    pad.reset()
    tutorial.leave(self)
    _reset_stands()
    if replaying:end_replay()
    if phase=="end" and tour.first_win:tour.select(tour.frontier())
    tour.first_win=false
    Engine.time_scale=1.
    phase="menu"
    model_view=false
    market.page=""
    impact.reset()
    spike_meter.reset()
    whistle_at=-1.
    paused_play=false
    pause_panel=""
    focus=false
    stage_time=0.
    portrait_yaw=0.
    portrait_focus=0
    preview_action=false
    preview_drag=false
    upgrading=false
    ball.hold(Vector3(0.,.5,11.))
    ball.visible=false
    for p in athletes:
        p.visible=false
        p.model.position.y=0.
        p.model.set_eyes(false)
        p.marker.visible=false
    hall.set_score(0,0)
    _set_campus(tour.stage)
    _capture_mouse(false)
    choose_shirt(home)
    view.update(self,.0)

func choose_shirt(n:int)->void:
    if n not in SHIRTS:return
    stat_flash=0.
    if human:human.visible=false
    jersey=n
    active=Roster.slot(n)
    human=athletes[active]
    human.outfit(Roster.home_id(n))
    gallery.set_material(human,scout.wearing(n))
    human.visible=true
    human.reset_at(Vector3(.0,.001,5.6))
    human.model.position.y=.0
    stage_time=.0
    portrait_yaw=.0

func preview_index()->int:
    return floori(stage_time/CLIP_TIME)%SPIKE_CLIPS.size()

func preview_time()->float:
    var t:=fposmod(stage_time,CLIP_TIME)-1.56
    return t*.245+signf(t)*maxf(.0,absf(t)-.63)*.408

func _opening_score()->void:
    if not learning and not autopilot:clutch.prepare(self)

func lineup()->void:
    plan.ready()
    assist.swing.clear()
    super.lineup()

func begin(selected:int=9,drill:String="match",level:int=1,bots:bool=false)->void:
    report.reset()
    attack_report.reset()
    plan.reset()
    pad.reset()
    _reset_stands()
    tour.first_win=false
    upgrading=false
    reward_points=0
    reward_tickets=0
    block_touches=0
    block_points=0
    floor_pins=0
    top_spike=.0
    top_contact=.0
    last_step=-1.
    last_brake=-1.
    last_foley=""
    footfall_count=0
    last_impact=""
    impact.reset()
    spike_meter.reset()
    if human:control.release_actor(human)
    roster.set_opponent(court_stage() if drill=="match" else 0)
    super.begin(selected,drill,level,bots)
    control.begin(selected if drill=="match" and selected in SHIRTS else jersey)
    if mode=="match" and not learning and not bots:
        cpu.tour_rank=tour.rank_at(court_stage())
        cpu.tactic=tour.style(court_stage())
    human.manual_timing=assist.normal and not learning and not bots

func _assign_players()->void:
    var previous:=jersey
    control.follow_flight=-1
    if mode=="match" and not learning and not autopilot:control.align_slot(self)
    super._assign_players()
    if previous!=jersey:plan.clear_aim()
    for p in athletes:gallery.dress(self,p)
    if previous!=jersey:assist.clear()
    # Rotations can put the libero in a middle's slot. Resolve the number
    # after the substitution, before the setter draws the first preview.
    if learning or autopilot or mode not in DRILLS:return
    for p in athletes:
        if p.team!=0:continue
        var n:int=p.number()
        p.set_training(growth.level(n,0),growth.level(n,1),growth.level(n,2),
                growth.level(n,3),growth.level(n,4),growth.level(n,5),
                growth.level(n,6),growth.level(n,7))

    # Agree on a defensive training level at lineup. No boost is granted
    # when the opponent sees the shot. Only the legs change, not collision
    # radii, saves, reaction speed, hand reach, strength or takeoff position.
    if mode=="match" or (mode=="spike" and training_defense) or (mode=="set" and set_defense):
        var peak:=0
        var front:=0
        for p in cpu.players(self,0):
            if not participating(p) or p.shirt_id>=12:continue
            peak=maxi(peak,p.jump_level)
            if p.zone in [2,3,4]:front=maxi(front,p.jump_level)
        var rank:float=tour.rank_at(court_stage()) if mode=="match" else 1.
        for p in cpu.players(self,1):
            # The rival middle can also challenge a trained front row with
            # a high quick. Early schools use a smaller fraction of that lift.
            var quick:bool=mode=="match" and p.shirt_id%6 in [2,5] and p.zone in [2,3,4]
            p.set_training(0,0,roundi(front*(.56+.21*rank)) if quick else 0,0)
            if p.zone in [2,3,4]:p.block_lift=Athlete.Growth.jump_bonus(peak)

func play()->void:
    if pause_panel in ["tour","clutch"] or not tour.unlocked(tour.stage):return
    if clutch.playing and clutch.settled:
        if clutch.won:
            _open_clutch()
            return
        clutch.settled=false
    charge_source=""
    preview_jersey=-1
    tutorial.leave(self)
    assist.clear()
    if replaying:end_replay()
    pause_panel=""
    paused_play=false
    preview_drag=false
    stage_time=.0
    goal=match_length
    third_person=preferences.wide(current_mode)
    look_pitch=.0
    mouse_idle=2.
    replay_frames.clear()
    last_rally.clear()
    last_record=0.
    for p in athletes:
        p.visible=true
        p.marker.visible=false
        p.model.position.y=0.
        p.model.set_eyes(false)
    ball.visible=true
    _set_campus(court_stage())
    # Early rounds retain the wider receive assist. Practice always uses normal timing.
    var level:=0 if current_mode==0 and tour.rank_at(court_stage())<.5 else 1
    begin(preferred_jersey(),DRILLS[current_mode],level)
    hall.set_score(score[0],score[1])
    _save()
    view.reset(self)
    _capture_mouse(true)

func _freeze_ball()->void:
    pause_held=ball.freeze
    # An impulse can already be in Jolt before the scene node receives its
    # next integration callback, e.g. Escape on the same tick as a toss.
    if ball.in_play and ball.age==.0:
        pause_velocity=PhysicsServer3D.body_get_state(ball.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
        pause_omega=PhysicsServer3D.body_get_state(ball.get_rid(),PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY)
    else:
        pause_velocity=ball.linear_velocity
        pause_omega=ball.angular_velocity
    ball.freeze=true

func pause_now()->void:
    if paused_play or phase=="menu" or phase=="end":return
    pad.unplugged=false
    pad.reset()
    _reset_stands()
    if replaying:end_replay()
    paused_play=true
    charge_source=""
    assist.release()
    pause_panel=""
    if learning:tutorial.pause_input(self)
    else:holding=false
    _freeze_ball()
    Engine.time_scale=1.
    _capture_mouse(false)

func resume()->void:
    if not paused_play:return
    pad.reset()
    paused_play=false
    pause_panel=""
    if not pause_held:
        ball.freeze=false
        ball.linear_velocity=pause_velocity
        ball.angular_velocity=pause_omega
    if learning:tutorial.continue_input(self)
    view.reset(self)
    _capture_mouse(not (learning and tutorial.uses_cursor()))

func _new_landing()->bool:
    # Jolt may deliver a contact just before the next physics tick. Keep
    # that tick even when the regular recorder is between sample times.
    if phase=="dead" and last_floor.is_finite():
        for ev in events:
            if ev.tag=="point":return true
    return false

func _snapshot()->Dictionary:
    var actors:=[]
    for p in athletes:
        # Store the pose clock and effort with the skeleton so slow motion
        # retains the same breath, hair movement and expression as live play.
        var effort:=maxf(p.gait_strength,1. if p.airborne else .0)
        actors.append([p.transform,p.model.joints.duplicate(),p.member_id,p.model.grip,p.body_clock,effort])
    var frame:={"ball":ball.transform,"players":actors,"time":clock,"controlled":active}
    if human.action in ["spike","tip"]:
        frame.strike=clock-human.swing
        frame.label=human.stroke_result
    if last_kind in ["spike","tip","block"] and absf(last_touch_time-clock)<.000001 and not strike_log.is_empty():
        var ev:Dictionary=strike_log[-1]
        frame.fx=_contact_event(ev)
        if last_touch==active and last_kind=="block":
            frame.strike=clock
            frame.label="拦网"
    if _new_landing():
        frame.ground=_floor_event()
    return frame

func _seek(frame:Dictionary,following:Dictionary={},blend:float=.0)->void:
    var between:=not following.is_empty() and blend>.0001
    ball.transform=frame.ball.interpolate_with(following.ball,blend) if between else frame.ball
    for i in athletes.size():
        var a=frame.players[i]
        var p=athletes[i]
        p.transform=a[0]
        p.model.joints.assign(a[1])
        var costume_change:bool=p.member_id!=a[2]
        p.outfit(a[2])
        if costume_change:gallery.dress(self,p)
        p.model.grip=a[3]
        var pose_time:float=a[4]
        var effort:float=a[5]
        if between:
            var b=following.players[i]
            p.transform=a[0].interpolate_with(b[0],blend)
            for k in p.model.joints.size():
                p.model.joints[k]=a[1][k].interpolate_with(b[1][k],blend)
            p.model.grip=lerpf(a[3],b[3],blend)
            pose_time=lerpf(pose_time,b[4],blend)
            effort=lerpf(effort,b[5],blend)
        p.model.sync_mesh(pose_time,effort)
        p.shade.position.y=.005-p.position.y

func start_replay()->void:
    if replaying:
        end_replay()
        return
    if phase=="menu" or paused_play:return
    if phase=="dead" and replay_frames.size()>3:
        last_rally=replay_frames.duplicate()
        if _new_landing():last_rally.append(_snapshot())
    if last_rally.size()<2:
        tell("第一球结束后可以回放")
        return
    pad.stop()
    _reset_stands()
    spike_meter.reset()
    replay_anchor=_snapshot()
    _freeze_ball()
    replaying=true
    replay_paused=false
    replay_lens=0
    replay_drag=false
    replay_time=0.
    replay_index=0
    replay_duration=last_rally[-1].time-last_rally[0].time
    # A very early F6 can arrive before we have any post-bounce samples.
    # In that case hold the last real pose until the wave has dissipated.
    for n in range(last_rally.size()-1,-1,-1):
        var recorded:Dictionary=last_rally[n]
        if recorded.has("ground"):
            replay_duration=maxf(replay_duration,recorded.time-last_rally[0].time+.454)
            break
        if last_rally[-1].time-recorded.time>.48:break
    replay_stroke=-INF
    replay_close=false
    replay_label=""
    replay_fx_index=0
    whistle_at=-1.
    impact.clear_pulses()
    replay_impact=-INF
    replay_subject=active
    for n in range(last_rally.size()-1,-1,-1):
        var frame:Dictionary=last_rally[n]
        if not frame.has("strike"):continue
        var moment:float=frame.strike-last_rally[0].time
        if not is_finite(replay_stroke):
            replay_stroke=moment
            replay_subject=frame.get("controlled",active)
            replay_angle=-1. if frame.players[replay_subject][0].origin.x>.88 else 1.
            replay_label=frame.label if frame.label!="" else "挥空"
        if absf(replay_stroke-moment)>.02:break
        if frame.has("fx") and frame.fx.owner:
            replay_impact=frame.time-last_rally[0].time
            break
    view.reset(self)
    Engine.time_scale=1.

func seek_replay(seconds:float)->void:
    if not replaying or last_rally.size()<2:return
    replay_paused=true
    replay_time=clampf(seconds,.0,maxf(.0,replay_duration-.0001))
    replay_index=0
    replay_fx_index=0
    while replay_fx_index<last_rally.size() and last_rally[replay_fx_index].time-last_rally[0].time<=replay_time+.000001:
        replay_fx_index+=1
    impact.clear_pulses()
    view.smooth_pos=Vector3.ZERO
    _advance_replay(.0)

func replay_step(direction:int)->void:
    if not replaying:return
    var start:float=last_rally[0].time
    var index:=replay_index
    if direction>0:
        while index<last_rally.size()-1 and last_rally[index].time-start<=replay_time+.00001:index+=1
    else:
        while index>0 and last_rally[index].time-start>=replay_time-.00001:index-=1
    seek_replay(last_rally[index].time-start)

func cycle_replay_view()->void:
    replay_lens=(replay_lens+1)%3
    view.smooth_pos=Vector3.ZERO
    _advance_replay(.0)

func _replay_input(ev:InputEvent)->bool:
    if ev is InputEventKey and ev.pressed and not ev.echo:
        if ev.keycode==KEY_ESCAPE or bindings.codes.get("replay")==ev.keycode:end_replay()
        elif ev.keycode==KEY_SPACE:replay_paused=not replay_paused
        elif ev.keycode==KEY_TAB:cycle_replay_view()
        elif ev.keycode in [KEY_LEFT,KEY_RIGHT]:replay_step(1 if ev.keycode==KEY_RIGHT else -1)
        return true
    if phase=="end" and (ev is InputEventMouseButton or ev is InputEventMouseMotion):
        var pt:Vector2=(ev.position-screen.origin)/screen.unit
        if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT:
            replay_drag=ev.pressed and Rect2(49,807,1502,50).has_point(pt)
            if ev.pressed and not replay_drag:
                match screen.hit(ev.position):
                    "r_hold":replay_paused=not replay_paused
                    "r_lens":cycle_replay_view()
                    "r_end":end_replay()
        if replay_drag:seek_replay((pt.x-64.)/1472.*replay_duration)
        if ev is InputEventMouseMotion:screen.update_cursor(ev.position)
        return true
    return false

func _advance_replay(dt:float)->void:
    # Timestamps survive slow motion. Interpolate recorded bones rather
    # than running the motor, inputs or the hit solver a second time.
    var distance:=absf(replay_time-replay_stroke)
    replay_speed=lerpf(.29,.69,smoothstep(.135,.49,distance))
    if not replay_paused:replay_time+=dt*replay_speed
    # Play each recorded contact once, including a second hit at the net
    # or the actual landing. Never recalculate a replay from live ball state.
    while replay_fx_index<last_rally.size():
        var event:Dictionary=last_rally[replay_fx_index]
        var at:float=event.time-last_rally[0].time
        if at>replay_time:break
        for key in ["fx","ground"]:
            if event.has(key):_play_event(event[key],at)
        replay_fx_index+=1
    if replay_time>=replay_duration:
        end_replay()
        return
    var close:=replay_lens==0 and replay_time>=replay_stroke-.72 and replay_time<replay_stroke+.54
    if close!=replay_close:view.smooth_pos=Vector3.ZERO
    replay_close=close
    var now:float=last_rally[0].time+replay_time
    while replay_index+2<last_rally.size() and last_rally[replay_index+1].time<=now:
        replay_index+=1
    var a:Dictionary=last_rally[replay_index]
    var b:Dictionary=last_rally[replay_index+1]
    _seek(a,b,clampf((now-a.time)/maxf(.00001,b.time-a.time),0.,1.))

func end_replay()->void:
    if not replaying:return
    _seek(replay_anchor)
    report.restore(self)
    replay_paused=false
    replay_drag=false
    impact.clear_pulses()
    replaying=false
    replay_close=false
    if not pause_held:
        ball.freeze=false
        ball.linear_velocity=pause_velocity
        ball.angular_velocity=pause_omega
    replay_anchor.clear()
    view.reset(self)

func court_stage()->int:
    return clutch.current.stage if clutch.playing else tour.stage

func _open_clutch()->void:
    if phase=="end":show_menu()
    if phase!="menu" or pause_panel!="" or market.page!="" or gallery.fullscreen:return
    preview_drag=false
    clutch.open(tour)
    pause_panel="clutch"
    screen.hitboxes.clear()
    screen.selected=""
    screen.queue_redraw()
    audio.play_cue("click")

func _clutch_action(code:String)->void:
    if phase!="menu" or pause_panel!="clutch":return
    if code=="dismiss":
        pause_panel=""
    elif code in ["clutch_a","clutch_b","clutch_pick"]:
        var which:int=clutch.pick if code=="clutch_pick" else int(code=="clutch_b")
        if not clutch.select(which):return
        current_mode=0
        pause_panel=""
        play()
    elif code in ["clutch_left","clutch_right"]:
        clutch.pick=int(code=="clutch_right")
        screen.selected=""
    else:return
    audio.play_cue("click")
    screen.hitboxes.clear()
    screen.queue_redraw()

func _set_campus(i:int)->void:
    hall.set_campus(tour.school(i),tour.city(i),tour.opponent(i),i+1)

func _tour_action(code:String)->void:
    if phase!="menu":return
    if code=="tour" and pause_panel=="":
        preview_drag=false
        pause_panel="tour"
        tour.cursor=tour.stage
    elif pause_panel=="tour":
        match code:
            "tour_up":tour.browse(tour.cursor-1)
            "tour_down":tour.browse(tour.cursor+1)
            "tour_left":tour.page_by(-1)
            "tour_right":tour.page_by(1)
            "tour_current":tour.browse(tour.frontier())
            "tour_first":tour.browse(0)
            "tour_last":tour.browse(tour.SCHOOLS.size()-1)
            "tour_pick":
                if not tour.select(tour.cursor):return
                current_mode=0
                pause_panel=""
                if pad.active:pad.menu.focus="start"
                if tour.open_all:_save()
            "dismiss":pause_panel=""
            _:
                if not code.begins_with("tour_row_"):return
                tour.browse(int(code.trim_prefix("tour_row_")))
    else:return
    audio.play_cue("click")
    _set_campus(tour.cursor if pause_panel=="tour" else tour.stage)
    screen.hitboxes.clear()
    screen.queue_redraw()

func can_advance()->bool:
    return not clutch.playing and phase=="end" and mode=="match" and score[0]>score[1] and not replaying and tour.unlocked(tour.stage+1)

func _dress_lineup()->void:
    # A libero returning to a back-row zone can move the controlled node.
    # Keep the position of each zone and the player's existing serve setup.
    var was_serving:=server==active
    var places:={}
    var old:=[]
    for p in athletes.slice(0,6):
        places[p.zone]=p.position
        old.append(p.member_id)
    _assign_players()
    server=zone_player(serving_side,1).uid
    for p in athletes.slice(0,6):
        if old[p.uid]==p.member_id:continue
        var spot:Vector3=places[p.zone]
        spot.y=.003
        p.reset_at(spot)
        p.serve_hold=p.uid==server
        if p.serve_hold:
            p._pose(.0)
            p._bones()
            p.prev=p.joints_now.duplicate()
    if was_serving!=(server==active):shot_yaw=atan2(human.position.x,15.) if server==active else .0
    _carry_ball()

func can_swap(slot:int)->bool:
    return slot in range(6) and not roster_away and (phase=="menu" or (paused_play and mode=="match" and not learning))

func _step_roster(direction:int)->void:
    roster_row=posmod(roster_row+direction,7 if paused_play and not roster_away else 6)

func _roster_action(code:String)->void:
    if code=="roster" and pause_panel=="":
        if phase!="menu" and not (paused_play and mode=="match" and not learning):return
        preview_drag=false
        roster_away=false
        roster_row=0
        roster_rotation=-1
        if phase=="menu":roster.set_opponent(court_stage())
        pause_panel="roster"
    elif pause_panel=="roster":
        if code=="receive_view" or (code=="dismiss" and roster_rotation>=0):
            roster_rotation=-1 if roster_rotation>=0 else (int(rotations[int(roster_away)]) if paused_play else 0)
        elif code=="dismiss":
            pause_panel=""
        elif code=="roster_side":
            roster_away=not roster_away
            roster_row=mini(roster_row,5)
            if roster_rotation>=0:roster_rotation=int(rotations[int(roster_away)]) if paused_play else 0
        elif roster_rotation>=0:
            if code.begins_with("formation_"):
                var num:=code.trim_prefix("formation_")
                if num.is_valid_int() and int(num) in range(6):roster_rotation=int(num)
                else:return
            else:return
        elif code.begins_with("benchfocus_"):
            var index:=code.trim_prefix("benchfocus_")
            if not index.is_valid_int() or int(index) not in range(6):return
            roster_row=Roster.ORDER.find(int(index))
        elif code=="libero_rest" and paused_play and not roster_away:
            libero_rest=not libero_rest
            roster_row=6
            if phase=="ready":_dress_lineup()
        elif code.begins_with("swap_"):
            var slot:=int(code.trim_prefix("swap_"))
            if slot not in range(6) or not can_swap(slot):return
            var n:=Roster.number(roster.reserve(slot))
            roster_row=Roster.ORDER.find(slot)
            roster.select(n)
            if phase=="menu" and slot==active and jersey!=18:
                preview_jersey=-1
                choose_shirt(n)
            else:
                # During a live rally the current bodies, poses and replay
                # remain untouched. The next lineup reads the new selection.
                if paused_play and phase=="ready":_dress_lineup()
            _save()
        elif code.begins_with("shirt") and phase=="menu" and not roster_away:
            preview_jersey=-1
            choose_shirt(int(code.trim_prefix("shirt")))
            pause_panel=""
            _save()
        else:return
    else:return
    audio.play_cue("click")
    screen.hitboxes.clear()
    screen.queue_redraw()

func menu_action(code:String)->void:
    if code=="sound":
        sound_on=not sound_on
        audio.set_enabled(sound_on)
        if not sound_on:calls.silence()
        else:audio.play_cue("click")
        _save()
        screen.queue_redraw()
        return
    if gallery.fullscreen:
        gallery.act(self,code)
        return
    if pause_panel=="clutch":
        _clutch_action(code)
        return
    if code=="clutch" and phase=="menu" and pause_panel=="":
        _open_clutch()
        return
    if code=="clutch_route" and phase=="end" and clutch.playing and not replaying:
        _open_clutch()
        return
    if code=="locker" and market.page=="":
        gallery.enter(self)
        return
    if market.page!="" or code=="scout":
        if phase=="menu" and pause_panel=="" and not online_active:
            market.act(self,code)
        return
    if phase=="menu" and pause_panel=="":
        if code in ["lobby","return_lobby","cover"]:
            model_view=false
            preview_action=false
            portrait_focus=0
            portrait_yaw=0.
        elif code.begins_with("shirt") or code=="model":
            model_view=true

    if code=="online":
        enable_online()
        return
    if code=="":return
    if code in ["report0","report1","report2","best_replay"]:
        if phase=="end" and mode=="match" and not replaying:
            if code=="best_replay":report.play_best(self)
            else:report.tab=int(code.right(1))
            audio.play_cue("click")
            screen.queue_redraw()
        return
    if code.begins_with("control_"):
        var zone:=code.trim_prefix("control_")
        if zone.is_valid_int() and control.by_zone(self,int(zone)):
            audio.play_cue("click")
            screen.hitboxes.clear()
            screen.queue_redraw()
        return
    if code=="roster" or (pause_panel=="roster" and code!="sound"):
        _roster_action(code)
        return
    if code=="tour" or (pause_panel=="tour" and code!="sound"):
        _tour_action(code)
        return
    if code=="advance":
        if can_advance() and tour.select(tour.stage+1):play()
        return
    if pause_panel=="settings" and preferences.apply(self,code):
        _save()
        audio.play_cue("click")
        screen.queue_redraw()
        return
    if code.begins_with("pad_"):
        if pause_panel!="gamepad":return
        if code=="pad_vibe":
            pad.vibration=not pad.vibration
            if pad.vibration:pad.rumble(self,.4)
            else:pad.stop()
        elif code.begins_with("pad_zone"):pad.deadzone=clampi(int(code.right(1)),0,2)
        elif code.begins_with("pad_sens"):pad.sensitivity=clampi(int(code.right(1)),0,2)
        _save()
    if code=="upgrade_player":code="upgrade"
    if code=="return_lobby":code="lobby"
    if code=="drills":code="mode2"
    if code=="upgrade" and phase=="end" and not replaying:show_menu()
    if code in ["upgrade","lobby"] and phase=="menu":
        upgrading=code=="upgrade"
        stat_flash=0.
        preview_drag=false
    if code.begins_with("add_") or code.begins_with("sub_"):
        if phase!="menu" or not upgrading or pause_panel!="":return
        var key:=code.get_slice("_",1)
        if not key.is_valid_int():return
        var index:=int(key)
        if not growth.adjust(jersey,index,1 if code.begins_with("add_") else -1):return
        stat_focus=index
        stat_flash=.34
        skill_repeat.arm(self,code,index,1 if code.begins_with("add_") else -1)
        growth_unsaved=true
        _save()
    audio.play_cue("click")
    if code=="bindings" or code=="settings":
        bindings.cancel()
    if code.begins_with("bind_"):
        bindings.cancel()
        bindings.pending=code.trim_prefix("bind_")
        return
    if code=="defaults":
        bindings.reset()
        _save()
        return
    if code in ["tutorial","spike_lesson","receive_lesson","approach_lesson"]:
        tutorial.start(self,{"tutorial":0,"spike_lesson":5,"receive_lesson":3,"approach_lesson":6}[code])
    elif code=="lesson_retry":tutorial.retry(self)
    elif code=="lesson_next":tutorial.advance(self)
    elif code in ["lesson_match","lesson_free"]:
        current_mode=0 if code=="lesson_match" else 1
        play()
    elif code.begins_with("shirt"):
        preview_jersey=-1
        choose_shirt(int(code.trim_prefix("shirt")))
    elif code.begins_with("mode") and code.trim_prefix("mode").is_valid_int():
        var chosen_mode:=int(code.trim_prefix("mode"))
        if chosen_mode>=0 and chosen_mode<DRILLS.size():current_mode=chosen_mode
    elif code.begins_with("feed"):
        feed_style=int(code.trim_prefix("feed"))
    elif code in ["assist","assist0","assist1","assist2"]:
        assist.choose((assist.style+1)%assist.LABELS.size() if code=="assist" else int(code.right(1)))
        if human:
            if human.free_to_act() and not human.blocking:
                human.manual_timing=assist.normal and not learning and not autopilot
            human.guided_step=false
        _save()
    elif code=="look":
        follow_ball=not follow_ball
        look_pitch=.0
    elif code=="set_defense":
        set_defense=not set_defense
    elif code=="defense":
        training_defense=not training_defense
    elif code.begins_with("length"):
        match_length=int(code.trim_prefix("length"))
    elif code.begins_with("sens"):
        aim_sensitivity=[.66,1.,1.33][int(code.trim_prefix("sens"))]
        _save()
    elif code.begins_with("slow"):
        motion_rate=FOCUS_RATES[int(code.trim_prefix("slow"))]
        _save()
    else:
        match code:
            "start":
                if learning:tutorial.retry(self)
                else:play()
            "back":show_menu()
            "preview":
                preview_action=not preview_action
                stage_time=0.
            "next_stroke":
                stage_time=(preview_index()+1)*CLIP_TIME
            "help","settings","bindings","gamepad":
                pause_panel=code
            "dismiss":pause_panel=""
            "resume":resume()
            "pause":pause_now()
            "replay":start_replay()
            "exit":shutdown()
            "prev":current_mode=posmod(current_mode-1,DRILLS.size())
            "next":current_mode=(current_mode+1)%DRILLS.size()
            "fullscreen":toggle_fullscreen()
    if code in ["look","defense","dismiss"] or code.begins_with("length") or code.begins_with("feed") or code.begins_with("shirt"):
        _save()
    screen.queue_redraw()

func toggle_fullscreen()->void:
    var mode_now:=DisplayServer.window_get_mode()
    DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if mode_now==DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN)

func player_action(action:String,source:String="")->void:
    match action:
        "call":command("call")
        "switch":control.quick(self)
        "view":
            preferences.toggle_lens(self)
        "assist":
            menu_action("assist")
            tell(assist.label()+"  ·  "+["一键助跑挥臂","自动跑位，自己起跳出手","自己跑位和击球"][assist.style],1.12)
        "look":
            menu_action("look")
            tell("自动跟球已开" if follow_ball else "手动视角")
        _:assist.press(self,action,source)

# The charge belongs to the key or mouse button that actually tossed.
# A second tap (including a rebound or a different device) cannot shorten it.
func _press_control(action:String,source:String)->void:
    var previous:=holding
    player_action(action,source)
    if not previous and holding:charge_source=source

func _release_control(source:String,primary:bool)->void:
    if primary:assist.release(self,source)
    if charge_source==source:
        charge_source=""
        if holding:release()

func _input(ev:InputEvent)->void:
    if not scene_alive:return
    if online_active:
        online.controls.handle(online,ev)
        return
    if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
        pad.handle(self,ev)
        return
    pad.keyboard(self,ev)
    if ev is InputEventKey and ev.pressed and not ev.echo:
        bindings.note_movement(ev.physical_keycode)
        # Keep these available in the locker, reveal and replay as well.
        # The remapping panel still receives all attempted bindings.
        if pause_panel!="bindings":
            if ev.keycode==KEY_F11:
                toggle_fullscreen()
                return
            if ev.keycode==KEY_M:
                menu_action("sound")
                return
    if gallery.fullscreen:
        if ev is InputEventKey and ev.pressed and not ev.echo:
            gallery.key_press(self,ev.keycode)
        elif ev is InputEventMouseMotion:
            screen.update_cursor(ev.position)
            if gallery.scrubbing:gallery.scrub(self,ev.position)
            elif preview_drag:portrait_yaw+=ev.relative.x*.0095
        elif ev is InputEventMouseButton:
            if ev.button_index==MOUSE_BUTTON_LEFT and not ev.pressed:gallery.scrub_stop(self)
            if not ev.pressed:return
            var pt:Vector2=(ev.position-screen.origin)/screen.unit
            if ev.button_index==MOUSE_BUTTON_LEFT:
                var choice:String=screen.hit(ev.position)
                if choice!="":gallery.act(self,choice)
                elif preview_action and gallery.TIMELINE.has_point(pt):gallery.scrub(self,ev.position)
                elif Rect2(329,103,855,642).has_point(pt):preview_drag=true
            elif ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and not preview_action:
                portrait_focus=clampi(portrait_focus+(1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -1),-2,1)
        elif ev is InputEventScreenTouch and ev.pressed:gallery.act(self,screen.hit(ev.position))
        return
    if learning and tutorial.handle(self,ev):return
    if replaying and _replay_input(ev):return
    if paused_play and ev is InputEventKey and not ev.pressed:return
    if ev is InputEventKey and ev.pressed and not ev.echo:
        var key:Key=ev.keycode
        if market.page!="":
            market.key_press(self,key)
            return
        if pause_panel=="bindings":
            if bindings.pending!="":
                if bindings.capture(key):_save()
            elif key==KEY_ESCAPE:menu_action("settings")
            return
        if pause_panel=="" and not paused_play and not learning and (phase=="menu" or mode!="match") and key in [KEY_F1,KEY_F2,KEY_F3,KEY_F4]:
            menu_action({KEY_F1:"tutorial",KEY_F2:"spike_lesson",KEY_F3:"receive_lesson",KEY_F4:"approach_lesson"}[key])
            return
        if pause_panel=="roster":
            if key in [KEY_ESCAPE,KEY_R]:menu_action("dismiss")
            elif key==KEY_T:menu_action("receive_view")
            elif roster_rotation>=0:
                if key==KEY_TAB:menu_action("roster_side")
                elif key in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:
                    menu_action("formation_"+str(posmod(roster_rotation+(1 if key in [KEY_RIGHT,KEY_D] else -1),6)))
                elif key>=KEY_1 and key<=KEY_6:menu_action("formation_"+str(key-KEY_1))
            elif key in [KEY_TAB,KEY_LEFT,KEY_RIGHT]:menu_action("roster_side")
            elif key in [KEY_DOWN,KEY_UP]:_step_roster(1 if key==KEY_DOWN else -1)
            elif key in [KEY_ENTER,KEY_SPACE] and not roster_away:
                menu_action("libero_rest" if roster_row==6 else "swap_"+str(Roster.ORDER[roster_row]))
            return
        if pause_panel=="clutch":
            if key in [KEY_ESCAPE,KEY_V]:menu_action("dismiss")
            elif key in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:menu_action("clutch_left" if key in [KEY_LEFT,KEY_A] else "clutch_right")
            elif key in [KEY_ENTER,KEY_SPACE]:menu_action("clutch_pick")
            elif key in [KEY_1,KEY_2]:menu_action("clutch_a" if key==KEY_1 else "clutch_b")
            return
        if paused_play and pause_panel=="" and control.enabled(self) and key>=KEY_1 and key<=KEY_6:
            menu_action("control_"+str(key-KEY_0))
            return
        if key==KEY_R and pause_panel=="" and (phase=="menu" or paused_play):
            menu_action("roster")
            return
        if pause_panel=="tour":
            var keys:={KEY_ESCAPE:"dismiss",KEY_L:"dismiss",KEY_ENTER:"tour_pick",KEY_SPACE:"tour_pick",
                KEY_UP:"tour_up",KEY_DOWN:"tour_down",KEY_LEFT:"tour_left",KEY_RIGHT:"tour_right",
                KEY_PAGEUP:"tour_left",KEY_PAGEDOWN:"tour_right",KEY_HOME:"tour_first",KEY_END:"tour_last"}
            if key in keys:menu_action(keys[key])
            return
        if key==KEY_ESCAPE:
            if pause_panel=="gamepad":menu_action("settings")
            elif pause_panel!="":pause_panel=""
            elif replaying:end_replay()
            elif phase=="end":show_menu()
            elif phase=="menu" and upgrading:menu_action("lobby")
            elif phase=="menu" and (model_view or preview_action):menu_action("cover")
            elif paused_play:resume()
            elif phase!="menu":pause_now()
            return
        var action=bindings.codes.find_key(key)
        if action=="replay" and phase!="menu" and not learning:
            start_replay()
            return
        if phase=="menu" and pause_panel=="":
            if key==KEY_V and not upgrading:
                menu_action("clutch")
                return
            if key==KEY_K:
                menu_action("locker")
                return
            if key==KEY_G:
                menu_action("scout")
                return
            var j:=LINEUP_ORDER.find(jersey)
            if key in [KEY_LEFT,KEY_RIGHT] or (not upgrading and key in [KEY_A,KEY_D]):
                var step:=-1 if key in [KEY_LEFT,KEY_A] else 1
                menu_action("shirt"+str(LINEUP_ORDER[posmod(j+step,LINEUP_ORDER.size())]))
            if key==KEY_TAB:menu_action("preview")
            if key==KEY_U:
                menu_action("lobby" if upgrading else "upgrade")
                return
            if upgrading:
                var column:=stat_focus-stat_focus%4
                if key in [KEY_UP,KEY_W]:stat_focus=column+posmod(stat_focus-1,4)
                if key in [KEY_DOWN,KEY_S]:stat_focus=column+(stat_focus+1)%4
                if key in [KEY_A,KEY_D]:stat_focus=(stat_focus+4)%8
                if key in [KEY_ENTER,KEY_SPACE,KEY_EQUAL,KEY_PLUS,KEY_KP_ADD]:menu_action("add_"+str(stat_focus))
                if key in [KEY_MINUS,KEY_KP_SUBTRACT]:menu_action("sub_"+str(stat_focus))
                return
            if key==KEY_N:menu_action("online")
            if key==KEY_L:menu_action("tour")
            if key in [KEY_UP,KEY_W]:menu_action("prev")
            if key in [KEY_DOWN,KEY_S]:menu_action("next")
            if key in [KEY_ENTER,KEY_SPACE]:play()
            return
        if phase=="end" and mode=="match" and not replaying:
            if key==KEY_TAB:
                menu_action("report"+str((report.tab+1)%3))
                return
            if key==KEY_C:
                menu_action("best_replay")
                return
        if phase=="end" and key==KEY_ENTER and not replaying:
            menu_action("advance" if can_advance() else "start")
            return
        if paused_play or phase in ["menu","end"] or replaying:return
        if action==null and key>=KEY_1 and key<=KEY_3 and plan.choose(self,key-KEY_0):return
        if action==null and key==KEY_0 and plan.choose(self,0):return
        if action==null and key>=KEY_7 and key<=KEY_9 and plan.defend(self,key-KEY_7):return
        if action==null and key>=KEY_0 and key<=KEY_5 and tactics.can_select(self):
            tactics.choose(self,key-KEY_0)
            return
        if action!=null:
            _press_control(action,str(key))
            return
        match key:
            KEY_SPACE:_press_control("jump",str(key))
            KEY_J:_press_control("main",str(key))
            KEY_H:player_action("assist")
            KEY_TAB:action_tip=not action_tip
            KEY_G:player_action("look")
            KEY_T:
                pause_now()
                pause_panel="help"
    if ev is InputEventKey and not ev.pressed:
        _release_control(str(ev.keycode),ev.keycode==KEY_J)
    var in_menu:bool=phase in ["menu","end"] or paused_play
    if ev is InputEventMouseMotion:
        if in_menu:
            screen.update_cursor(ev.position)
            if preview_drag:portrait_yaw+=ev.relative.x*.0095
        elif not replaying:
            var amount:float=.0028*aim_sensitivity
            var shift:Vector2=ev.screen_relative if ev.screen_relative.length_squared()>.0 else ev.relative
            turn_aim(shift*amount)
    if ev is InputEventMouseButton:
        if not ev.pressed:
            preview_drag=false
            if ev.button_index==MOUSE_BUTTON_LEFT:
                _release_control("mouse",true)
            return
        if replaying:return
        if in_menu:
            if pause_panel=="tour" and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
                menu_action("tour_left" if ev.button_index==MOUSE_BUTTON_WHEEL_UP else "tour_right")
                return
            if market.page!="" and ev.button_index!=MOUSE_BUTTON_LEFT:return
            if phase=="menu" and pause_panel=="" and not preview_action and not upgrading and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
                var point:Vector2=(ev.position-screen.origin)/screen.unit
                if Rect2(744,102,535,618).has_point(point):
                    model_view=true
                    portrait_focus=clampi(portrait_focus+(1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else -1),-2,1)
                return
            if ev.button_index!=MOUSE_BUTTON_LEFT:return
            var cmd:String=screen.hit(ev.position)
            var local:Vector2=(ev.position-screen.origin)/screen.unit
            if cmd=="" and market.page=="" and phase=="menu" and pause_panel=="" and Rect2(744,102,850,618).has_point(local):
                model_view=true
                preview_drag=true
            else:
                if growth.bonus_edition:screen.selected=cmd
                menu_action(cmd)
        elif ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            var direction:=1 if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
            if not plan.wheel(self,direction) and tactics.can_select(self):
                tactics.choose(self,tactics.selected+direction)
        elif ev.button_index==MOUSE_BUTTON_MIDDLE:player_action("switch")
        elif ev.button_index==MOUSE_BUTTON_LEFT:_press_control("main","mouse")
        elif ev.button_index==MOUSE_BUTTON_RIGHT:player_action("alt")
    if ev is InputEventScreenTouch and ev.pressed and in_menu:
        menu_action(screen.hit(ev.position))

func turn_aim(angle:Vector2)->void:
    plan.mouse(self,angle)
    if not learning and mouse_idle>.78 and follow_ball and not third_person and not serving() and not human.airborne and human.prep<0. and phase in ["ready","toss","live"]:
        # Pick up from the visible head direction, not the pre-track body yaw.
        # When tracking a set, looking up at the ball must not copy an
        # out-of-court head angle onto the player's attacking shoulder.
        if not (assist.enabled and mode=="match" and cpu.duty=="spike" and cpu.receiver==active and not networked):
            shot_yaw=view.yaw
    mouse_idle=0.
    shot_yaw=wrapf(shot_yaw-angle.x,-PI,PI)
    if focus or human.airborne or serving():
        var drag:float=angle.y*.734
        if pending_shot_style()=="power" and assist.enabled and not learning and not serving() and not human.blocking and not human.contact_used:
            # A driven ball only has a few degrees to spare above the tape.
            var depth:float=absf(human.position.z)
            var precision:=lerpf(.315,.82,smoothstep(1.26,2.12,depth))
            drag*=lerpf(precision,.143,smoothstep(2.7,3.78,depth))
        shot_pitch=clampf(shot_pitch-drag,-.58,.39)
    else:
        look_pitch=clampf(look_pitch-angle.y,-.71,.67)

func _contact_event(ev:Dictionary)->Dictionary:
    var cue:String=ev.move
    var speed:float=ev.v.length()
    var gain:=1. # Spike gain is determined by newtons and distance below.
    if ev.move!="spike":gain=_impact_force(speed) if ev.move=="tip" else .58+.42*ev.q
    var force:=.0
    if ev.move=="spike":
        if ev.get("take","")=="power":cue="hammer" if speed*3.6>=86. else "smash"
        force=smoothstep(14.,31.,speed)
    elif ev.move=="block":
        var incoming:float=ev.incoming.length()
        if incoming>12.:
            cue="roof"
            gain=_impact_force(incoming)
        force=smoothstep(8.,24.,incoming)
    if ev.id!=active:gain*=lerpf(.87,.32,smoothstep(1.,16.,human.position.distance_to(ev.at)))
    var fx:={"cue":cue,"gain":gain,"force":force,"at":ev.at,"v":ev.v,"owner":ev.id==active,"blue":ev.move=="block","ground":false}
    if ev.move=="spike":fx.newtons=SpikeMeter.estimate_force(ev.incoming,ev.v)
    return fx

func _floor_event()->Dictionary:
    var slam:bool=last_kind in ["spike","block"] and floor_incoming.y<-6.3 and floor_incoming.length()>10.
    var force:=smoothstep(5.,18.,-floor_incoming.y) if slam else .0
    return {"cue":"slam" if slam else "floor","gain":lerpf(.79,1.,force) if slam else .93,
        "force":force,"at":last_floor,"v":floor_incoming,"owner":player_contact(),"blue":last_kind=="block","ground":true}

func _play_event(fx:Dictionary,at:float)->void:
    if fx.has("newtons"):audio.play_strike(fx.newtons,fx.gain)
    else:audio.play_cue(fx.cue,fx.gain)
    if fx.force>.02:impact.pulse(fx,at)

func _impact_force(speed:float)->float:
    return clampf(.42+.58*smoothstep(4.,20.,speed),.42,1.)

func _footfall(tag:String,strength:float)->void:
    last_foley=tag
    footfall_count+=1
    last_step=clock
    audio.play_cue(tag,strength)

func _shoes(before:Vector3,was_air:bool,cycle:int,dt:float)->void:
    # Footwork follows the planted foot, not a wall-clock sound loop.
    # Landing and braking replace a coincident step rather than doubling it.
    if human.airborne or phase not in ["live","ready","dead","toss"]:return
    if was_air:
        _footfall("land",clampf(-before.y*.19,.53,1.))
        return
    if human.action=="dive" or phase=="dead" or dt<=0.:return
    var speed:=Air.horizontal(human.velocity).length()
    var previous:=Air.horizontal(before).length()
    if previous>3.55 and (previous-speed)/dt>23. and clock-last_brake>.39 and clock-last_step>.105:
        last_brake=clock
        _footfall("brake",clampf(.18+.092*previous,.50,.94))
    elif cycle!=floori(human.gait/PI) and speed>.55 and clock-last_step>.152:
        _footfall("step",clampf(.31+.081*speed,.36,.94))

func wrist_pitch(kind:String)->float:
    # A tired hitter on the pipe meets the set lower and sends it more
    # slowly. Open the initial wrist angle from the setter's prediction.
    # Keep every mouse delta additive. No post-contact rescue or gate.
    if not assist.enabled or learning or networked or autopilot or mode not in ["spike","match"]:return shot_pitch
    if cpu.duty!="spike" or cpu.receiver!=active or kind=="tip":return shot_pitch
    var distance:float=smoothstep(1.42,2.95,cpu.predicted.z)
    var loss:=clampf(2.89-cpu.predicted.y,.0,.31)
    var pace:float=clampf(1.-human.power_factor(),.0,.32)
    var open:float=minf(.135,.406*loss+.072*pace)
    # An inside set and an off-net high ball consume most of the extra
    # height a fresh hitter has above the tape. Keep high-risk tight
    # angles possible and let an intentional mouse push close the wrist.
    var inside:float=smoothstep(.57,1.09,cpu.predicted.z)
    var tired:float=clampf(2.955-cpu.predicted.y,.0,.26)
    var turn:float=minf(.146,.54*tired+.04*pace)*inside
    if kind=="roll":turn*=1.28
    if kind=="drive":turn*=.50
    return shot_pitch+lerpf(turn,open,distance)

func timing_for_swing()->String:
    if assist.enabled and not online_active:
        var label:String=assist.swing.timing(self)
        if label!="":return label
    return super.timing_for_swing()

func pending_shot_style()->String:
    if human.action=="tip":return "tip"
    if human.action=="spike":return human.move_style if human.move_style in ["power","cut","roll","drive"] else ""
    if online_active:
        var pending:String=online.mirror.pending_style
        return "tip" if pending=="alt" else pending
    if not assist.relevant(self) or cpu.duty!="spike":return ""
    var style:String=assist.strike if assist.strike!="" else assist.run_style
    if style=="main":
        var option:int=assist.swing.choice(self)
        if option>=0:return assist.swing.SHOTS[option]
    if style=="alt":return "tip"
    return style if style in ["power","cut"] else ""

func _reset_stands()->void:
    hall.reset_reaction()
    audio.stop_crowd()
    calls.silence()

func _cheer(team:int,scored:bool)->void:
    hall.react(team,scored)
    audio.crowd(team,scored)

func _consume()->void:
    for ev in events:
        match ev.tag:
            "play_call":
                if sound_on and phase=="live" and not paused_play and not replaying and not learning and mode=="match" and ev.setter<6:
                    calls.call_route(ev.route)
            "touch":
                plan.contact(self,ev)
                report.touch(self,ev)
                if mode=="spike" and not learning:attack_report.touch(self,ev)
                if ev.move in ["spike","tip","serve"] or athletes[ev.id].team!=human.team:calls.silence()
                var fx:=_contact_event(ev)
                if ev.id==active:
                    pad.rumble(self,fx.force)
                    last_impact=fx.cue
                    if ev.move=="block":block_touches+=1
                    if ev.move=="spike":
                        spike_meter.record(ev.incoming,ev.v,human.stroke_result,ev.at.y,ev.get("lift",.0))
                        top_spike=maxf(top_spike,spike_meter.speed_kmh)
                        audio.play_spike_meter(spike_meter.speed_kmh)
                        top_contact=maxf(top_contact,ev.at.y)
                _play_event(fx,clock)
                if ev.move=="serve":_cheer(athletes[ev.id].team,false)
                impact.start(self,ev)
                if ev.id==active:flash_clock=.18
            "net":audio.play_cue("net")
            "bounce":audio.play_cue("floor",.39)
            "point":
                report.point(self)
                if mode=="spike" and not learning:
                    attack_report.point(self,strike_log[-1] if not strike_log.is_empty() else {})
                calls.silence()
                hall.set_score(score[0],score[1])
                if last_floor.is_finite():
                    if player_contact() and last_kind=="block" and winner==0:block_points+=1
                    if impact.pinned(self):floor_pins+=1
                    var landing:=_floor_event()
                    last_floor_cue=landing.cue
                    _play_event(landing,clock)
                if last_floor_cue=="slam":whistle_at=clock+.105
                else:audio.play_cue("whistle",.76)
                if mode=="match":_cheer(ev.winner,true)
                elif success_this_point or (mode=="learn_serve" and ev.winner==0 and last_kind=="serve"):
                    _cheer(0,true)
                if replay_frames.size()>3:last_rally=replay_frames.duplicate()
            "ready":
                last_floor_cue=""
                whistle_at=-1.
                impact.reset()
                spike_meter.reset()
                if mode!="spike" or attempts==0:shot_pitch=-.129
                if mode=="spike" and assist.enabled and not learning:
                    var feet:Vector3=cpu.routes.drill_foot
                    shot_yaw=atan2(feet.x+.25,feet.z+7.05)
                look_pitch=0.
                view.reset(self)
                replay_frames.clear()
            "end":
                pad.reset()
                _capture_mouse(false)
                if last_saved!=game_serial and not learning and not autopilot:
                    var won:bool=score[0]>score[1]
                    var reward_mode:="clutch" if clutch.playing else mode
                    var units:int=clutch.finish(won) if clutch.playing else successes
                    reward_points=growth.award(reward_jersey(),reward_mode,won,units)
                    reward_tickets=scout.award(reward_mode,won,units)
                    if reward_points>0 or reward_tickets>0:growth_unsaved=true
                    if mode=="match" and not clutch.playing:
                        matches+=1
                        wins+=int(score[0]>score[1])
                        tour.finish(score[0]>score[1])
                    if mode=="rush":rush_best=maxi(rush_best,successes)
                    last_saved=game_serial
                    _save()
    events.clear()

func _physics_process(dt:float)->void:
    if scene_alive and online_active:
        online.physics(dt)
        return
    if not scene_alive or phase=="menu" or paused_play or replaying:return
    if learning and tutorial.frozen:return
    if not test_controls:
        manual_dir=bindings.movement()
        var stick:Vector2=pad.movement()
        if pad.active and manual_dir==Vector3.ZERO:manual_dir=Vector3(stick.x,0.,stick.y)
        human.sprinting=(pad.active and pad.sprint) or Input.is_physical_key_pressed(KEY_SHIFT)
    if learning and tutorial.index not in [0,6]:manual_dir=Vector3.ZERO
    # A mode switch cannot change the palm width of a committed stroke.
    if human.free_to_act() and not human.blocking:
        human.manual_timing=assist.normal and not learning and not autopilot
    gentle_serve=assist.enabled and mode=="receive" and not learning
    assist.tick(self)
    plan.aim(self)
    var previous_velocity:Vector3=human.velocity
    var previous_air:bool=human.airborne
    var previous_cycle:=floori(human.gait/PI)
    var prior_phase:=phase
    super._physics_process(dt)
    if phase=="dead" and phase_time>.48:point_pose.apply(self)
    if prior_phase==phase or phase=="dead":_shoes(previous_velocity,previous_air,previous_cycle,dt)
    # Keep the impact sample even between regular recording ticks. A hard
    # spike travels farther than a ball diameter in one ordinary video frame.
    var fast:bool=human.action in ["spike","tip"] and absf(human.swing)<.095
    var due:bool=absf(last_touch_time-clock)<.000001 or _new_landing() or clock-last_record>=(.0078 if fast else .016)
    var captured:Dictionary
    if not learning and phase in ["toss","live","dead"] and due and (phase!="dead" or phase_time<=.468):
        captured=_snapshot()
        replay_frames.append(captured)
        if replay_frames.size()>420:replay_frames.pop_front()
        last_record=clock
    if phase=="dead" and phase_time>.475 and phase_time<=.475+dt:
        last_rally=replay_frames.duplicate()
        report.remember(self)
    _consume()
    if whistle_at>=.0 and clock>=whistle_at:
        if phase=="dead":audio.play_cue("whistle",.69)
        whistle_at=-1.
    impact.trace(self)
    if not captured.is_empty():impact.record_trail(captured)
    if learning:
        Engine.time_scale=tutorial.tick(self,dt)
        return
    var scale_time:=1.
    if focus:
        # The windup is the aiming window. Accelerate into contact; the
        # outbound ball and follow-through run at full match speed.
        var eta:float=cpu.arrival-clock
        if human.action in ["spike","tip"]:eta=-human.swing
        scale_time=lerpf(1.,motion_rate,smoothstep(.018,.131,eta))
        if assist.enabled and assist.swing.reading(self):
            # Only deliberate holds stretch the decision window. Tap,
            # flight after contact and opponent rallies keep their pace.
            scale_time=lerpf(scale_time,maxf(.185,motion_rate*.59),smoothstep(.10,.164,eta))
        if assist.normal and not human.swung_this_jump and cpu.receiver==active and cpu.duty=="spike":
            # Leave time to read all three choices. The ball and the actor
            # still advance on one clock and no command is queued.
            scale_time=lerpf(1.,maxf(.19,motion_rate*.61),smoothstep(.01,Timing.CLOSE,eta))
    elif phase=="live" and cpu.receiver==active:
        var remaining:float=cpu.arrival-clock
        if remaining>.01 and remaining<(.76 if assist.enabled else .61):
            if cpu.duty=="spike":
                scale_time=lerpf(.74 if assist.enabled else .84,1.,smoothstep(.31,.655,remaining))
            else:scale_time=.55 if assist.enabled else .64
    if last_kind=="spike" and last_team==0 and clock-last_touch_time<.16:scale_time=1.
    Engine.time_scale=scale_time

func _process(dt:float)->void:
    if not scene_alive:return
    var real_delta:=minf(.1,dt/maxf(.01,Engine.time_scale))
    if not (gallery.fullscreen and gallery.frozen):stage_time+=real_delta
    if market.page!="":market.update(self,real_delta)
    stat_flash=maxf(0.,stat_flash-real_delta)
    skill_repeat.tick(self,real_delta)
    mouse_idle+=real_delta
    if online_active:online.process(real_delta)
    else:pad.update(self,real_delta)
    flash_clock=maxf(.0,flash_clock-real_delta)
    if replaying:_advance_replay(real_delta)
    # The static, full-screen art covers the entire main viewport. Keep
    # the separate spinning prize ball viewport running during reveals.
    var covered:bool=not online_active and phase=="menu" and (market.page!="" or (pause_panel!="tour" and screen.lobby.poster()!=null))
    var vp:=get_viewport()
    if vp.disable_3d!=covered:
        if covered:
            # Restore the selected actor and pose once after the tour camera,
            # without evaluating a hidden rig every frame.
            view.update(self,.0)
        vp.disable_3d=covered
    if not paused_play and not covered:
        if gallery.fullscreen and gallery.frozen:real_delta=.0
        if spike_meter.is_active():spike_meter.advance(real_delta)
        impact.contact_shape(self)
        view.update(self,real_delta)
        impact.expose(view.camera,self)
        if learning:tutorial.render_step(self,real_delta)
    screen.queue_redraw()

