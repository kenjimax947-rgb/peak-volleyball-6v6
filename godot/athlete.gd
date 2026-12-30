extends CharacterBody3D
## Independent motor, jump, wind-up and swing clocks. The parent never assigns
## a contact position to this body. The same bones skin the jersey and hands.
const Avatar=preload("res://avatar.gd")
const Roster=preload("res://roster.gd")
const Stamina=preload("res://stamina.gd")
const Dig=preload("res://dig_motion.gd")
const Stroke=preload("res://spike_motion.gd")
const Air=preload("res://air.gd")
const Growth=preload("res://growth.gd")
const SWING_START={"dig":.112,"dive":.236,"set":.12,"spike":.136,"tip":.117,"serve":.164,"block":.105}
const RECOVER={"dig":.34,"dive":.96,"set":.30,"spike":.45,"tip":.36,"serve":.43,"block":.33}
const JUMP_PREP:=.072
const RUN_ACCEL:=80.
const RUN_BRAKE:=128.
const LEFT=[3,4,5,9,10,11]
var uid:=0
var team:=0
var side:=1.
var zone:=1
var shirt_id:=0
var member_id:=-1
var stamina:Stamina
var base_drive:=1.
var base_speed:=1.
var base_lift:=0.
var base_control:=0.
var human:=false
var manual_timing:=false
var model:Node3D
var move_dir:=Vector3.ZERO
var guided_step:=false
var speed_limit:=6.1
var drive_scale:=1.
var run_scale:=1.
var jump_level:=0
var block_lift:=0.
var hang_extra:=0.
var serve_scale:=1.
var block_scale:=1.
var dive_scale:=1.
var set_scatter:=1.
var ball_control:=0.
var sprinting:=false
var facing:=0.
var set_follow:=Vector3.ZERO
var head_pitch:=0.
var airborne:=false
var prep:=-1.
var jump_power:=0.
var jump_clock:=0.
var jump_v:=0.
var takeoff:=Vector3.ZERO
var launch_v:=Vector3.ZERO
var blocking:=false
var landing:=0.
var action:=""
var swing:=0.
var windup:=0.
var move_style:=""
var contact_used:=false
var reach:=Vector3.ZERO
var face_target:=Vector3.ZERO
var attack:=Stroke.new()
var swung_this_jump:=false
var stroke_result:=""
var serve_jump:=false
var plant_weight:=.0
var plant_time:=-.85
var mirror_dive:=false
var gait:=0.
var gait_strength:=0.
var body_clock:=0.
var plan:={}
var label:Label3D
var shade:MeshInstance3D
var marker:MeshInstance3D
var prev:PackedVector3Array
var joints_now:PackedVector3Array
var feet=preload("res://footwork.gd").new()
var relaxed:=.0
var flash:=0.
var serve_hold:=false
var reaction_time:=0.
var feed_pose:=""
var tint:=Color.WHITE

func set_training(power:int,speed:int,lift:int,control:int,service:int=0,wall:int=0,save:int=0,setting:int=0)->void:
    drive_scale=1.+Growth.bonus(0,power)
    run_scale=1.+Growth.bonus(1,speed)
    jump_level=maxi(0,lift)
    # A standing block and an approach share the full jump training.
    # At takeoff the blocker decides how much of that reach is useful.
    block_lift=Growth.jump_bonus(jump_level)
    hang_extra=sqrt(2.*Growth.jump_height(jump_level)/Air.GRAVITY)-sqrt(2.*Growth.BASE_JUMP/Air.GRAVITY)
    ball_control=-Growth.bonus(3,control)
    serve_scale=1.+Growth.bonus(4,service)
    block_scale=1.+Growth.bonus(5,wall)
    dive_scale=1.+Growth.bonus(6,save)
    set_scatter=1.+Growth.bonus(7,setting)

func contact_height(base:float)->float:
    # Keep the lane-specific natural plant and stature. Add the same
    # leg impulse height used by jump(), then count fatigue just once.
    return base+attack_height_offset()+Growth.jump_bonus(jump_level)

func launch_fraction()->float:
    # A higher plant converts more forward speed into vertical velocity.
    # Once the feet leave the ground the full launch vector is locked.
    return .315*.405/(.405+hang_extra)

