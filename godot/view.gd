extends Node3D
## All court marks are projections of the current flight or a possible strike.
const Air=preload("res://air.gd")
var camera:=Camera3D.new()
var point_cam=preload("res://point_camera.gd").new()
var exhibition=preload("res://show_ball.gd").new()
var foot_mark:MeshInstance3D
var aim_mark:MeshInstance3D
var ball_shadow:MeshInstance3D
var floor_mark:MeshInstance3D
var floor_pulse:MeshInstance3D
var warning_mark:MeshInstance3D
var focus_mark:MeshInstance3D
var pointer:Vector3=Vector3.INF
var aim_valid:=false
var aim_note:=""
var aim_route:Dictionary={}
var reach_view:=.0
var yaw:=0.
var pitch:=0.
var look_velocity:=0.
var behind_ball:=false
var hud_anchor:=Vector2.ZERO
var angle_clock:=0.
var hand_cam:=Vector3.ZERO
var shoulder_lean:=.0
var last_id:=-1
var role_prompt:=""
var smooth_pos:=Vector3.ZERO
var height_frame:=.0
var service_frame:=.0
var main_position:=Vector3.ZERO
var power_length:=0.
var camera_mode:=false
var portrait_key:=OmniLight3D.new()
var portrait_fill:=OmniLight3D.new()
var backdrop:=MeshInstance3D.new()
var backdrop_material:=ShaderMaterial.new()

func _ready()->void:
    add_child(exhibition)
    portrait_key.omni_range=2.65
    portrait_key.light_energy=.39
    portrait_key.light_color=Color("ffe0c8")
    portrait_key.position=Vector3(.78,2.53,4.67)
    add_child(portrait_key)
    portrait_fill.omni_range=1.96
    portrait_fill.light_energy=.254
    portrait_fill.light_color=Color("bddfff")
    portrait_fill.position=Vector3(-.86,2.21,5.98)
    add_child(portrait_fill)
    camera.near=.029
    camera.far=70.
    add_child(camera)
    camera.current=true
    backdrop_material.shader=preload("res://ui/showcase.gdshader")
    backdrop.mesh=QuadMesh.new()
    backdrop.material_override=backdrop_material
    backdrop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    camera.add_child(backdrop)
    foot_mark=_mark(.373,.316,Color("26f3fe"),8)
    aim_mark=_mark(.351,.287,Color("ffdd34"),4)
    warning_mark=_mark(.35,.276,Color("ff552f"),4)
    focus_mark=_mark(.31,.27,Color("ffe544"),6)
    ball_shadow=_mark(.105,0.,Color(.028,.035,.078,.38),1)
    floor_mark=_mark(.28,.195,Color("ffdf3d"),4)
    floor_pulse=_mark(.62,.566,Color("fffae3"),1)

func _mark(outer:float,inner:float,col:Color,count:int)->MeshInstance3D:
    var mat:=StandardMaterial3D.new()
    mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color=col
    mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    var mesh:=ImmediateMesh.new()
    for seg in count:
        mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,mat)
        var steps:=maxi(5,ceili(56./count))
        for j in steps+1:
            var alpha:=TAU*(float(seg)+float(j)/steps*(.91 if count>1 else 1.))/count
            var dir:=Vector3(cos(alpha),0,sin(alpha))
            mesh.surface_add_vertex(dir*outer)
            mesh.surface_add_vertex(dir*inner)
        mesh.surface_end()
    var part:=MeshInstance3D.new()
    part.mesh=mesh
    part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(part)
    return part

func approach_pitch()->float:
    var extra_height:=clampf(1.78-get_viewport().get_visible_rect().size.aspect(),0.,.75)
    return -.326-.17*extra_height

func reset(g)->void:
    exhibition.visible=false
    yaw=g.shot_yaw
    pitch=.025
    hand_cam=Vector3.ZERO
    shoulder_lean=.0
    reach_view=.0
    height_frame=.0
    service_frame=1. if g.mode=="match" and g.phase in ["ready","toss"] else .0
    smooth_pos=Vector3.ZERO
    last_id=-1
    camera.fov=77.

