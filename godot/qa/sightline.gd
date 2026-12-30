extends "res://qa/fixture.gd"
## Sample the ray from the actual player camera to the volleyball. The
## early arm preparation should keep the centre clear. Contact itself is
## deliberately excluded because the two objects have to meet there.
const TEST_ANGLES=[-.24,-.18,-.12,-.06,0.,.06,.12,.18,.24]
var hidden:={}
var cost:={}
var seen:=0
var frames:=0
var render:=false
var enforce:=false

func margin(eye:Vector3,ball:Vector3)->float:
    var axis:=eye.direction_to(ball)
    var n:=eye.distance_to(ball)
    var gap:=999.
    for k in 12:
        var bone:Vector3=g.human.joints_now[k]-eye
        var t:float=bone.dot(axis)
        if t<.09 or t>n-.084:continue
        var radius:float=[.062,.058,.049,.066,.059,.053][k%6]
        gap=minf(gap,((bone-axis*t).length()-radius)/t)
    return gap

func run()->void:
    var args:=OS.get_cmdline_user_args()
    render="images" in args and DisplayServer.get_name()!="headless"
    enforce="verify" in args
    await setup()
    g.menu_action("shirt9")
    g.menu_action("mode1")
    g.menu_action("assist0")
    g.rng.seed=23071
    tap(KEY_ENTER)
    if render:DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT+"feel34/look"))
    for j in (1 if "first" in args else 8):
        if g.phase!="ready":break
        for step in 12:await physics_frame
        var watch:=0
        var loss:=0
        var before:=-1
        var title:String=g.approach_name()
        button(true)
        for step in 1160:
            await physics_frame
            if g.phase=="dead":break
            var eta:float=g.cpu.arrival-g.clock
            if not g.assist.swing.reading(g) or eta<.145 or eta>.33:continue
            var height:int=int(eta*100.)
            var cam:Camera3D=g.view.camera
            var b:Vector3=g.ball.position
            var point:Vector2=cam.unproject_position(b)
            var display:bool=cam.is_position_in_frustum(b) and cam.get_viewport().get_visible_rect().has_point(point)
            if display:seen+=1
            frames+=1
            watch+=1
            for offset in TEST_ANGLES:
                var eye:Vector3=cam.global_position+cam.global_basis.x*offset
                var gap:=margin(eye,b)
                if gap<.0:
                    hidden[offset]=hidden.get(offset,0)+1
                    if offset==.0:loss+=1
                cost[offset]=cost.get(offset,.0)+clampf(.1-gap,.0,.26)
            if render and j<2 and height in [32,26,21,16] and before!=height:
                before=height
                await grab("feel34/look/"+str(j)+"-"+str(height))
        button(false)
        print("SIGHT ",title," hidden ",loss," / ",watch)
        for i in 300:
            if g.phase!="dead":break
            await physics_frame
    print("CAMERA sampled ",frames," on screen ",seen," hidden ",hidden)
    for key in cost:cost[key]=snappedf(cost[key],.01)
    print("PARTIAL ",cost)
    if enforce:
        check(frames>10 and seen>=.92*frames,"ball visible in airborne decision")
        check(hidden.get(.0,0)<.025*frames,"hand clears decision window")
    await finish_fixture()