func fatigue()->float:
    return stamina.fatigue(member_id) if stamina and stamina.enabled else .0

func power_factor()->float:
    return base_drive*drive_scale*(1.-.20*fatigue())

func speed_factor()->float:
    return base_speed*run_scale*(1.-.18*fatigue())

func jump_loss()->float:
    return .16*fatigue()

func run_pace()->float:
    return (8.16 if sprinting else 6.43)*speed_factor()

func attack_height_offset()->float:
    # Adjust a planned set for the hitter's standing reach and natural lift.
    # Training, the approach and actual jump timing still affect the contact.
    return 2.15*(model.scale.y-1.)+base_lift-.035-jump_loss()

func setup(index:int,draw:bool)->void:
    uid=index
    team=int(uid>=6)
    side=1. if not team else -1.
    facing=0. if not team else PI
    rotation.y=facing
    collision_layer=4
    collision_mask=1
    floor_snap_length=.045
    safe_margin=.001
    var col:=CollisionShape3D.new()
    var capsule:=CapsuleShape3D.new()
    capsule.radius=.214
    capsule.height=1.74
    col.shape=capsule
    col.position.y=.87
    add_child(col)
    model=Avatar.new()
    add_child(model)
    model.build(index,draw)
    outfit(index)
    if draw:
        shade=_disc(.478,Color(.017,.042,.09,.49))
        marker=_disc(.46,Color(.1,.92,1.,.85),.418)
        marker.visible=false
    joints_now.resize(16)
    _bones()
    prev=joints_now.duplicate()

func _disc(radius:float,c:Color,inner:float=0.)->MeshInstance3D:
    var inst:=MeshInstance3D.new()
    var mat:=StandardMaterial3D.new()
    mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.albedo_color=c
    mat.cull_mode=BaseMaterial3D.CULL_DISABLED
    mat.vertex_color_use_as_albedo=true
    var disk:=ImmediateMesh.new()
    disk.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,mat)
    for k in 49:
        var angle:=TAU*k/48.
        var u:=Vector3(cos(angle),0,sin(angle))
        disk.surface_set_color(Color(1,1,1,0) if inner==0. else Color.WHITE)
        disk.surface_add_vertex(u*radius)
        disk.surface_set_color(Color.WHITE)
        disk.surface_add_vertex(u*inner)
    disk.surface_end()
    inst.mesh=disk
    inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(inst)
    return inst

func outfit(index:int)->void:
    if member_id==index:return
    member_id=index
    shirt_id=Roster.role_id(index)
    model.select_model(index)
    # Scale the skinned mesh and the samples in _bones together. The body
    # capsule only slides against the court and keeps its feet on the floor.
    model.scale.y=Roster.height_cm(index)/190.
    base_drive=1.+.004*(Roster.rating(index,0)-85)
    base_speed=1.+.004*(Roster.rating(index,1)-82)
    base_lift=.0035*(Roster.rating(index,2)-76)
    base_control=.009*(Roster.rating(index,3)-78)

func number()->int:
    return Roster.number(member_id)

func title()->String:
    return "%d 号%s"%[number(),Roster.job(member_id)]

func reset_at(where:Vector3)->void:
    position=where
    velocity=Vector3.ZERO
    move_dir=Vector3.ZERO
    guided_step=false
    facing=.0 if team==0 else PI
    rotation.y=facing
    set_follow=Vector3.ZERO
    head_pitch=0.
    airborne=false
    prep=-1.
    swing=0.
    landing=0.
    action=""
    reach=Vector3.ZERO
    feet.reset()
    relaxed=.0
    contact_used=false
    gait=.0
    move_style=""
    jump_power=0.
    jump_clock=0.
    blocking=false
    swung_this_jump=false
    stroke_result=""
    serve_jump=false
    plant_weight=.0
    plant_time=-.85
    attack.approach_eta=INF
    serve_hold=false
    feed_pose=""
    gait_strength=0.
    plan={}
    _pose(.0)
    _bones()
    prev=joints_now.duplicate()

func free_to_act()->bool:
    return action.is_empty() or (swing>.24 and action!="dive")

