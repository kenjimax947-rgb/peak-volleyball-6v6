extends "res://qa/fixture.gd"
## Run with --fixed-fps 60 and an isolated APPDATA. Pass -- photos for PNGs.
## Measure wrist and palm bones as well as the screen-space head envelope.
var peaks:={}
var cases:=0
var extremes:={}
var bad:=[]
var frames:=0

func peak(key:String,x:float,tag:String,k:int,f:int)->void:
    if x>peaks.get(key,-INF):
        peaks[key]=x
        extremes[key]=[tag,k,f]

func capture(stage,n:int,tier:int,motion:int)->void:
    var p=stage.actor
    var j:Array=p.model.joints
    var cam:Camera3D=stage.lens
    var tag:="%02d-%d-%d"%[n,tier,motion]
    var prev:=[]
    var lens0:Transform3D=cam.global_transform
    var rot0:float=p.rotation.y
    var slow:bool=motion==2
    var step:=.0
    var speed:=.0
    var peak_k:=0
    var peak_f:=0
    var worst:=[0,0]
    var palm_gap:=INF
    var err:=0.
    var nearest:=INF
    var near_frame:=0
    for tick in range(191):
        var t:=tick/120.
        stage.pose(t)
        var m:Transform3D=p.model.global_transform
        var skull:Vector3=j[2].origin
        var top:Vector2=cam.unproject_position(m*(skull+Vector3.UP*.148))
        peak("head_top",-top.y,tag,2,tick)
        if slow and (cam.global_transform!=lens0 or not is_equal_approx(cam.fov,34.) or p.rotation.y!=rot0):
            check(false,"steady camera "+tag)
            break
        for k in [3,6]:
            var elbow:Vector3=j[k]*Vector3(0,-.313,0)
            var wrist:Vector3=j[k+1]*Vector3(0,-.287,0)
            err=maxf(err,maxf(wrist.distance_to(j[k+2].origin),elbow.distance_to(j[k+1].origin)))
            var hand:Transform3D=j[k+2]
            var palm:Vector3=hand*Vector3(0,-.083,0)
            var gap:float=palm.distance_to(skull)
            palm_gap=minf(palm_gap,gap)
            peak("palm_head",-gap,tag,k+2,tick)
            peak("wrist_head",-wrist.distance_to(skull),tag,k+2,tick)
            var screen:Vector2=cam.unproject_position(m*palm)
            var edge:float=minf(screen.x,stage.world.size.x-screen.x)
            peak("palm_edge_x",-edge,tag,k+2,tick)
            if wrist.y>1.31:
                peak("lifted_edge",-minf(edge,screen.y),tag,k+2,tick)
            if not prev.is_empty():
                for i in [k,k+1,k+2]:
                    var d:float=prev[i].origin.distance_to(j[i].origin)
                    var before:Quaternion=prev[i].basis.get_rotation_quaternion()
                    var now:Quaternion=j[i].basis.get_rotation_quaternion()
                    var delta:=rad_to_deg(before.angle_to(now))
                    peak("step"+str(i),d,tag,i,tick)
                    peak("turn"+str(i),delta,tag,i,tick)
                    if delta>step:
                        step=delta
                        peak_k=i
                        peak_f=tick
                    if d>speed:
                        speed=d
                        worst=[i,tick]
        if not slow and (tier==4 or n==12) and t>.24 and t<.98:
            for a in [.037,.082,.121,.156]:
                var palm_a:Vector3=j[5]*Vector3(.0,-a,.0)
                for b in [.037,.082,.121,.156]:
                    var d:float=palm_a.distance_to(j[8]*Vector3(.0,-b,.0))
                    if d<nearest:
                        near_frame=tick
                        nearest=d
        prev=j.duplicate()
        frames+=1
    if is_finite(nearest):
        peak("largest_clap_gap",nearest,tag,5,near_frame)
        peak("smallest_clap_gap",-nearest,tag,5,near_frame)
        if motion==1 and tier==4 and n in [9,12,18]:print("CLAP ",tag," min axis gap ",nearest," @ ",near_frame)
    peak("arm_error",err,tag,0,0)
    if step>16. or speed>.095 or palm_gap<.154:
        print("ALERT ",tag," max rotation degrees ",step," @ ",peak_k," frame ",peak_f," max speed ",speed," @ ",worst," palm gap ",palm_gap)
        bad.append(tag)
    check(err<.00025,"arm lengths "+tag)
    stage.hide()
    var old:Array=p.model.joints.duplicate()
    stage.pose(.5)
    check(stage.world.render_target_update_mode==SubViewport.UPDATE_DISABLED and p.model.joints==old,"inactive "+tag)
    stage.show_kit(g,n,tier)
    stage.pose(.53)
    check(not stage.ceremony and p.model.uniform.get_shader_parameter("expression").is_equal_approx(Vector3(.215,.055,.047)),"inspect neutral "+tag)
    var body=p.model.joints.duplicate()
    stage.show_kit(g,n,tier,true)
    stage.pose(.53)
    var offset:float=maxf(p.model.joints[5].origin.distance_to(body[5].origin),p.model.joints[8].origin.distance_to(body[8].origin))
    check(offset<.0001 if slow else offset>.06,"motion separation "+tag)
    stage.hide()
    cases+=1

func shoot(stage)->void:
    var out:=OS.get_user_data_dir().path_join("shots")
    DirAccess.make_dir_recursive_absolute(out)
    for mode in [1]:
        g.preferences.values.motion=mode
        for n in [5,6,9,12,18]:
            stage.show_kit(g,n,5,true)
            for t in [.38,.54,77./120.,.65,.71,.83]:
                stage.pose(t)
                for i in 2:await RenderingServer.frame_post_draw
                var file:=out.path_join("motion%d_%d_%03d.png"%[mode,n,roundi(t*100)])
                check(stage.world.get_texture().get_image().save_png(file)==OK,"shot "+file)
            stage.hide()

func run()->void:
    await setup()
    var stage=g.market.stage
    var before:=[g.jersey,g.scout.total,g.scout.tickets,g.scout.history.duplicate(true),g.roster.starters.duplicate(),g.score.duplicate()]
    var original:int=g.preferences.values.motion
    for movement in [0,1,2]:
        g.preferences.values.motion=movement
        for n in g.Roster.HOME:
            for grade in [4,5]:
                stage.show_kit(g,n,grade,true)
                check(stage.actor.number()==n and stage.actor.model.uniform.get_shader_parameter("kit_style")==grade,"correct kit")
                capture(stage,n,grade,movement)
    print("TOTAL ",cases," setups ",frames," frames")
    print("PEAKS ",peaks)
    print("EXTREMES ",extremes)
    print("ALERTS ",bad)
    check(cases==78 and frames==78*191,"coverage")
    check(bad.is_empty(),"unexpected angular or positional jump")
    check(peaks.head_top<.0 and peaks.lifted_edge<.0,"framing")
    if "photos" in OS.get_cmdline_user_args():await shoot(stage)
    g.preferences.values.motion=original
    var after:=[g.jersey,g.scout.total,g.scout.tickets,g.scout.history,g.roster.starters,g.score]
    check(before==after,"preview leaves captain, ledger, roster and points unchanged")
    await finish_fixture()
