extends RefCounted
## A separate world for the actual wearable kit. No changes to the current
## player, roster, camera or court are needed while a card is being revealed.
const Athlete=preload("res://athlete.gd")
const Roster=preload("res://roster.gd")
var world:SubViewport
var actor
var lens:Camera3D
var accent:DirectionalLight3D
var grade:=0
var last_shirt:=-1
var steady:=false
var ceremony:=false
var movement:=.0
var gestures=preload("res://point_pose.gd").new()

func _lamp(at:Vector3,energy:float,tint:Color)->DirectionalLight3D:
    var light:=DirectionalLight3D.new()
    world.add_child(light)
    light.position=at
    light.look_at(Vector3.ZERO)
    light.light_color=tint
    light.light_energy=energy
    return light

func _build(g)->void:
    world=SubViewport.new()
    world.size=Vector2i(896,960)
    world.render_target_update_mode=SubViewport.UPDATE_DISABLED
    world.own_world_3d=true
    world.transparent_bg=true
    world.msaa_3d=Viewport.MSAA_2X
    g.screen.add_child(world)
    lens=Camera3D.new()
    world.add_child(lens)
    var env:=Environment.new()
    env.background_mode=Environment.BG_COLOR
    env.background_color=Color(0,0,0,0)
    env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color=Color("dbe9ff")
    env.ambient_light_energy=.49
    env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
    lens.environment=env
    _lamp(Vector3(1.7,2.6,-3.1),.84,Color("ffe5cf"))
    _lamp(Vector3(-3.2,.7,-1.9),.25,Color("a4d7ff"))
    accent=_lamp(Vector3(-2.,1.85,2.5),1.84,Color("ffd379"))
    _lamp(Vector3(2.1,1.8,1.7),.62,Color("e5f7ff"))
    actor=Athlete.new()
    world.add_child(actor)
    actor.setup(0,true)
    actor.collision_layer=0
    actor.collision_mask=0
    actor.shade.visible=false
    actor.marker.visible=false
    actor.relaxed=1.
    actor.head_pitch=-.018

func show_kit(g,n:int,k:int,first_look:bool=false)->void:
    if not is_instance_valid(world):_build(g)
    last_shirt=n
    grade=k
    steady=g.preferences.motion==.0
    ceremony=first_look
    movement=g.preferences.motion
    actor.outfit(Roster.home_id(n))
    actor.reset_at(Vector3.ZERO)
    g.gallery.set_material(actor,k)
    actor.relaxed=1.
    actor.head_pitch=-.023
    accent.light_color=[Color("5fc6ff"),Color("cc8aff"),Color("ffce67")][grade-3]
    world.render_target_update_mode=SubViewport.UPDATE_ALWAYS
    pose(.0)

func pose(t:float)->void:
    if not is_instance_valid(world) or world.render_target_update_mode==SubViewport.UPDATE_DISABLED:return
    var progress:=smoothstep(.0,1.52,t)
    var enter:=smoothstep(-.09,.57,t)
    var pivot_y:float=1.404*actor.model.scale.y
    var change:=.0 if steady else 1.-enter
    var orbit:=.0 if steady else (progress-.5)
    lens.fov=34.+5.5*change-1.4*orbit
    # The libero's wider receiving stance spreads the hands beyond the
    # usual frame just before the first clap. Ease out as the palms meet.
    if ceremony and not steady and grade==4 and last_shirt==18:
        lens.fov+=6.6*(1.-smoothstep(.17,.64,t))
    lens.position=Vector3(.0,pivot_y+.04,-2.01*actor.model.scale.y)
    lens.look_at(Vector3(.0,pivot_y,.0))
    actor.rotation.y=-.235-.47*change+.36*orbit
    actor.body_clock=t+.22
    actor._pose(.0,false)
    if ceremony and not steady:
        var gesture:int=gestures.PUMP if grade==5 and last_shirt!=12 else gestures.CLAP
        gestures.welcome(actor,gesture,t,.76+.24*movement)
    actor.model.sync_mesh(actor.body_clock,.0)
    if ceremony:
        var burst:float=smoothstep(.21,.49,t)*(1.-smoothstep(.65,1.02,t))
        var smile:=.34+.37*smoothstep(.21,.67,t)
        var shout:float=.79 if grade==5 and last_shirt!=12 else .22
        actor.model.uniform.set_shader_parameter("expression",Vector3(smile,.084+.26*burst,.044+shout*burst))
    else:
        actor.model.uniform.set_shader_parameter("expression",Vector3(.215,.055,.047))

func hide()->void:
    if is_instance_valid(world):world.render_target_update_mode=SubViewport.UPDATE_DISABLED