func block_power(crossing_height:float=INF)->float:
    var stride:=Air.horizontal(velocity).length()
    var natural:=clampf(.73+.018*stride+base_lift,.62,.895)-jump_loss()
    var capacity:=natural+block_lift
    if not is_finite(crossing_height):return capacity
    # Mid-palm is ~2.03 m above the feet in the pressed pose at 190 cm.
    # No arm IK or airborne corrections. Play a low ball with a small hop.
    return clampf(crossing_height-2.03*model.scale.y+.048,natural,capacity)

func jump(as_block:bool=false,serve:bool=false,plant:float=.0,crossing_height:float=INF)->bool:
    if airborne or prep>=0. or landing>.135 or not free_to_act(): return false
    var speed:=Air.horizontal(velocity).length()
    if serve:jump_power=.526
    elif as_block:jump_power=block_power(crossing_height)
    else:
        var approach:=clampf(.715+.018*speed+base_lift,.62,.895)
        jump_power=Growth.jump_height(jump_level,minf(.958,approach+plant))-jump_loss()
    if stamina:stamina.spend(member_id,.8 if serve else 1.55 if as_block else 1.8)
    jump_v=sqrt(2.*Air.GRAVITY*jump_power)
    prep=JUMP_PREP
    blocking=as_block
    serve_jump=serve
    swung_this_jump=false
    if plant_weight<.001:plant_time=-.4-JUMP_PREP
    if not as_block and not serve:attack.gather(self)
    contact_used=false
    jump_clock=0.
    takeoff=position
    action=""
    return true

func reach_factor()->float:
    return (1. if manual_timing else .55) if human else .0

func start_move(what:String,point:Vector3,style:String="")->bool:
    if not free_to_act():return false
    if what in ["spike","tip"] and swung_this_jump and (airborne or prep>=0.):return false
    if what=="dive" and (airborne or prep>=0.):return false
    action=what
    if stamina:stamina.swing(member_id,what,style)
    windup=SWING_START[what]
    swing=-windup
    contact_used=false
    move_style=style
    face_target=point
    var local:=to_local(point)
    # Stroke.plan handles model-space conversion for spikes and tips.
    if what not in ["spike","tip"]:local.y/=model.scale.y
    # The shoulders can aim the forearms, but cannot drag the feet to a ball.
    # The limited offset is frozen on input. A passing ball may miss entirely.
    if what in ["spike","tip"]:
        attack.plan(model,local,what,style,reach_factor())
        stroke_result=""
        reach=attack.offset
        swung_this_jump=true
    elif what=="serve":
        reach=Vector3(clampf(local.x-.25,-.30,.275),clampf(local.y-2.15,-.24,.06),clampf(local.z+.402,-.236,.14))
    elif what=="set":
        set_follow=Vector3.ZERO
        reach=Vector3(clampf(local.x,-.27,.27),clampf(local.y-2.04,-.20,.11),clampf(local.z+.266,-.19,.145))
    elif what=="dig":
        reach=Vector3(clampf(local.x,-.365,.365),clampf(local.y-.997,-.24,.21),clampf(local.z+.598,-.21,.272))
    elif what=="dive":
        reach=Vector3(clampf(local.x,-.27,.27),0,clampf(local.z+1.22,-.16,.22))
    else: reach=Vector3.ZERO
    if what=="dive":
        var dir:=Air.horizontal(point-position)
        mirror_dive=dir.x*side>.0
        if dir.length()>.05:
            facing=atan2(-dir.x,-dir.z)
            reach.x=0.
        launch_v=dir.normalized()*clampf((dir.length()-1.13)/windup,1.2,6.9*dive_scale)
    return true

func manual_footwork()->bool:
    return human and not guided_step and not airborne and prep<0. and action!="dive"