func _preview(g)->void:
    var p=g.human
    var at:Vector3=p.position
    var full:bool=g.preview_action and g.market.page==""
    var wide:float=get_viewport().get_visible_rect().size.aspect()
    var showcase:bool=full and g.jersey==9
    var cinema:bool=g.gallery.fullscreen
    var move:=""
    if full:move=g.SPIKE_CLIPS[g.preview_index()] if showcase else exhibition.MOVES[p.shirt_id]
    var t:float=g.preview_time() if full else .0
    var jump:=.0 if not full or move in ["set","dive"] else .526 if move=="serve" else .763
    var height:=maxf(.0,jump-.5*Air.GRAVITY*t*t)
    var up:=height/jump if jump>0. else .0
    var reach:=smoothstep(-.61,-.22,t)*(1.-smoothstep(.10,.54,t))
    # A small contact push-in in the larger viewer. The stable setting
    # leaves magnification fixed for the whole gesture.
    var closer:float=smoothstep(.12,.965,up)*sqrt(g.preferences.motion) if cinema else .0
    var tall:float=p.model.scale.y
    # The menu uses a centred 16:9 safe area even in a tall window.
    var detail:int=0 if full or (g.upgrading and not cinema) else g.portrait_focus
    var range_m:float=[1.63,4.25*tall,1.514,1.30][detail+2]
    var distance:=4.32 if move=="set" else 4.80 if move=="dive" else 5.14 if move=="serve" else 5.78
    if move=="serve":closer*=.42
    if full:distance*=lerpf(1.,tall,.73)*(1.-.177*closer)
    # A long or narrow-aspect lens could previously cross the physical net
    # at z=0 and put its tape through the player. Keep the camera in front
    # of the net and compensate with field of view, including on 4:3 screens.
    var framing:=(distance if full else range_m)*maxf(1.,(16./9.)/wide)
    var dist:=minf(framing,4.80)
    var lens:=49. if full else 27. if detail==1 else 42.
    camera.fov=rad_to_deg(2.*atan(tan(deg_to_rad(lens*.5))*framing/dist))
    var actual_width:=2.*dist*tan(deg_to_rad(camera.fov*.5))*wide
    var shift:=actual_width*minf(.181, .322/wide)
    if detail!=0:shift*=.748
    if full:shift=actual_width*minf(.155,.276/wide)
    elif not g.model_view and not g.upgrading and g.market.page=="":
        # Leave the shirt number clear of the lower right identity plate.
        shift=actual_width*minf(.10,.178/wide)
    if cinema:shift=.0
    var behind:=dist+1.64
    backdrop.position.z=-behind
    backdrop.scale=Vector3(wide,1.,1.)*behind*tan(deg_to_rad(camera.fov*.5))*2.04
    backdrop_material.set_shader_parameter("preview",1. if full else 0.)
    backdrop_material.set_shader_parameter("center",.5+shift/actual_width)
    var pivot:=at+Vector3(shift,1.38,0)
    var pos:=at+Vector3(shift,1.563,-dist)
    var adjustment:float=.056+(tall-1.)*2.10
    if full:
        # Contact and landing share the same lens. A small pan follows the
        # raised hands without pushing the landing shoes below the timeline.
        var level:=1.085+.406*reach
        if move=="set":level=.865+.114*reach
        elif move=="dive":level=.94-.14*reach
        elif move=="serve":level=.977+.345*reach
        if cinema:level-=.081*(1.-up)
        level+=.171*closer
        pivot.y=at.y+level
        pos.y=pivot.y+(.78 if move=="dive" else .138)
        adjustment=(tall-1.)*level
    if detail<0:
        var level:float=.204 if detail==-2 else .75
        pivot.y=at.y+level
        pos.y=pivot.y+(.32 if detail==-2 else .17)
        adjustment=(tall-1.)*level
    portrait_key.position.y=1.17 if detail==-2 else 2.53
    portrait_fill.position.y=.68 if detail==-2 else 2.21
    camera.position=pos+Vector3.UP*adjustment
    camera.look_at(pivot+Vector3.UP*adjustment)
    # Footwork already supplies breathing, head turns and upper body sway.
    # Keep planted feet fixed unless the player drags to rotate the model.
    var angle:=.0 if cinema else -.264
    if full:angle={"block":-.38,"set":-.57,"serve":-.67,"dive":-1.13}.get(move,-.70)
    p.rotation.y=angle+g.portrait_yaw
    p.model.set_eyes(false)
    p.model.position.y=height if full else .0
    p.relaxed=.0 if full else 1.
    p.head_pitch=-.021
    var live_time:float=p.body_clock
    p.body_clock=g.stage_time
    p._pose(.0,false)
    p.body_clock=live_time
    if full:
        var weight:=smoothstep(-.754,-.606,t)*(1.-smoothstep(.635,.962,t))
        p.model.sample(move,t,weight)
        exhibition.sample_at(p,move,t,jump,camera)
        p.model.preview_target=exhibition
    p.model.sync_mesh(g.stage_time,up if full else .0)
    if detail==1:
        # Register the close lens to the actual pose instead of a fixed height.
        var skull:Vector3=p.model.to_global(p.model.joints[2].origin)
        camera.position=skull+Vector3(shift,.012,-dist)
        camera.look_at(skull+Vector3(shift,-.028,0))

func update(g,dt:float)->void:
    point_cam.showing=false
    exhibition.visible=false
    aim_mark.visible=false
    foot_mark.visible=false
    warning_mark.visible=false
    focus_mark.visible=false
    ball_shadow.visible=false
    floor_mark.visible=false
    floor_pulse.visible=false
    pointer=Vector3.INF
    aim_route={}
    var campus:bool=g.phase=="menu" and g.pause_panel in ["tour","online"]
    portrait_key.visible=g.phase=="menu" and not campus
    backdrop.visible=portrait_key.visible
    portrait_fill.visible=portrait_key.visible
    if g.phase=="menu":
        g.human.visible=not campus
        if campus:
            # A real view of the selected hall. Keep the playing area to
            # the right of the list and above the bottom scouting strip.
            var angle:=.43+.06*sin(g.stage_time*.21)
            camera.position=Vector3(sin(angle)*16.8,6.7,cos(angle)*16.8)
            camera.fov=62.
            camera.look_at(Vector3(-5.48,3.46,2.5))
            return
        _preview(g)
        return
    var p=g.human
    var b:Vector3=g.ball.position
    if point_cam.frame(g,camera):
        p.model.set_eyes(false)
        p.marker.visible=false
        return
    var wide:bool=g.third_person or g.replaying or g.phase=="end"
    p.model.set_eyes(not wide)
    p.marker.visible=wide and not g.replaying
    if wide:
        camera.fov=55.
        var center_x:float=clampf(p.position.x*.22+b.x*.11,-1.8,1.8)
        var lead_z:float=clampf(p.position.z,1.,9.)
        var at:=Vector3(center_x,.93,lead_z*.17)
        var pos:=Vector3(center_x*.72,6.84+lead_z*.27,11.26+lead_z*.39)
        if g.mode=="match" and not g.replaying:
            # Include the entire baseline during the serve, even when the
            # controlled athlete is at the net. Ease into the moving lens
            # after contact rather than snapping to a new camera position.
            var waiting:bool=g.phase in ["ready","toss"]
            service_frame=lerpf(service_frame,1. if waiting else .0,1.-exp(-dt*(10. if waiting else 6.)))
            at=at.lerp(Vector3(center_x*.46,.74,2.66),service_frame)
            pos=pos.lerp(Vector3(center_x*.45,9.4,15.8),service_frame)
        if g.mode=="set" and not g.replaying:
            at=Vector3(center_x*.56,1.12,1.38)
            pos=Vector3(center_x*.51,7.49,13.54)
        if g.replaying and g.replay_lens!=1:
            pos=Vector3(10.7,4.55,6.6)
            at=Vector3(b.x*.48,1.85,b.z*.36)
            if g.replay_close:
                # View from the sideline with both feet and the striking
                # hand framed. Keep the camera on the hitter's side of the net.
                var subject=g.athletes[g.replay_subject] if g.replay_subject>=0 else p
                var feet:=Air.horizontal(subject.position)
                # Look from the inside at a pin attack, clear of the padded
                # posts. Open out to show the first bounce after contact.
                var after:=smoothstep(.002,.212,g.replay_time-g.replay_impact)
                var follow:=Air.horizontal(b-feet).limit_length(3.84)
                at=feet+Vector3(.0,1.688-.367*after,-.23)+follow*(.39*after)
                var lift:=maxf(.0,subject.position.y-.9)
                at.y+=lift*(1.-.48*after)
                pos=feet+Vector3(g.replay_angle*(4.55+.38*lift),2.31+.62*after+.8*lift,.38)
                camera.fov=47.+9.6*after+3.8*lift
        if not (g.replaying and g.replay_close):
            # Leave headroom for the whole set, including its arc preview.
            # Follow a rising contact gradually and release slowly on impact.
            var ceiling:=maxf(b.y,p.position.y+2.3)
            if not g.replaying and (g.tactics.incoming(g) or (g.mode=="set" and g.phase=="ready")) and g.tactics.target.is_finite():
                for pt in g.tactics.arc:ceiling=maxf(ceiling,pt.y)
            var desired:=maxf(ceiling-4.62,.0)
            height_frame=lerpf(height_frame,desired,1.-exp(-dt*(11. if desired>height_frame else 3.8)))
            at.y+=height_frame*.82
            camera.fov+=height_frame*2.95
        if smooth_pos==Vector3.ZERO:smooth_pos=pos
        smooth_pos=smooth_pos.lerp(pos,1.-exp(-dt*6.))
        camera.position=smooth_pos
        camera.look_at(at)
        hand_cam=Vector3.ZERO
        shoulder_lean=.0
    else:
        var local:Vector3=p.model.joints[2].origin
        var attacking:bool=p.airborne and not p.blocking and g.phase=="live" and not p.contact_used
        var lead:float=smoothstep(.0,.125,p.jump_clock) if attacking else .0
        reach_view=lerpf(reach_view,lead,1.-exp(-dt*(34. if attacking else 11.)))
        local+=Vector3(0,.046+.036*reach_view,-.097+.315*reach_view)
        var close_attack:float=1.-smoothstep(1.37,1.93,absf(p.position.z)) if not g.learning else .0
        var soaring:=smoothstep(1.04,3.87,p.position.y) if attacking and g.focus else .0
        var steep:float=soaring*close_attack if g.pending_shot_style()=="power" else .0
        # Keep the shoulder below the bottom edge on a close approach.
        # This preserves a continuous upper arm in the first-person rig.
        var angled:bool=g.mode in ["match","spike"] and not g.learning and not g.autopilot and not g.networked
        local.z+=(.048 if angled else .188)*close_attack*reach_view
        local.z+=.055*soaring
        if g.serving():local.z+=.075
        local.y=clampf(local.y,.30,1.729)
        if p.action!="dive":local.y=maxf(1.34,local.y)
        if not p.airborne:local.x*=.62
        var eye:Vector3=p.model.to_global(local)
        # A right-handed hitter tracks the set to the left of the cocked
        # elbow. Separate the two sight lines during loading, then settle
        # with the follow-through. Only the local camera moves.
        var watching:bool=attacking and g.cpu.receiver==p.uid and g.cpu.duty=="spike" and not g.learning and not g.networked and not g.autopilot
        var lean:float=.184*close_attack*reach_view if watching else .0
        shoulder_lean=lerpf(shoulder_lean,lean,1.-exp(-dt*(28. if watching else 12.)))
        eye-=Vector3(cos(yaw),.0,-sin(yaw))*shoulder_lean
        if hand_cam==Vector3.ZERO or hand_cam.distance_to(eye)>1.42:hand_cam=eye
        hand_cam=hand_cam.lerp(eye,1.-exp(-dt*35.))
        camera.position=hand_cam
        var offset:=b-hand_cam
        var horiz:=maxf(.01,Air.horizontal(offset).length())
        var look_to:=atan2(offset.y,horiz)
        var target_yaw:float=g.shot_yaw
        var look:=.012
        if not g.serving() and g.phase in ["live","toss","ready"]:
            var auto_angle:=clampf(atan2(-offset.x,-offset.z),-2.58,2.58)
            var guided:bool=g.learning and g.tutorial.index in [0,1]
            var free_look:bool=not g.follow_ball or p.airborne or p.prep>=0. or g.learning
            if not free_look:
                var track_limit:=.79 if g.cpu.receiver!=p.uid else .44
                if g.cpu.receiver==p.uid and g.cpu.duty=="set":track_limit=.91
                var tracking_weight:float=smoothstep(.78,1.56,g.mouse_idle)*track_limit
                if g.cpu.duty=="spike" and g.cpu.receiver==p.uid:
                    tracking_weight*=1.67*smoothstep(.29,.83,g.cpu.arrival-g.clock)
                target_yaw=lerp_angle(g.shot_yaw,auto_angle,tracking_weight)
            var tracking:float=.56 if g.cpu.receiver==p.uid else .71
            if g.cpu.receiver==p.uid and g.cpu.duty=="set":tracking=.82
            look=clampf(look_to*tracking,-.66,.89)+g.look_pitch if g.follow_ball and not guided else g.look_pitch
            if g.learning and g.tutorial.index in [3,4,5,6] and not p.airborne and not g.tutorial.acted and g.phase in ["ready","live"]:
                # The overhead pass arrives from behind the setter. Show the
                # actual feed first and ease back to the attacking direction.
                var follow:=.94
                if g.tutorial.index>=5 and g.phase=="live":
                    follow*=smoothstep(.255,.65,g.cpu.arrival-g.clock)
                target_yaw=lerp_angle(g.shot_yaw,auto_angle,follow)
                look=clampf(.85*look_to,-.57,1.29)
            if g.running_lesson and g.phase=="ready":
                target_yaw=.245
                look=approach_pitch()
            if g.focus or (p.airborne and g.cpu.receiver==p.uid):
                target_yaw=g.shot_yaw
                # Balance the vertical angle between the hand and far court.
                # Yaw stays fully manual. The ball never moves with the lens.
                look=clampf(look_to*.47+g.shot_pitch*.43-.025,-.32,lerpf(.54,.302-.077*smoothstep(.165,.253,p.jump_clock),close_attack))
                # The point of impact and a deep downward aim span a wider
                # angle at four metres. Bias the view, never the mouse aim.
                look-=.244*soaring+.118*steep
                if watching and g.follow_ball:
                    look+=.174*smoothstep(.191,.328,g.cpu.arrival-g.clock)
            if g.follow_ball and g.last_touch==g.active and g.last_kind in ["spike","block"] and g.clock-g.last_touch_time<.36:
                # Follow the descent through a short, steep hit. Do not take
                # the aim or mouse yaw away from the hitter.
                look=clampf(look_to*.94,-.87,.43)
            if p.action=="dive":look=clampf(look,-.2,.23)
        elif g.serving():
            look=clampf((g.shot_pitch+.156)*.78-.128,-.4,.37)
            if g.phase=="toss":look+=.217*sin(clampf(g.phase_time/.83,.0,1.)*PI)
        elif g.follow_ball and g.impact.landed(g):
            # Keep the first bounce visible long enough to judge depth.
            var landing:Vector3=g.last_floor-camera.position
            look=clampf(.88*atan2(landing.y,Air.horizontal(landing).length()),-.89,.01)
        else:look=.01
        yaw=lerp_angle(yaw,target_yaw,1.-exp(-dt*(27. if g.mouse_idle<.25 else 10.)))
        pitch=lerpf(pitch,look,1.-exp(-dt*12.8))
        # A single, damped follow-through from the hitting shoulder. Never
        # move the input yaw, the reticle or the ball to simulate impact.
        var kick:float=g.impact.kick(g)*g.preferences.motion
        camera.rotation=Vector3(pitch-.087*kick,yaw+.014*kick,p.velocity.x*-.0016*g.preferences.motion-.025*kick)
        camera.position-=camera.basis.z*.088*kick
        var target_fov:float=77.+reach_view*(20.5+9.3*close_attack if g.focus else 10.)+kick*13.3
        target_fov+=12.*soaring+4.8*steep
        camera.fov=lerpf(camera.fov,target_fov,1.-exp(-dt*13.))
        smooth_pos=Vector3.ZERO
    if g.replaying or g.phase=="end":return
    if g.impact.landed(g):
        var elapsed:float=g.phase_time
        var legal:bool=Air.in_bounds(g.last_floor) and g.last_floor.z<0.
        floor_mark.visible=true
        floor_mark.position=g.last_floor+Vector3.UP*.018
        floor_mark.scale=Vector3.ONE*(1.+.47*(1.-smoothstep(.0,.207,elapsed)))
        floor_mark.mesh.surface_get_material(0).albedo_color=(Color("45eaff") if g.last_kind=="block" else Color("ffdf3d")) if legal else Color("ff4637")
        if elapsed<.345 and g.last_floor_cue!="slam":
            floor_pulse.visible=true
            floor_pulse.position=g.last_floor+Vector3.UP*.019
            floor_pulse.scale=Vector3.ONE*(.38+.91*(1.-pow(1.-elapsed/.345,2.)))
            floor_pulse.mesh.surface_get_material(0).albedo_color=Color(1.,.97,.85,1.-smoothstep(.04,.345,elapsed))
    ball_shadow.visible=true
    ball_shadow.position=Vector3(b.x,.012,b.z)
    ball_shadow.scale=Vector3.ONE*clampf(1.15-.11*b.y,.48,1.1)
    var lane:Vector3=g.approach_target()
    if lane.is_finite() and not p.airborne and p.prep<0.:
        foot_mark.visible=true
        foot_mark.position=lane+Vector3.UP*.016
        foot_mark.rotation.y=g.clock*.86
        foot_mark.scale=Vector3.ONE*(1.13+.11*sin(g.clock*7.))
    elif g.phase=="live" and g.cpu.receiver==g.active and g.cpu.duty!="spike" and g.cpu.arrival>g.clock-.065:
        foot_mark.visible=true
        foot_mark.position=g.cpu.stance+Vector3.UP*.014
        foot_mark.rotation.y=g.clock*.86
        foot_mark.scale=Vector3.ONE*(.98+.09*sin(g.clock*9.))
    elif g.phase=="live" and p.uid in g.cpu.wall:
        foot_mark.visible=true
        foot_mark.position=g.cpu.assignments[p.uid]+Vector3.UP*.014
    if g.serving() or (p.airborne and not p.blocking and not p.contact_used and g.phase=="live" and (g.focus or g.cpu.receiver==p.uid)):
        var result:Dictionary=g.projected_shot()
        var landing:Vector3=result.p
        var blocked:bool=result.cross and result.clearance<.0
        var outside:bool=result.cross and absf(result.net.x)>4.45
        aim_valid=not blocked and not outside and Air.in_bounds(landing) and landing.z<0.
        aim_note="" if aim_valid else "注意过网高度" if blocked else "预计出界"
        if aim_valid and not g.serving() and landing.z>=-3. and g.pending_shot_style()=="power":
            aim_note="近网下压"
        if g.preferences.markers==0 and not g.learning:return
        aim_route=result
        pointer=Vector3(landing.x,.018,landing.z)
        var marker:=aim_mark if aim_valid else warning_mark
        marker.visible=true
        marker.position=Vector3(result.net.x,.018,.10) if blocked else pointer
        marker.rotation.y=-g.clock*1.73
        if not blocked and not g.serving():
            focus_mark.visible=true
            focus_mark.position=pointer+Vector3.UP*.001
            focus_mark.scale=Vector3.ONE*(1.48+.17*sin(5.*g.clock))