func update_motor(dt:float)->void:
    body_clock+=dt
    flash=maxf(.0,flash-dt)
    landing=maxf(.0,landing-dt)
    reaction_time=maxf(.0,reaction_time-dt)
    if not action.is_empty():
        swing+=dt
        if swing>RECOVER[action]:
            action=""
            reach=Vector3.ZERO
    if prep>=0.:
        prep-=dt
        if prep<0.:
            airborne=true
            jump_clock=0.
            takeoff=position
            var block_step:=.15*minf(1.,sqrt(.89/jump_power)) if blocking else .0
            launch_v=Air.horizontal(velocity)*(block_step if blocking else .315 if serve_jump else launch_fraction())
            velocity=launch_v+Vector3.UP*jump_v
    var wish:=move_dir.limit_length(1.)*speed_limit
    # A long flight spans slow motion and several different time steps.
    # Use the same integration at all levels so the first point is 2 cm too.
    var half_gravity:=.5*Air.GRAVITY*dt if airborne and not blocking and not serve_jump else .0
    if airborne:
        jump_clock+=dt
        velocity.y-=Air.GRAVITY*dt-half_gravity
        # The take-off velocity survives releasing or reversing WASD in flight.
        velocity.x=lerpf(velocity.x,launch_v.x,.17)
        velocity.z=lerpf(velocity.z,launch_v.z,.17)
    else:
        velocity.y=-.24
        if action=="dive":
            wish=launch_v*(1.-smoothstep(-.017,.29,swing))+wish*smoothstep(.65,.96,swing)
        if prep>=0.:wish=Air.horizontal(velocity)*pow(.89,dt*120.)
        var v:=Air.horizontal(velocity)
        var accel:float=55.*dive_scale if action=="dive" else (42. if wish.length_squared()<.01 else 33.)
        if manual_footwork():
            # Brake the old stride first, then drive into the new heading.
            # A single vector limit keeps diagonal speed equal to straight runs.
            accel=RUN_BRAKE if v.dot(wish-v)<0. else RUN_ACCEL
        v=v.move_toward(wish,accel*dt)
        velocity.x=v.x
        velocity.z=v.z
    if not serve_hold:
        var max_turn:=dt*(4.9 if airborne else 11.8)
        rotation.y=rotate_toward(rotation.y,facing,max_turn)
    move_and_slide()
    velocity.y-=half_gravity
    if airborne and (is_on_floor() or (position.y<=.003 and velocity.y<=0.)):
        airborne=false
        blocking=false
        velocity.y=0.
        landing=.236
    var before_limit:=position
    var x_limit:=4.25 if human and serve_hold else 8.3
    position.x=clampf(position.x,-x_limit,x_limit)
    position.z=side*clampf(position.z*side,.25,12.35)
    # Discard only outward momentum. A runner pressed against the net can
    # immediately retreat or keep shuffling along the tape.
    if manual_footwork():
        if (before_limit.x-position.x)*velocity.x>0.:velocity.x=0.
        if (before_limit.z-position.z)*velocity.z>0.:velocity.z=0.
    if position.z*side<=.251: launch_v.z=0.
    feet.advance(self,dt)
    _pose(dt)
    prev=joints_now
    joints_now=PackedVector3Array()
    joints_now.resize(16)
    _bones()
    if shade:
        shade.position.y=.006-position.y
        shade.scale=Vector3(1.,1.,.64)*maxf(.61,1.-position.y*.35)
        marker.position.y=.009-position.y

func _pose(dt:float,upload:bool=true)->void:
    var j:Array=model.joints
    feet.pose(self,j,dt,relaxed)
    if serve_hold and action.is_empty():
        model.sample("serve",-.65,.96)
    elif feed_pose!="" and action.is_empty():
        model.sample(feed_pose,.0)
        if feed_pose=="dig":Dig.apply(j,.0,1.,Vector3.ZERO)
    var plant:=not airborne and prep<0. and action.is_empty() and attack.approach_eta<.85 and landing<=0.
    var target_weight:=smoothstep(.385,.474,attack.approach_eta)*(1.-smoothstep(.64,.85,attack.approach_eta)) if plant else .0
    if plant:
        var anticipated:float=-clampf(attack.approach_eta,.466,.85)
        plant_time=anticipated if plant_weight<.001 else move_toward(plant_time,anticipated,dt*1.14)
    plant_weight=move_toward(plant_weight,target_weight,dt*7.6) if prep<0. else plant_weight
    if plant_weight>.0 and prep<0. and not airborne and action.is_empty():
        model.sample("spike",plant_time,plant_weight)
    if airborne or prep>=0.:
        var lift:=clampf(jump_clock/.23,0.,1.)
        var weight:=smoothstep(-.073,.095,jump_clock if airborne else -prep)
        var near_floor:=smoothstep(.06,.32,position.y) if airborne and velocity.y<0. else 1.
        if blocking:
            model.sample("block",-.28+.28*lift,weight*near_floor)
            _press_wall(j,smoothstep(.093,.247,jump_clock)*near_floor if airborne else .0)
        elif serve_jump:
            model.sample("serve",lerpf(-.33,-.14,lift),weight*near_floor)
        elif not swung_this_jump or (action in ["spike","tip"] and swing<.0):
            var clock:=jump_clock if airborne else -prep
            var loading:=maxf(plant_weight,smoothstep(-JUMP_PREP,.015,clock))*near_floor
            # Preserve the last plant pose on an early jump and close the
            # timing gap over the drive. Do not skip the whole backswing.
            var wind_clock:=clock*.405/(.405+hang_extra) if airborne else clock
            var desired_time:=attack.windup_time(wind_clock)
            var catch_up:=clampf((desired_time-plant_time-dt)*3.8,.0,.31)
            plant_time=move_toward(plant_time,desired_time,dt*(1.+catch_up))
            model.sample(attack.backswing,plant_time,loading)
            if not serve_hold and action!="serve":
                attack.windup(j,loading*smoothstep(.035,.245,wind_clock))
    if not action.is_empty():
        var striking:=action in ["spike","tip"]
        var strength:=smoothstep(-windup,-windup*.32,swing)*(1.-smoothstep(RECOVER[action]*.59,RECOVER[action],swing))
        var t:=attack.sample_time(swing) if striking else swing
        if action=="set":
            t=clampf(swing,-.164,.132)
        model.sample(attack.take if striking else action,t,strength,action=="dive" and mirror_dive)
        var r:=strength*(1.-smoothstep(.056,.242,swing))
        if striking:
            attack.stroke(j,swing,strength,smoothstep(.12,.46,position.y))
        elif action=="dig":
            Dig.apply(j,swing,strength,reach)
        elif r>.001:
            for a in ([3,6] if action=="set" else [6]):
                var from:Vector3=j[a].origin
                var offset:=reach*r
                var wrist:Vector3=j[a+2].origin+offset
                var pole:Vector3=j[a+1].origin-from
                _chain(a,from,wrist,pole.normalized(),.313,.287)
                j[a+2].origin=j[a+1]*Vector3(0,-.287,0)
    if action=="set" and contact_used and set_follow!=Vector3.ZERO:
        _release_pose(j)
    if airborne and not blocking and action.is_empty() and velocity.y<0.:
        j[2].basis=j[2].basis.orthonormalized().slerp(Basis(Vector3.RIGHT,head_pitch*.72),smoothstep(.0,2.,-velocity.y))
    # Transform interpolation blends origins on a chord. Reconnect along
    # the interpolated local axes so the hand never detaches from the sleeve.
    if action in ["spike","tip"] or (action.is_empty() and not blocking and not serve_jump and (plant_weight>0. or airborne or prep>=0.)):
        for k in [3,6]:
            j[k+1].origin=j[k]*Vector3(0,-.313,0)
            j[k+2].origin=j[k+1]*Vector3(0,-.287,0)
    if upload:model.sync_mesh(body_clock,maxf(gait_strength,1. if airborne else .0))

func _release_pose(j:Array)->void:
    # The follow-through begins only after the ball has left the hands.
    # Rotate the chest, both upper arms and wrists as connected chains.
    var release:=smoothstep(-.004,.109,swing)*(1.-smoothstep(.139,.293,swing))
    var arch:=maxf(.0,set_follow.z)
    var tilt:=Vector3((set_follow.z*.084+arch*.115)*release,-.21*set_follow.x*release,-.079*set_follow.x*release)
    Stroke._turn(j,1,8,j[0].origin,Stroke._rotation(tilt))
    var reach_out:=Vector3(.255*set_follow.z+.115*arch,0,-.244*set_follow.x)*release
    for a in [3,6]:
        Stroke._turn(j,a,a+2,j[a].origin,Stroke._rotation(reach_out))
        Stroke._turn(j,a+2,a+2,j[a+2].origin,Stroke._rotation(reach_out*.59))

func _press_wall(j:Array,amount:float)->void:
    # Press both open hands over the tape. This motion is relative to the
    # shoulders only and cannot track the ball once a jump has started.
    if amount<=.001:return
    model.grip=lerpf(model.grip,.0,amount)
    for k in [3,6]:
        var side_sign:float=signf(j[k].origin.x)
        var shoulder:Vector3=j[k].origin
        var wrist:Vector3=j[k+2].origin
        var near:=Vector3(side_sign*.163,wrist.y,-.294)
        var turn:=Basis(Quaternion((wrist-shoulder).normalized(),(wrist.lerp(near,amount)-shoulder).normalized()))
        j[k].basis=turn*j[k].basis
        j[k+1].basis=turn*j[k+1].basis
        j[k+1].origin=j[k]*Vector3(0,-.313,0)
        j[k+2].origin=j[k+1]*Vector3(0,-.287,0)
        var up:Vector3=-j[k+2].basis.y.normalized()
        var press:=Vector3(-side_sign*.116,.89,-.45).normalized()
        j[k+2].basis=Basis(Quaternion(up,up.lerp(press,amount).normalized()))*j[k+2].basis

func _chain(k:int,base:Vector3,goal:Vector3,pole:Vector3,a:float,b:float)->void:
    var line:=goal-base
    var d:=clampf(line.length(),absf(a-b)+.0001,a+b-.0004)
    var axis:=line.normalized()
    var projected:=(pole-axis*axis.dot(pole)).normalized()
    if projected.length_squared()<.15: projected=axis.cross(Vector3.RIGHT).normalized()
    var along:=(a*a-b*b+d*d)/(2.*d)
    var hinge:=base+axis*along+projected*sqrt(maxf(0.,a*a-along*along))
    _point_bone(k,base,hinge,a)
    _point_bone(k+1,hinge,base+axis*d,b)

func _point_bone(k:int,a:Vector3,b:Vector3,length:float)->void:
    var y:=(a-b).normalized()
    var z:=Vector3.RIGHT.cross(y)
    if z.length_squared()<.00001:z=Vector3.FORWARD.cross(y)
    z=z.normalized()
    var x:=y.cross(z)
    model.joints[k]=Transform3D(Basis(x,y*a.distance_to(b)/length,z),a)

static func sample_arm(points:PackedVector3Array,bones:Array,grip:float,world:Transform3D,k:int)->void:
    var b:=3+k*3
    var h:Transform3D=world*bones[b+2]
    points[k*6]=h*Vector3(0,-.045,0)
    # Match the curled finger centres used by the skinned hand shader.
    for f in 2:
        var d:=.024+.045*f
        var curl:float=(1. if not k else -1.)*grip*(.37+1.096*minf(1.,d/.077))
        points[k*6+1+f]=h*Vector3(d*sin(curl),-.076-d*cos(curl),0)
    for r in 3:points[k*6+3+r]=world*(bones[b+1]*Vector3(0,-.077-.089*r,0))

func _bones()->void:
    var world:Transform3D=model.global_transform
    var bones:Array=model.joints
    for k in 2:sample_arm(joints_now,bones,model.grip,world,k)
    joints_now[12]=world*(bones[2]*Vector3(0,.039,-.016))
    joints_now[13]=world*(bones[1]*Vector3(0,.43,-.013))
    joints_now[14]=world*(bones[1]*Vector3(0,.18,-.003))
    joints_now[15]=world*(bones[0]*Vector3(.0,.0,.0))

func contact_kind()->String:
    if contact_used: return ""
    if blocking and airborne and position.y>.23:return "block"
    if action.is_empty():return ""
    var start:float=-.078 if action in ["spike","serve","tip"] else (-.122 if action=="dive" else -.067)
    var finish:float=.124 if action in ["spike","serve","tip"] else (.242 if action=="dive" else .14)
    return action if swing>=start and swing<=finish else ""
